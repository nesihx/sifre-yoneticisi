# CRYPTO — Argon2id KDF + AES-256-GCM Encryption

> **Bu döküman uygulamanın kalbidir. Hatalı kripto = tüm kullanıcı verisi tehlikede.** Tüm kararlar **OWASP 2024**, **NIST SP 800-38D** ve **RFC 9106** referansları ile alınmıştır. Hiçbir kararın gerekçesini "öyle gördüm" diye veremeyiz.

## 1. Tehdit Modeli

### Saldırı Senaryoları (Kasa Açma)

| Saldırı | Etkisi | Savunma |
|---------|--------|---------|
| Cihaz çalındı + screen lock kırıldı | Kasa byte'larına erişim | Argon2id + AES-GCM şifreleme; master password olmadan kasa boş bayt yığını |
| Brute-force master password (offline) | Yüksek hesap gücü ile master deneme | Argon2id 64 MiB + 3 iter ile her deneme ~1 sn (GPU farm bile yavaş) |
| GPU/ASIC saldırı | Paralel deneme | Argon2id memory-hard (RAM-bound, GPU avantajı yok) |
| Cihaz rooted + memory dump | RAM'de plaintext | TTL 5 dk + `Uint8List.fillRange(0, 0)` wipe |
| Klavye logger (3rd party IME) | Master password yakalama | `enableInteractiveSelection: false` + native input filter |
| Recents preview | Kasa açıkken screenshot | `FLAG_SECURE` (Android), blur overlay (iOS) |
| Adb backup | Kasa byte'ları yedeklenir | `allowBackup="false"` + dataExtractionRules |
| Side-channel (timing attack) | Master password çıkarma | `cryptography` paketi constant-time karşılaştırma |
| Nonce reuse | AES-GCM catastrophic failure | Her encrypt'te yeni 12-byte cryptographic random nonce |
| Tag forgery | Kurcalanmış kasa kabulü | GCM auth tag doğrulama, fail → IntegrityFailure |

### Tehdit Modeli Dışı

- **Hardware key logger** (USB) — fiziksel saldırı, mobilde geçerli değil
- **Devlet düzeyinde acil çözme** — quantum-safe değil (V3 hedef post-quantum hibrit)
- **Master password sosyal mühendislik** — kullanıcı kendi sorumluluğu

## 2. Algoritma Seçimleri ve Gerekçeleri

### 2.1 KDF: Argon2id

**Aday değerlendirme tablosu:**

| KDF | Memory-hard | Side-channel resist | Status | Karar |
|-----|-------------|---------------------|--------|-------|
| **Argon2id** | ✅ | ✅ (id varyant) | RFC 9106, OWASP top-1 | ✅ **SEÇİLDİ** |
| Argon2i | ✅ | ✅ | Eski, yavaş | ❌ id daha modern |
| Argon2d | ✅ | ❌ (timing leak) | Cache attack | ❌ |
| Scrypt | ✅ | ✅ | Litecoin, eski popüler | ⚠️ Argon2id daha yeni |
| PBKDF2-SHA256 | ❌ | ✅ | NIST SP 800-132 | ❌ memory-hard değil, GPU farm zayıf |
| Bcrypt | ❌ | ✅ | Eski Rails | ❌ memory-hard değil, 72 char limit |

**OWASP 2024 önerisi:**
> *"Use Argon2id with a minimum of 19 MiB memory, 2 iterations, and 1 parallelism. **For higher security**, prefer **64 MiB / 3 iter / 1 thread**."*

Bizim parametreler:

```dart
// features/crypto/data/argon2_kdf.dart
const kdfParams = KdfParams(
  algorithm: KdfAlgorithm.argon2id,
  memoryKb: 65536,         // 64 MiB
  iterations: 3,
  parallelism: 1,          // mobil tek thread, battery dostu
  outputBytes: 32,         // 256-bit AES key
);
```

**Düşük cihaz fallback:** Cihaz RAM'i 4 GB altıysa parametreleri düşür:

```dart
KdfParams paramsForDevice(int deviceRamMb) {
  if (deviceRamMb < 3000) {
    return KdfParams(memoryKb: 19456, iterations: 2, parallelism: 1, outputBytes: 32);
    // ↑ OWASP minimum 19 MiB / 2 iter — yine güvenli
  }
  return defaultKdfParams; // 64 MiB / 3 iter
}
```

**Salt:** 16 byte cryptographic random, vault create anında bir kez. **Public** (vault_metadata'da) ama **HMAC ile integrity korumalı**.

### 2.2 Cipher: AES-256-GCM

**Aday değerlendirme tablosu:**

| Cipher | Auth | Performance | Standart | Karar |
|--------|------|-------------|----------|-------|
| **AES-256-GCM** | ✅ (auth tag) | Native instructions (ARM AES-NI) | NIST SP 800-38D | ✅ **SEÇİLDİ** |
| ChaCha20-Poly1305 | ✅ | Software fast (eski cihaz) | RFC 8439 | ⚠️ AES-NI olmayan cihaz fallback |
| AES-256-CBC + HMAC | Manuel auth | Encrypt-then-MAC karmaşık | NIST | ❌ AEAD daha basit |
| AES-256-CTR | ❌ (auth yok) | Hızlı | NIST | ❌ Auth yok = malleable |
| RSA-OAEP | N/A | Yavaş, sadece key wrapping için | PKCS#1 | ❌ Bu kullanım için değil |

**Neden GCM, CBC değil?**

CBC + HMAC = "Encrypt-then-MAC" — manuel implementasyonu **zor**, padding oracle saldırılarına açık. GCM tek geçişte **authenticated encryption** sağlar (Birlikte AES-CTR + GHASH). NIST SP 800-38D'de standart.

**Nonce yönetimi (KRİTİK):**

```dart
// features/crypto/data/aes_gcm_cipher.dart
class AesGcmCipher {
  final SecureRandom random;
  final AesGcm cipher = AesGcm.with256bits();

  Future<EncryptedBlob> encrypt({
    required Uint8List plaintext,
    required SecretKey key,
  }) async {
    // KRİTİK: Her encrypt için YENİ nonce. Nonce reuse = catastrophic GCM fail.
    final nonce = random.nextBytes(12);  // 96 bit GCM nonce

    final secretBox = await cipher.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
    );

    return EncryptedBlob(
      nonce: secretBox.nonce,
      ciphertext: secretBox.cipherText,
      authTag: secretBox.mac.bytes,
      version: 1,
    );
  }

  Future<Uint8List> decrypt({
    required EncryptedBlob blob,
    required SecretKey key,
  }) async {
    final secretBox = SecretBox(
      blob.ciphertext,
      nonce: blob.nonce,
      mac: Mac(blob.authTag),
    );

    try {
      return Uint8List.fromList(await cipher.decrypt(secretBox, secretKey: key));
    } on SecretBoxAuthenticationError {
      // Auth tag fail → ya kurcalandı ya yanlış key
      throw const IntegrityFailure();
    }
  }
}
```

**Nonce reuse koruması:**

```dart
// features/crypto/data/secure_random.dart
class SecureRandom {
  final Random _random = Random.secure();   // Dart cryptographically secure
  final Set<List<int>> _usedNonces = {};    // V1 dev: in-memory dup detection

  Uint8List nextBytes(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    // Nonce için ek: dup detection (V1 development; production'da gerek yok 96-bit space)
    if (length == 12) {
      assert(!_usedNonces.contains(bytes), 'Nonce reuse detected!');
      _usedNonces.add(bytes);
    }
    return bytes;
  }
}
```

> **Production'da assert yerine:** `Random.secure()` 96-bit space'te collision probability ~2⁻⁴⁸ (her 18 quadrillion encrypt'te bir). Pratikte sıfır.

### 2.3 MAC: HMAC-SHA-256

`vault_metadata` (KDF parametreleri, salt, version) **public** ama **integrity korumalı**. Kötü niyetli biri parametreleri zayıflatamaz.

```dart
// features/crypto/services/metadata_integrity.dart
Future<List<int>> computeMetadataHmac({
  required VaultMetadata metadata,
  required SecretKey derivedKey,
}) async {
  final hmac = Hmac.sha256();
  final canonical = _canonicalSerialize(metadata);  // version-agnostic byte order
  final mac = await hmac.calculateMac(canonical, secretKey: derivedKey);
  return mac.bytes;
}
```

> Kasa açılırken HMAC doğrulanır; fail ise "Kasa kurcalanmış görünüyor" hatası verilir.

## 3. Master Key Yaşam Döngüsü

```
                      Kullanıcı master password girer
                                  │
                                  ▼
                    ┌──────────────────────────────┐
                    │ Argon2id KDF (~1-2 sn)       │
                    │ → DerivedKey (256-bit)       │
                    └────────────┬─────────────────┘
                                 ▼
                    ┌──────────────────────────────┐
                    │ MasterKeyManager.unlock(key) │
                    │  · _key = key (Uint8List)    │
                    │  · _ttl = 5 dk timer başlar  │
                    │  · lifecycle observer aktif  │
                    └────────────┬─────────────────┘
                                 │
              ┌──────────────────┼──────────────────┐
              ▼                  ▼                  ▼
    ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐
    │ User active     │  │ Background 30s  │  │ Idle 5 min      │
    │  → reset timer  │  │  → wipe & lock  │  │  → wipe & lock  │
    └─────────────────┘  └─────────────────┘  └─────────────────┘
                                 │
                                 ▼
                    ┌──────────────────────────────┐
                    │ wipe():                      │
                    │  _key.fillRange(0, len, 0)   │
                    │  _key = null                 │
                    │  state = AuthState.locked    │
                    └──────────────────────────────┘
```

```dart
// domain/services/master_key_manager.dart — SAFE Dart
class MasterKeyManager {
  Uint8List? _derivedKey;
  Timer? _ttlTimer;
  Timer? _backgroundTimer;
  AuthState _state = AuthState.locked;

  void unlock(Uint8List derivedKey, {Duration ttl = const Duration(minutes: 5)}) {
    _derivedKey = derivedKey;
    _state = AuthState.unlocked;
    _resetTtl(ttl);
  }

  /// Kasa açıkken çağrılır (provider'lar kullanır)
  Uint8List? get currentKey => _state == AuthState.unlocked ? _derivedKey : null;

  void resetIdleTimer() {
    if (_state == AuthState.unlocked) _resetTtl(const Duration(minutes: 5));
  }

  void scheduleBackgroundLock() {
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer(const Duration(seconds: 30), lock);
  }

  void cancelBackgroundLock() {
    _backgroundTimer?.cancel();
  }

  void lock() {
    if (_derivedKey != null) {
      // KRİTİK: byte byte sıfırla (compiler optimization'a karşı)
      for (var i = 0; i < _derivedKey!.length; i++) {
        _derivedKey![i] = 0;
      }
    }
    _derivedKey = null;
    _ttlTimer?.cancel();
    _backgroundTimer?.cancel();
    _state = AuthState.locked;
  }

  void _resetTtl(Duration ttl) {
    _ttlTimer?.cancel();
    _ttlTimer = Timer(ttl, lock);
  }
}
```

> Test: `master_key_manager_test.dart` — `wipe` sonrası `_derivedKey` null + array zero check.

## 4. Şifre Üreteci (Cryptographic Random)

```dart
// domain/services/password_generator.dart — SAFE Dart
class PasswordGenerator {
  static const String _lowercase = 'abcdefghijklmnopqrstuvwxyz';
  static const String _uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _digits = '0123456789';
  static const String _symbols = '!@#\$%^&*()-_=+[]{};:,.<>?';
  static const String _ambiguous = 'l1IO0';        // karışık karakterler

  final Random random;                              // Random.secure()

  PasswordGenerator({Random? random}) : random = random ?? Random.secure();

  String generate({
    int length = 20,
    bool requireUpper = true,
    bool requireLower = true,
    bool requireDigit = true,
    bool requireSymbol = true,
    bool avoidAmbiguous = true,
  }) {
    if (length < 8) throw ArgumentError('Min 8 karakter');

    String pool = '';
    if (requireLower)  pool += _lowercase;
    if (requireUpper)  pool += _uppercase;
    if (requireDigit)  pool += _digits;
    if (requireSymbol) pool += _symbols;
    if (avoidAmbiguous) {
      pool = pool.split('').where((c) => !_ambiguous.contains(c)).join();
    }
    if (pool.isEmpty) throw ArgumentError('En az bir karakter seti seçilmeli');

    // İlk karakter seti garantisi (en az 1 upper + 1 digit + 1 symbol)
    final required = <String>[];
    if (requireLower)  required.add(_pickFrom(_lowercase));
    if (requireUpper)  required.add(_pickFrom(_uppercase));
    if (requireDigit)  required.add(_pickFrom(_digits));
    if (requireSymbol) required.add(_pickFrom(_symbols));

    // Geri kalanı pool'dan
    final remaining = List.generate(
      length - required.length,
      (_) => _pickFrom(pool),
    );

    // Karıştır (Fisher-Yates with secure random)
    final all = [...required, ...remaining];
    for (var i = all.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final tmp = all[i]; all[i] = all[j]; all[j] = tmp;
    }
    return all.join();
  }

  String _pickFrom(String pool) => pool[random.nextInt(pool.length)];
}
```

## 5. Entropy Hesabı (Shannon)

```dart
// domain/services/entropy_calculator.dart
class EntropyCalculator {
  /// Şifrenin Shannon entropy'si (bit cinsinden)
  /// Genel kural: 80+ bit "kuvvetli", 100+ bit "çok kuvvetli"
  double calculate(String password) {
    if (password.isEmpty) return 0;

    // Şifrenin kullandığı karakter setlerinin pool size'ı
    int poolSize = 0;
    if (password.contains(RegExp(r'[a-z]'))) poolSize += 26;
    if (password.contains(RegExp(r'[A-Z]'))) poolSize += 26;
    if (password.contains(RegExp(r'[0-9]'))) poolSize += 10;
    if (password.contains(RegExp(r'[!@#$%^&*()\-_=+\[\]{};:,.<>?]'))) poolSize += 25;

    // Bit sayısı = uzunluk * log2(pool size)
    return password.length * (log(poolSize) / log(2));
  }

  /// Brute-force tahmini süresi
  /// 10 milyar deneme/saniye varsayımı (modern GPU farm)
  Duration estimatedCrackTime(double entropyBits) {
    final attempts = pow(2, entropyBits) / 2;       // ortalama
    final attemptsPerSecond = 1e10;                  // 10 GH/s
    final seconds = attempts / attemptsPerSecond;
    return Duration(seconds: seconds.toInt());
  }

  String formatCrackTime(Duration d) {
    if (d.inSeconds < 60) return '${d.inSeconds} sn';
    if (d.inMinutes < 60) return '${d.inMinutes} dk';
    if (d.inHours < 24) return '${d.inHours} sa';
    if (d.inDays < 365) return '${d.inDays} gün';
    final years = d.inDays ~/ 365;
    if (years < 1000) return '${years} yıl';
    if (years < 1e6) return '${(years / 1000).toStringAsFixed(0)}K yıl';
    return '${(years / 1e6).toStringAsFixed(0)}M yıl';
  }
}
```

## 6. HIBP k-Anonymity Breach Kontrolü

Şifrenin kendisi **asla** ağa çıkmaz. Sadece SHA-1'in ilk 5 hex karakteri sorgulanır; HIBP o prefix ile başlayan **tüm** sızıntılı hash'leri (~500 tane) döner. Local'de kalanlarla eşleşme aranır.

```dart
// data/datasources/hibp_remote_ds.dart
import 'package:cryptography/cryptography.dart';

class HibpRemoteDataSource {
  final Dio dio;

  /// k-Anonymity protokolü:
  /// 1. password → SHA-1 hash → 40 hex karakter
  /// 2. İlk 5 karakter (prefix) HIBP'ye gönder
  /// 3. HIBP, o prefix'le başlayan ~500 hash'i ":count" formatında döner
  /// 4. Local'de geri kalan 35 karakteri eşleştir
  /// 5. Eşleşme varsa "pwned: count" döner
  Future<int?> checkPwned(String password) async {
    // SHA-1 hash hesapla
    final sha1 = Sha1();
    final hashBytes = await sha1.hash(utf8.encode(password));
    final hashHex = hashBytes.bytes.map((b) =>
        b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();

    final prefix = hashHex.substring(0, 5);
    final suffix = hashHex.substring(5);

    // Sadece prefix gönder
    final response = await dio.get(
      '/range/$prefix',
      options: Options(headers: {
        'Add-Padding': 'true',                  // boyut analizini engelle
      }),
    );

    // Cevap: "0018A45C4D1DEF81644B54AB7F969B88D65:1\r\n0098B6E2DCE0089...:42\r\n..."
    final lines = (response.data as String).split('\r\n');
    for (final line in lines) {
      final parts = line.split(':');
      if (parts.length != 2) continue;
      if (parts[0].trim() == suffix) {
        return int.tryParse(parts[1].trim());   // pwned count
      }
    }
    return null;                                // breached değil
  }
}
```

## 7. Test Vector'ları (KRİTİK)

### 7.1 RFC 9106 Argon2id Test Vector

`test/fixtures/argon2_test_vectors.json`:

```json
[
  {
    "id": "rfc9106_test_1",
    "password": "0102030405060708090a0b0c0d0e0f1011121314151617181920212223242526272829",
    "salt":     "02020202020202020202020202020202",
    "secret":   "0303030303030303",
    "associatedData": "040404040404040404040404",
    "memoryKb": 32,
    "iterations": 3,
    "parallelism": 4,
    "outputLength": 32,
    "expectedOutput": "0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659"
  }
]
```

```dart
// test/features/crypto/argon2_kdf_test.dart
test('RFC 9106 test vector 1 doğru çıktı verir', () async {
  final kdf = Argon2idKdf();
  final password = hexToBytes('0102030405...');
  final salt = hexToBytes('02020202...');

  final derivedKey = await kdf.derive(
    password: password,
    salt: salt,
    memoryKb: 32,
    iterations: 3,
    parallelism: 4,
    outputLength: 32,
  );

  expect(bytesToHex(derivedKey), equals('0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659'));
});
```

### 7.2 NIST SP 800-38D AES-GCM Test Vector

`test/fixtures/aes_gcm_vectors.json` — NIST CAVP Test Vectors. 100+ vector. Her release öncesi yeşil olmalı.

```dart
// test/features/crypto/aes_gcm_cipher_test.dart
test('NIST CAVP test vector — AES-256 GCM', () async {
  final cipher = AesGcmCipher();
  final key = SecretKey(hexToBytes('feffe9928665731c6d6a8f9467308308...'));
  final nonce = hexToBytes('cafebabefacedbaddecaf888');
  final plaintext = hexToBytes('d9313225f88406e5a55909c5...');

  final blob = await cipher.encryptWithNonce(plaintext, key: key, nonce: nonce);

  expect(bytesToHex(blob.ciphertext), equals('522dc1f099567d07f47f37a32a84427d...'));
  expect(bytesToHex(blob.authTag),    equals('64c0232904af398a5b67c10b53a5024d'));
});

test('Tag tampering ile decrypt fail eder', () async {
  // ... encrypt
  blob.authTag[0] ^= 1;                       // 1 bit flip

  expect(
    () => cipher.decrypt(blob, key: key),
    throwsA(isA<IntegrityFailure>()),
  );
});

test('Nonce reuse detection (development assert)', () async {
  final cipher = AesGcmCipher();
  final key = SecretKey(hexToBytes('...'));
  final nonce = Uint8List(12);                // sabit nonce — KÖTÜ

  await cipher.encryptWithNonce(plaintext1, key: key, nonce: nonce);
  expect(
    () => cipher.encryptWithNonce(plaintext2, key: key, nonce: nonce),
    throwsAssertionError,                     // dev mode
  );
});
```

## 8. Kasa Format ve Migrasyon

Kasa format versiyonlu — gelecekte algoritma yenilemesi için:

```
Vault file structure (v1):
┌─────────────────────────────────────────────┐
│ version            (4 byte): 0x00000001      │
│ kdf_params         (variable, JSON)          │
│ salt               (16 byte)                 │
│ blob_nonce         (12 byte)                 │
│ blob_ciphertext    (variable)                │
│ blob_auth_tag      (16 byte)                 │
│ metadata_hmac      (32 byte)                 │
└─────────────────────────────────────────────┘
```

V2'de KDF değişirse (örn. Argon2id → Balloon Hashing), kasa açılırken eski parametrelerle açılır, yeni parametrelerle re-encrypt edilir, metadata güncellenir.

## 9. Güvenlik Audit Önerileri

V1 release öncesi öğrenci kendi self-audit'ini yapsa da, ileride:

1. **Trail of Bits / NCC pentest** — kripto kütüphane review
2. **OWASP MASVS L2 + R** uyumluluk denetimi
3. **Security.txt** — CVE bildirimi için kanal
4. **Bug bounty** ufak — HackerOne / BugCrowd

## 10. Kaynaklar

- [RFC 9106 — Argon2 Memory-Hard Function for Password Hashing](https://datatracker.ietf.org/doc/html/rfc9106)
- [NIST SP 800-38D — Recommendation for Block Cipher Modes of Operation: GCM](https://csrc.nist.gov/publications/detail/sp/800-38d/final)
- [OWASP — Password Storage Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)
- [OWASP — MASVS Mobile Application Security](https://mas.owasp.org/MASVS/)
- [HIBP — k-Anonymity API Documentation](https://haveibeenpwned.com/API/v3#PwnedPasswords)
- [cryptography paketi pub.dev](https://pub.dev/packages/cryptography)
- [NIST CAVP Test Vectors](https://csrc.nist.gov/projects/cryptographic-algorithm-validation-program)
- Bonneau, J. (2012). *The Science of Guessing*. (zxcvbn referansı)
