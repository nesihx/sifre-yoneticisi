# DATA-MODEL — Şifre Yöneticisi

> Bu uygulama yalnızca **iki Hive box** kullanır: `vault` (encrypted blob) ve `vault_metadata` (KDF parametreleri + salt — public ama integrity protected). **Hiçbir backend yok V1'de.**

## 1. Yerel Veri (Hive 4)

### 1.1 Box Listesi

| Box | Type | Encrypted | Açıklama |
|-----|------|-----------|----------|
| `vault` | `EncryptedBlob` | ✅ AES-GCM | Kullanıcı kasası — entry'ler şifreli serialize |
| `vault_metadata` | `VaultMetadata` | ❌ public | KDF parametreleri, salt, version (HMAC ile integrity) |
| `app_settings` | `AppSettings` | ❌ | Tema, dil, auto-lock süresi (hassas değil) |
| `clipboard_state` | (RAM only) | ❌ | 30 sn timer state |

> **Önemli:** `vault_metadata` plaintext'tir ama HMAC-SHA-256 ile integrity korumalıdır. Kurcalanırsa kasa açılmaz.

### 1.2 Public Metadata — `VaultMetadata`

```dart
// domain/entities/vault_metadata.dart
@HiveType(typeId: 1)
class VaultMetadata extends Equatable {
  @HiveField(0) final int version;                 // şema versiyonu (migration için)
  @HiveField(1) final List<int> salt;              // 16 byte cryptographic random
  @HiveField(2) final KdfParams kdfParams;
  @HiveField(3) final CipherAlgorithm cipher;      // aesGcm | chacha20Poly1305
  @HiveField(4) final DateTime createdAt;
  @HiveField(5) final DateTime lastModifiedAt;
  @HiveField(6) final int entryCount;              // soft hint
  @HiveField(7) final List<int> hmacOfMetadata;    // HMAC-SHA-256(key=derivedKey, value=other fields)
}

@HiveType(typeId: 2)
class KdfParams extends Equatable {
  @HiveField(0) final KdfAlgorithm algorithm;      // argon2id (default), pbkdf2 (legacy)
  @HiveField(1) final int memoryKb;                // 65536 (64 MiB) default
  @HiveField(2) final int iterations;              // 3 default
  @HiveField(3) final int parallelism;             // 1 (mobil için default)
  @HiveField(4) final int outputBytes;             // 32 (256 bit AES key)
}

@HiveType(typeId: 3)
enum KdfAlgorithm { argon2id, pbkdf2Sha256 }      // pbkdf2 sadece legacy migration

@HiveType(typeId: 4)
enum CipherAlgorithm { aesGcm256, chacha20Poly1305 }
```

> `salt` ve `kdfParams` **public** olabilir — salt'ın amacı rainbow table saldırılarına karşı; gizli kalmasına gerek yok. Buna karşılık **HMAC** ile integrity korunur ki kötü niyetli biri parametreleri zayıflatamasın (örn. iter=1 yapma saldırısı).

### 1.3 Encrypted Blob — `vault` Box

```dart
// domain/entities/encrypted_blob.dart
@HiveType(typeId: 5)
class EncryptedBlob extends Equatable {
  @HiveField(0) final List<int> nonce;             // 12 byte (GCM)
  @HiveField(1) final List<int> ciphertext;        // entry list serialize edilmiş + AES-GCM
  @HiveField(2) final List<int> authTag;           // 16 byte GCM tag
  @HiveField(3) final int version;                 // şifreleme versiyonu

  /// Decrypt ettikten sonra plaintext bytes deserialize edilir → List<VaultEntry>
}
```

### 1.4 Plaintext Entry'ler (Sadece RAM)

> **Bu sınıflar disk'e ASLA yazılmaz.** Sadece kasa açıkken RAM'de yaşar.

```dart
// domain/entities/vault_entry.dart
sealed class VaultEntry {
  String get id;
  String get name;
  DateTime get createdAt;
  DateTime get modifiedAt;
  EntryKind get kind;
}

enum EntryKind { login, card, secureNote, identity }

class LoginEntry extends VaultEntry {
  @override final String id;                       // uuid v4
  @override final String name;                     // "Gmail - kişisel"
  final String username;
  final String password;                            // plain — RAM'de
  final List<String> urls;                          // autofill için (V2)
  final String? notes;
  final List<String> tags;
  final String? totpSeed;                           // base32 — V2
  final DateTime lastUsedAt;
  final DateTime passwordChangedAt;
  @override final DateTime createdAt;
  @override final DateTime modifiedAt;
  @override final EntryKind kind = EntryKind.login;
}

class CardEntry extends VaultEntry {
  final String cardholderName;
  final String cardNumber;                          // 16 dijit, plain
  final String expirationMonth;                     // "MM"
  final String expirationYear;                      // "YY"
  final String cvv;                                 // 3-4 dijit
  final String? pin;                                // 4-6 dijit (opsiyonel)
  final String? bankName;
  // ... base'den gelenler
}

class SecureNoteEntry extends VaultEntry {
  final String body;                                // markdown text
  // ... base
}

class IdentityEntry extends VaultEntry {
  final String? title;                              // Bay/Bayan
  final String firstName;
  final String? middleName;
  final String lastName;
  final String? tcKimlikNo;                         // 11 dijit (TR)
  final String? passportNumber;
  final String? phone;
  final String? email;
  final Address? address;
  // ... base
}
```

**Ortak hassasiyet:** Hiçbir entry sınıfı `toString()` override etmez ki şifre yanlışlıkla loglanmasın. `VaultEntry.toJson()` çağrıldığında `password` ve `cvv` "***" ile maskelenir; sadece `toEncryptedBytes()` gerçek değeri döner (encryption pipeline'da).

## 2. Şema Dönüşüm Diyagramı (ER)

```
┌──────────────────────┐
│ VaultMetadata        │ (public, integrity-protected with HMAC)
│  · salt              │
│  · kdfParams         │
│  · cipher            │
│  · hmacOfMetadata    │
└──────────────────────┘
         │ derives key (Argon2id)
         ▼
┌──────────────────────┐
│ DerivedKey           │ (RAM only, 256-bit, SecureBytes)
│  · TTL 5 dk          │
│  · wipe on lock      │
└──────────────────────┘
         │ AES-GCM encrypt/decrypt
         ▼
┌──────────────────────┐         ┌─────────────────┐
│ EncryptedBlob        │         │ Plaintext       │
│  · nonce (12 byte)   │ ◄─────► │ List<VaultEntry>│
│  · ciphertext        │         │ (sealed class)  │
│  · authTag (16 byte) │         └─────────────────┘
└──────────────────────┘                  │
                                          │ in-memory only
                                          ▼
                          ┌────────┬────────┬───────────┬──────────┐
                          │ Login  │ Card   │ SecureNote│ Identity │
                          └────────┴────────┴───────────┴──────────┘
```

## 3. Backend (Yok — V1 offline)

V1'de hiçbir backend yoktur. V2'de **self-host Vaultwarden uyumlu** E2E sync için aşağıdaki şema önerilir:

```sql
-- V2 ÖRNEK ŞEMA (henüz implement edilmedi)

-- users (auth)
CREATE TABLE users (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email           VARCHAR(255) UNIQUE NOT NULL,
  master_key_hash VARCHAR(60) NOT NULL,            -- bcrypt(Argon2id derived key) — ZK proof
  salt            BYTEA NOT NULL,
  kdf_params_json JSONB NOT NULL,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- vault_blobs (E2E encrypted; server NEVER sees plaintext)
CREATE TABLE vault_blobs (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID REFERENCES users(id) ON DELETE CASCADE,
  ciphertext      BYTEA NOT NULL,                  -- AES-GCM encrypted blob
  nonce           BYTEA NOT NULL,
  auth_tag        BYTEA NOT NULL,
  version         INTEGER NOT NULL,
  client_version  INTEGER NOT NULL,                -- conflict resolution
  uploaded_at     TIMESTAMPTZ DEFAULT NOW()
);

-- sync_devices (kullanıcının cihazları)
CREATE TABLE sync_devices (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID REFERENCES users(id) ON DELETE CASCADE,
  device_name     VARCHAR(80),                     -- "Mehmet'in iPhone'u"
  device_pubkey   BYTEA NOT NULL,                  -- E2E pairing public key
  paired_at       TIMESTAMPTZ DEFAULT NOW(),
  last_sync_at    TIMESTAMPTZ
);
```

**Server, kullanıcının plain şifrelerini ASLA göremez.** Tek yapabileceği storage + bandwidth.

## 4. Veri Yaşam Döngüsü

| Veri | Konum | Saklama Süresi | Silme Tetikleyici |
|------|-------|----------------|-------------------|
| EncryptedBlob | Yerel Hive | Süresiz (kullanıcı silmedikçe) | Kullanıcı manuel |
| VaultMetadata | Yerel Hive | Süresiz | Kullanıcı |
| DerivedKey | RAM (SecureBytes) | 5 dk TTL veya 30 sn background | Auto-lock veya manuel |
| Plaintext entries | RAM (Provider state) | Kasa açık olduğu sürece | Lock veya app close |
| Master password | RAM (string, gerekli süre kadar) | KDF tamamlanır tamamlanmaz wipe | Hemen (gözle görülür ms) |
| Clipboard (paste) | OS Clipboard | 30 sn | Timer |
| Backup .pwm dosyası | Kullanıcı seçimi (lokal/cloud) | Kullanıcı yönetir | — |
| Sentry crash log | Network → Sentry | 90 gün (Sentry policy) | — (PII scrubbing aktif) |

## 5. Hive Migrations

```dart
// app/lib/main.dart — init
await Hive.initFlutter();
Hive
  ..registerAdapter(VaultMetadataAdapter())        // typeId 1
  ..registerAdapter(KdfParamsAdapter())            // typeId 2
  ..registerAdapter(KdfAlgorithmAdapter())         // typeId 3
  ..registerAdapter(CipherAlgorithmAdapter())      // typeId 4
  ..registerAdapter(EncryptedBlobAdapter())        // typeId 5
  ..registerAdapter(AppSettingsAdapter());         // typeId 6

// vault_metadata public box
await Hive.openBox<VaultMetadata>('vault_metadata');

// vault box — Hive'ın kendi encryption'ı KULLANILMAZ; biz AES-GCM ile blob şifreleriz
// Hive box'ında EncryptedBlob (zaten şifreli) saklanır
await Hive.openBox<EncryptedBlob>('vault');

// settings (hassas değil)
await Hive.openBox<AppSettings>('app_settings');
```

> **Dikkat:** Hive'ın yerleşik `HiveAesCipher` kullanmıyoruz çünkü o key'i `flutter_secure_storage`'da tutar — bizim "master key sadece RAM" hedefimizle çelişir. Kendi blob şifrelememizi ekleyip Hive'ı sadece byte container olarak kullanırız.

## 6. Şifre Üreteci için Wordlist

`assets/data/eff_large_wordlist.txt` — EFF Large Wordlist (7776 kelime, 12.9 bit/kelime entropy):

```
abacus
abdomen
abdominal
abide
abiding
ability
ablaze
able
abnormal
abrasion
abrasive
abreast
...
```

Diceware passphrase üretimi:

```dart
// domain/services/passphrase_generator.dart
class PassphraseGenerator {
  final List<String> wordlist;     // 7776 EFF kelime
  final Random random;             // Random.secure()

  /// 6 kelimeli passphrase = 6 × log2(7776) ≈ 77.5 bit entropy
  /// 7 kelimeli passphrase ≈ 90.5 bit (önerili minimum)
  String generate({int wordCount = 7, String separator = '-'}) {
    final words = List.generate(wordCount, (_) {
      final idx = random.nextInt(wordlist.length);
      return wordlist[idx];
    });
    return words.join(separator);
  }
}

// Örnek: "correct-horse-battery-staple-marina-volcano-cyclone"
```

## 7. Güvenlik Skoru Hesabı (Saf Dart)

```dart
// domain/services/vault_health_calculator.dart
class VaultHealthCalculator {
  /// 0-100 arası genel sağlık skoru
  VaultHealth calculate(List<LoginEntry> entries, Set<String> breachedHashes) {
    if (entries.isEmpty) return VaultHealth.empty();

    final weakCount = entries.where((e) => entropyOf(e.password) < 60).length;
    final duplicates = _findDuplicates(entries);
    final breached = entries.where((e) =>
        breachedHashes.contains(_sha1Prefix(e.password))).length;
    final old = entries.where((e) =>
        DateTime.now().difference(e.passwordChangedAt).inDays > 365).length;

    // Skor formülü (basit ağırlıklı):
    // - Her zayıf şifre: -3 puan
    // - Her duplicate: -2 puan (her grup)
    // - Her breached: -10 puan
    // - Her eski: -1 puan
    final penalty = (weakCount * 3) + (duplicates.length * 2) + (breached * 10) + (old * 1);
    final score = max(0, 100 - penalty);

    return VaultHealth(
      score: score,
      weakCount: weakCount,
      duplicateGroups: duplicates,
      breachedCount: breached,
      oldCount: old,
    );
  }
}
```

## 8. Test Veri Seti

`test/fixtures/vault_test_seed.json`:

```json
{
  "version": 1,
  "salt": "base64...",
  "kdfParams": { "algorithm": "argon2id", "memoryKb": 65536, "iterations": 3, "parallelism": 1 },
  "entries": [
    {"kind": "login", "name": "Gmail", "username": "test@example.com", "password": "Tr0ub4dor&3"},
    {"kind": "login", "name": "GitHub", "username": "testuser",         "password": "Tr0ub4dor&3"},
    {"kind": "login", "name": "Twitter", "username": "@test",           "password": "12345678"},
    {"kind": "card",  "name": "Garanti BBVA", "cardNumber": "4321987654321234", "cvv": "123"}
  ]
}
```

> Bu seed'in security skoru: ~65 (zayıf "12345678" + duplicate "Tr0ub4dor&3").

## 9. Backup / Export Format

`.pwm` dosyası — **şifreli** export. Master password ile çözülür:

```
PWM Header (binary):
┌─────────────────────────────────────────────┐
│ MAGIC          (4 byte): "PWM\x01"           │
│ Version        (2 byte): 0x0001              │
│ KDF salt       (16 byte)                     │
│ KDF params     (variable, JSON encoded)      │
│ Nonce          (12 byte)                     │
│ Auth tag       (16 byte)                     │
│ Ciphertext     (variable — entries blob)     │
└─────────────────────────────────────────────┘
```

İmport edildiğinde aynı master password ile decrypt edilir. Cross-device transfer için ideal.
