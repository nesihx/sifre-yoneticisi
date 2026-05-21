# ARCHITECTURE — Şifre Yöneticisi

> Bu döküman uygulamanın **mimari kararlarını**, **katman sorumluluklarını** ve **güvenlik veri akışlarını** anlatır. Yeni bir geliştirici 15 dakikada bütün resmi anlamalı. **Bu uygulama bir kripto güvenlik aracıdır — mimari kararların her biri güvenlik etkisi taşır.**

## 1. Mimari Hedefler

| Hedef | Karar | Gerekçe |
|------|------|---------|
| Sıfır-bilgi tasarım | **Master key sadece RAM**, hiçbir yerde plaintext saklanmaz | Cihaz çalınsa veya rooted edilse bile kasa açılamaz |
| Test edilebilir kripto | **Clean Architecture** + **saf Dart** crypto wrapper | RFC vector'ları her release öncesi yeşil |
| Saldırı yüzeyi minimum | **Offline-first**, V1'de hiçbir bulut | Network egress = potansiyel sızıntı kanalı |
| Kullanıcı dostu kilit | **Biyometrik + master fallback** + **30s auto-lock** | Hem güvenli hem aktif kullanılabilir |
| Hızlı kasa açma | **Argon2id parametreleri cihaz-uyumlu fallback** | Düşük cihazda <2 sn, yüksek cihazda <500 ms |

## 2. Sistem Bağlam Diyagramı (C4 — Level 1)

```
                  ┌──────────────────────────────────┐
                  │       Şifre Yöneticisi           │
                  │         (Mobile App)             │
                  │       — TAMAMEN OFFLINE —        │
                  └─────┬──────────────┬─────────────┘
                        │              │
                        ▼              ▼
                ┌────────────┐   ┌──────────────┐
                │ HIBP API   │   │  OS Biometric│
                │ (k-Anon —  │   │  Subsystem   │
                │  şifre HİÇ │   │ (Android     │
                │  gönderil- │   │  BiometricMgr│
                │  mez)      │   │  iOS LAContext)
                └────────────┘   └──────────────┘
                        │
                        │ Sadece SHA-1[0:5] gönderilir
                        ▼
                Plain şifre asla ağa çıkmaz
```

## 3. Container Diyagramı (C4 — Level 2)

```
┌────────────────────────────────────────────────────────────────────┐
│ Mobil Cihaz                                                        │
│                                                                    │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ Flutter UI Process (lib/)                                    │  │
│  │                                                              │  │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌────────┐  │  │
│  │  │ Presentation│ │  Domain    │  │   Data     │  │ Native │  │  │
│  │  │ (Riverpod  ◄─┤ (entities, │ ◄─┤(impl, DS) │  │ Crypto │  │  │
│  │  │  + lock    │  │  abstract) │  │            │  │ Plat.  │  │  │
│  │  │  guards)   │  │            │  │            │  │        │  │  │
│  │  └─────┬──────┘  └────────────┘  └─────┬──────┘  └───┬────┘  │  │
│  │        │                              │             │       │  │
│  │        └─── Stream/Future ────────────┴─────────────┘       │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                                                                    │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ Crypto Engine (cryptography 2.7.x — Dart, denetlenmiş)      │  │
│  │  · Argon2id (RFC 9106)                                       │  │
│  │  · AES-256-GCM (NIST SP 800-38D)                             │  │
│  │  · ChaCha20-Poly1305 (yedek — düşük cihaz fallback)          │  │
│  │  · HMAC-SHA-256                                              │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                                                                    │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ Hardware Security                                            │  │
│  │  · Android: Keystore + StrongBox (varsa)                     │  │
│  │  · iOS:     Keychain + Secure Enclave (varsa)                │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                                                                    │
│  Hive boxes:                                                       │
│  · vault           (encrypted blob — AES-GCM)                      │
│  · vault_metadata  (KDF params, salt — public, integrity korumalı) │
│  · settings        (tema, auto-lock süresi)                        │
└────────────────────────────────────────────────────────────────────┘
```

## 4. Katman Sorumlulukları

### 4.1 Presentation
- Sadece **UI + state**; iş mantığı **yok**.
- `StateNotifier` Repository abstract'ına bağımlı (Impl'e değil).
- `secret_text_field.dart` — `Clipboard.setData` ve 30 sn temizlik
- `lock_screen.dart` — biyometrik + master fallback çift yol
- `auto_lock_observer.dart` — `WidgetsBindingObserver` lifecycle dinler

### 4.2 Domain
- **Saf Dart**, hiçbir Flutter / Dio / Hive importu yok.
- `entities/` — değişmez (immutable) value object'ler. `DerivedKey` özel: `SecureBytes` wrapper (RAM'de overwrite edilebilen `Uint8List`).
- `repositories/` — abstract sınıflar (Either<Failure, T>).
- `services/`:
  - `master_key_manager.dart` — RAM'de derived key yönetimi, TTL, wipe
  - `password_generator.dart` — `Random.secure()`'dan karakter seçimi
  - `entropy_calculator.dart` — Shannon hesabı + brüt force tahmini
  - `duplicate_detector.dart` — kasa içi aynı şifre eşleşmesi
  - `weak_password_detector.dart` — entropy < 60 bit olanları işaretle

### 4.3 Data
- DataSource (local Hive) → Model (DTO, encryptedBlob) → RepositoryImpl.
- Failure haritalama: `MacError` → `IntegrityFailure` (kasa kurcalanmış!), `WrongPasswordFailure` ayrı.

## 5. Crypto Pipeline — Kasa Açma

> Tam algoritma detayı: [CRYPTO.md](CRYPTO.md)

```
┌──────────────────────────────────────────────────────────────────┐
│ Kullanıcı master password girer: "MySecure!Pass2026"             │
└─────────────────────────┬─────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────────┐
│ vault_metadata box'tan KDF parametreleri ve salt yüklenir        │
│  · salt (16 byte, vault create anında üretilmiş, public)         │
│  · memory: 64 MiB                                                │
│  · iterations: 3                                                 │
│  · parallelism: 1                                                │
└─────────────────────────┬─────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────────┐
│ Argon2id KDF (cryptography paketi)                               │
│  derived_key = Argon2id(password, salt, 64MiB, 3, 1, output=32)  │
│  → 256 bit AES key (RAM'de SecureBytes)                          │
│  Süre: ~1-2 sn (cihaza göre)                                     │
└─────────────────────────┬─────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────────┐
│ vault box'tan EncryptedBlob okunur                               │
│  · nonce (12 byte, public)                                       │
│  · ciphertext (entry list serialize edilmiş)                     │
│  · authTag (16 byte, GCM auth)                                   │
└─────────────────────────┬─────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────────┐
│ AES-256-GCM decrypt(ciphertext, derived_key, nonce, tag)         │
│  · Tag doğrulanır → MacError ise IntegrityFailure (kurcalandı!)  │
│  · Wrong password → MacError → "Yanlış parola" (ayırt edilebilir)│
│  · Başarılı → plain entries (List<VaultEntry>)                   │
└─────────────────────────┬─────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────────┐
│ MasterKeyManager.unlock(derivedKey, ttl: 5 min)                  │
│  · derivedKey RAM'de (Uint8List, weak ref)                       │
│  · 5 dk sonra wipe (Uint8List.fillRange(0, length, 0))           │
│  · 30 sn background sonrası anında wipe                          │
└──────────────────────────────────────────────────────────────────┘
```

## 6. Sequence — Yeni Hesap Ekleme

```
User           UI               VaultNotifier   MasterKeyMgr   AesGcm        Hive
 │              │                       │              │              │              │
 │ "Yeni ekle"  │                       │              │              │              │
 ├─────────────►│                       │              │              │              │
 │              │ form: site/user/pass  │              │              │              │
 │ submit       │                       │              │              │              │
 ├─────────────►│ addEntry(entry)       │              │              │              │
 │              ├──────────────────────►│              │              │              │
 │              │                       │ getDerivedKey│              │              │
 │              │                       ├─────────────►│              │              │
 │              │                       │              │ unlocked?    │              │
 │              │                       │              ├──┐           │              │
 │              │                       │              │◄─┘ yes       │              │
 │              │                       │              │ DerivedKey   │              │
 │              │                       │◄─────────────┤              │              │
 │              │                       │ entries.add(entry)          │              │
 │              │                       ├──┐           │              │              │
 │              │                       │◄─┘           │              │              │
 │              │                       │ encrypt(entries, key)       │              │
 │              │                       ├─────────────────────────────►│              │
 │              │                       │ generate nonce (12 byte)    │              │
 │              │                       │◄─────────────────────────────┤              │
 │              │                       │ EncryptedBlob {nonce, ct, tag}              │
 │              │                       ├─────────────────────────────────────────────►│
 │              │                       │                                              │ put('vault')
 │              │                       │                                              ├──┐
 │              │                       │                                              │◄─┘
 │              │ success               │                                              │
 │              │◄──────────────────────┤                                              │
 │ "Eklendi"    │                       │                                              │
 │◄─────────────┤                       │                                              │
```

## 7. Auto-Lock Lifecycle

```dart
// core/lifecycle/auto_lock_observer.dart
class AutoLockObserver extends WidgetsBindingObserver {
  final MasterKeyManager keyManager;
  Timer? _backgroundTimer;
  Timer? _idleTimer;

  void resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(minutes: 5), keyManager.lock);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // 30 sn sonra kilitle
        _backgroundTimer?.cancel();
        _backgroundTimer = Timer(
          const Duration(seconds: 30),
          keyManager.lock,
        );
        break;
      case AppLifecycleState.resumed:
        _backgroundTimer?.cancel();
        resetIdleTimer();
        break;
      default:
        break;
    }
  }
}
```

## 8. Architecture Decision Records (ADR)

| # | Karar | Tarih | Durum |
|---|-------|-------|-------|
| ADR-001 | KDF: Argon2id (PBKDF2/Scrypt değil) — RFC 9106 + OWASP 2024 | 2026-04-15 | ✅ Accepted |
| ADR-002 | Cipher: AES-256-GCM (CBC değil — authenticated encryption) | 2026-04-15 | ✅ Accepted |
| ADR-003 | Crypto kütüphanesi: cryptography 2.7.x (denetlenmiş, BoringSSL native) | 2026-04-16 | ✅ Accepted |
| ADR-004 | Master key sadece RAM, asla disk — TTL 5 dk + 30 sn background | 2026-04-18 | ✅ Accepted |
| ADR-005 | Bulut sync V1'de YOK — saldırı yüzeyi minimum | 2026-04-20 | ✅ Accepted |
| ADR-006 | Biyometrik = sadece kullanıcı dostu kilit, master password'ün YERİNE değil | 2026-04-22 | ✅ Accepted |

## 9. Performans Hedefleri

| Metrik | Hedef | Ölçüm |
|--------|-------|-------|
| Kasa açma (orta cihaz) | < 1.5 sn | Argon2 + decrypt benchmark |
| Kasa açma (low-end) | < 2.5 sn | OWASP minimum + low-end fallback |
| Yeni entry ekleme | < 200 ms | Encrypt + Hive write |
| Şifre üretme (20 char) | < 5 ms | Random.secure benchmark |
| HIBP breach kontrol | < 800 ms | k-Anonymity sorgu (1 hash, ~500 yanıt) |
| APK size (split ABI) | < 22 MB | Crypto kütüphanesi büyük değil |
| Memory (kasa açıkken, 200 entry) | < 150 MB | Android Studio Profiler |
| Cold start → lock screen | < 1.5 sn | Flutter DevTools timeline |
| Auto-lock background latency | 30 sn ± 1 sn | WidgetsBindingObserver |

## 10. Güvenlik Notları (Kritik)

> **Bu uygulama bir kripto aracıdır. Aşağıdaki kurallardan herhangi biri ihlal edilirse kullanıcı verisi tehlikeye girer.**

- **Master password disk'e ASLA yazılmaz.** Plaintext, hash, rainbow tabuı, hiçbir formatta.
- **Derived key sadece RAM.** TTL 5 dk + 30 sn background = wipe (`Uint8List.fillRange(0, len, 0)`).
- **Nonce her encrypt'te yeni** — `Random.secure()` 12 byte. Reuse = catastrophic GCM failure.
- **Salt vault create anında bir kez** — değişmez. 16 byte cryptographic random.
- **Argon2id parametreleri vault_metadata'da** — kullanıcı parametreyi değiştirirse re-derivation gerekli.
- **MAC (GCM auth tag) doğrulanmadan plaintext kullanılmaz** — kurcalanmış kasa atılır.
- **Logging:** Production'da `LOG_LEVEL=warning`. Master, plain, derived hiçbir alan loglanmaz. Sentry scrubbing aktif.
- **FLAG_SECURE (Android) + iOS resign blur** — recents/screenshot'ta master sızmasın.
- **Clipboard 30 sn temizlenir** — şifre paste sonrası sırnam panosu temizliği.
- **Custom keyboard** Android'de master password ekranında devre dışı (`KeyboardType.visiblePassword` flag).
- **HIBP k-Anonymity** — şifre asla gönderilmez, sadece SHA-1[0:5] hex.

> Detay: [PROJE-RAPORU.md · Bölüm 11](../../PROJE-RAPORU.md#11-güvenlik-performans-test) ve [CRYPTO.md](CRYPTO.md)
