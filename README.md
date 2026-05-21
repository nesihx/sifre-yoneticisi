# 📁 Şifre Yöneticisi — Flutter Kaynak Kodu

Bu klasör, Şifre Yöneticisi uygulamasının Flutter kaynak kodunu içerir.

---

## 🚀 Hızlı Başlangıç

```bash
# Bağımlılıkları yükle
flutter pub get

# Debug modda çalıştır
flutter run

# Release APK oluştur
flutter build apk --release
```

---

## 📂 Klasör Yapısı (Clean Architecture — Feature-First)

```
lib/
├── main.dart                           # Uygulama giriş noktası
├── app.dart                            # MaterialApp ve routing
│
├── core/                               # 🔧 Paylaşılan çekirdek modüller
│   ├── constants/
│   │   └── app_constants.dart          # Sabitler (timeout, şifre uzunlukları)
│   ├── errors/
│   │   └── failures.dart               # Failure sınıfları
│   ├── lifecycle/
│   │   └── auto_lock_observer.dart     # Otomatik kilit observer
│   ├── providers/
│   │   └── providers.dart              # Global Riverpod provider'ları
│   └── theme/
│       └── app_theme.dart              # Tema tanımları (Claude design)
│
└── features/                           # 🎯 Özellik modülleri
    │
    ├── auth/                           # 🔐 Kimlik Doğrulama
    │   ├── data/
    │   │   ├── biometric_auth_service.dart
    │   │   └── secure_storage_service.dart
    │   ├── domain/
    │   │   └── entities/
    │   │       └── auth_state.dart
    │   └── presentation/
    │       └── screens/
    │           ├── lock_screen.dart        # Kilit açma ekranı
    │           ├── master_setup_screen.dart # İlk kurulum
    │           └── settings_screen.dart     # Ayarlar
    │
    ├── autofill/                       # 🤖 Android Autofill
    │   └── autofill_service.dart       # Platform channel servisi
    │
    ├── crypto/                         # 🔒 Şifreleme Modülü
    │   ├── data/
    │   │   ├── aes_gcm_cipher.dart     # AES-256-GCM şifreleme
    │   │   ├── argon2_kdf.dart         # Argon2id anahtar türetme
    │   │   └── secure_random.dart      # Kriptografik random
    │   ├── domain/
    │   │   └── entities/
    │   │       ├── derived_key.dart
    │   │       ├── encrypted_blob.dart
    │   │       └── kdf_params.dart
    │   └── services/
    │       └── master_key_manager.dart # Anahtar yönetimi
    │
    ├── generator/                      # 🎲 Şifre Üreteci
    │   ├── domain/
    │   │   └── services/
    │   │       ├── entropy_calculator.dart
    │   │       └── password_generator.dart
    │   └── presentation/
    │       └── screens/
    │           └── generator_screen.dart
    │
    ├── security_audit/                 # 🛡️ Güvenlik Analizi
    │   ├── domain/
    │   │   └── services/
    │   │       ├── duplicate_detector.dart
    │   │       ├── hibp_pwned_checker.dart  # HIBP API
    │   │       └── weak_password_detector.dart
    │   └── presentation/
    │       └── screens/
    │           └── security_score_screen.dart
    │
    └── vault/                          # 🗄️ Şifre Kasası
        ├── data/
        │   └── vault_repository_impl.dart
        ├── domain/
        │   ├── entities/
        │   │   └── vault_entry.dart
        │   └── repositories/
        │       └── vault_repository.dart
        └── presentation/
            └── screens/
                ├── entry_form_screen.dart   # Hesap ekleme/düzenleme
                └── vault_list_screen.dart   # Ana liste ekranı
```

---

## 🤖 Android Native Kodu

```
android/app/src/main/
├── kotlin/com/nesihkardas/sifre_yoneticisi/
│   ├── MainActivity.kt              # Platform channel + FLAG_SECURE
│   └── SifreAutofillService.kt      # Android AutofillService
├── res/
│   ├── drawable/
│   │   └── ic_launcher_foreground.xml  # Adaptive icon foreground
│   ├── mipmap-*/
│   │   └── ic_launcher.png          # Launcher ikonları
│   ├── values/
│   │   └── ic_launcher_background.xml  # Icon arka plan rengi
│   └── xml/
│       └── autofill_service_config.xml # Autofill metadata
└── AndroidManifest.xml              # İzinler ve servis tanımları
```

---

## ✅ Clean Architecture Kontrol Listesi

| Kural | Durum |
|-------|-------|
| Domain katmanı framework'e bağımlı değil | ✅ |
| Data katmanı domain interface'lerini implemente ediyor | ✅ |
| Presentation katmanı sadece domain'e bağımlı | ✅ |
| Her feature kendi klasöründe izole | ✅ |
| Dependency injection Riverpod ile | ✅ |
| Entity'ler immutable (freezed/equatable) | ✅ |

---

## 🎨 Tema Sistemi

Uygulama Claude design ilhamıyla minimal bir tema kullanır:

```dart
// Renk Paleti
static const Color primary = Color(0xFFD97706);      // Warm Amber
static const Color surface = Color(0xFFFAFAFA);      // Off-white
static const Color text = Color(0xFF1F2937);         // Dark gray
static const Color textSecondary = Color(0xFF6B7280); // Medium gray
static const Color border = Color(0xFFE5E7EB);       // Light gray
static const Color success = Color(0xFF059669);      // Green
static const Color error = Color(0xFFDC2626);        // Red
static const Color warning = Color(0xFFF59E0B);      // Orange
```

---

## 📱 Ekranlar

| Ekran | Dosya | Açıklama |
|-------|-------|----------|
| Master Kurulum | `master_setup_screen.dart` | İlk şifre belirleme |
| Kilit Ekranı | `lock_screen.dart` | Şifre/biyometrik giriş |
| Kasa Listesi | `vault_list_screen.dart` | Kayıtlı hesaplar |
| Hesap Formu | `entry_form_screen.dart` | Ekleme/düzenleme |
| Şifre Üreteci | `generator_screen.dart` | Güçlü şifre oluşturma |
| Güvenlik Skoru | `security_score_screen.dart` | Şifre analizi |
| Ayarlar | `settings_screen.dart` | Uygulama ayarları |

---

## 🔧 Bağımlılıklar

```yaml
dependencies:
  flutter_riverpod: ^2.4.0      # State management
  hive: ^2.2.3                  # Local database
  hive_flutter: ^1.1.0          # Hive Flutter adapter
  flutter_secure_storage: ^9.0.0 # Secure key storage
  cryptography: ^2.7.0          # AES-GCM, Argon2id
  local_auth: ^2.1.6            # Biyometrik auth
  http: ^1.1.0                  # HIBP API
  share_plus: ^7.2.1            # Export paylaşımı
  file_picker: ^6.1.1           # Import dosya seçimi
```

---

## 🐛 Hata Ayıklama

### FLAG_SECURE (Ekran Görüntüsü)

Production'da ekran görüntüsü engellenir. Geliştirme için:

```kotlin
// MainActivity.kt - Satır 16-24
// Yorum satırına alarak devre dışı bırakın:
// window.setFlags(
//     WindowManager.LayoutParams.FLAG_SECURE,
//     WindowManager.LayoutParams.FLAG_SECURE
// )
```

### Autofill Test

1. Ayarlar > Autofill servisi > Şifre Yöneticisi seçin
2. Chrome'da bir siteye gidin
3. Kullanıcı adı alanına tıklayın
4. Autofill önerisi görünmeli

### Hive Veritabanı Sıfırlama

```dart
// main.dart'ta Hive.deleteFromDisk() çağırın
await Hive.deleteFromDisk();
```

---

## 📄 Lisans

MIT License — Detaylar için ana dizindeki [LICENSE](../LICENSE) dosyasına bakın.
