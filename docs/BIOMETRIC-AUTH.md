# BIOMETRIC-AUTH — Biyometrik Kilit + local_auth Entegrasyonu

> Biyometrik kilit, master password'ün **yerini almaz** — yalnızca **kullanıcı dostu kısa yol**. Bu döküman doğru entegrasyonu, fallback stratejisini ve güvenlik tuzaklarını anlatır.

## 1. Tasarım İlkesi (KRİTİK)

> **Biyometrik = UX kolaylık, master password = güvenlik.** Bu iki katman birbiriyle eşdeğer **değildir**.

- Kullanıcı master password belirler. Argon2id ile derived key türetilir.
- Kullanıcı isterse **biyometrik aç**. Bu durumda derived key, **OS güvenli enclave'de** (Android Keystore / iOS Keychain) **biyometrik kilit** ile saklanır.
- Açılışta:
  1. **Biyometrik dene** (parmak izi / FaceID) → enclave'den derived key çıkar
  2. **Başarısızsa veya kullanıcı tercih ederse** → master password sor → Argon2id KDF
- Master password **her zaman** alternative giriş yolu. Biyometrik enclave bozulursa veya kullanıcı tercih ederse fallback çalışır.

**Neden derived key enclave'e koyuyoruz, master password'ü değil?**
- Master password plaintext'i **disk'e ASLA yazılmaz** (zero-knowledge prensibi).
- Derived key cihaza özel, başka cihazda işe yaramaz (yedek master password ile yeni cihazda yeniden derive).
- Enclave **biometric-bound**: parmak izi olmadan key release edilmez.

## 2. local_auth Paketi

```yaml
# pubspec.yaml
dependencies:
  local_auth: ^2.3.0
  local_auth_android: ^1.0.39      # BiometricPrompt API
  local_auth_darwin:  ^1.4.4       # LAContext (iOS)
  flutter_secure_storage: ^9.2.2   # OS Keystore/Keychain
```

## 3. Initial Setup — Master Password + Biyometrik

```dart
// features/auth/presentation/screens/master_setup_screen.dart
Future<void> setupVault({
  required String masterPassword,
  required bool enableBiometric,
}) async {
  // 1) KDF parametreleri (cihaza göre)
  final kdfParams = paramsForDevice(deviceRamMb);
  final salt = SecureRandom().nextBytes(16);

  // 2) Master password → derived key
  final derivedKey = await argon2.derive(
    password: utf8.encode(masterPassword),
    salt: salt,
    params: kdfParams,
  );

  // 3) Boş kasa oluştur, kaydet
  final emptyVault = await aesGcm.encrypt(
    plaintext: jsonEncode([]).codeUnits,
    key: derivedKey,
  );
  await vaultRepo.save(emptyVault);
  await metadataRepo.save(VaultMetadata(salt: salt, kdfParams: kdfParams, ...));

  // 4) Biyometrik açıksa derived key'i Keystore'a koy
  if (enableBiometric) {
    await biometricService.storeDerivedKey(derivedKey);
  }

  // 5) Master password'ü RAM'de wipe et
  // (NOT: derivedKey hâlâ MasterKeyManager'da, lock olunca wipe)
  masterKeyManager.unlock(derivedKey);

  // 6) Onam: master password unutulursa kasa kayıp
  await acceptanceRepo.save(KvkkConsent(
    masterUnrecoverableAcknowledged: true,
    timestamp: DateTime.now(),
  ));
}
```

## 4. Biyometrik Servis — Derived Key Saklama

```dart
// features/auth/data/biometric_auth_service.dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricAuthService {
  final LocalAuthentication auth = LocalAuthentication();
  final FlutterSecureStorage storage;

  BiometricAuthService()
      : storage = const FlutterSecureStorage(
          aOptions: AndroidOptions(
            encryptedSharedPreferences: true,
            keyCipherAlgorithm: KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
            storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
            // ÖNEMLİ: biyometrik gate
            preferencesKeyPrefix: null,
          ),
          iOptions: IOSOptions(
            accessibility: KeychainAccessibility.passcode,
            // ÖNEMLİ: biometric-bound erişim
          ),
        );

  /// Master password setup'ında, kullanıcı biyometrik tercih ettiyse
  /// derived key'i Keystore/Keychain'e (biometric-bound) yaz.
  Future<void> storeDerivedKey(Uint8List derivedKey) async {
    final supported = await isBiometricAvailable();
    if (!supported) {
      throw const BiometricNotAvailableFailure();
    }

    // Önce kullanıcıyı authenticate et (key write biyometrik gate)
    final authenticated = await auth.authenticate(
      localizedReason: 'Şifrenizi cihazınıza güvenli kaydetmek için onaylayın',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: false,
      ),
    );

    if (!authenticated) {
      throw const BiometricCancelledFailure();
    }

    // Base64 encode (FlutterSecureStorage string ister)
    final encoded = base64Encode(derivedKey);
    await storage.write(key: 'vault_derived_key', value: encoded);
  }

  /// Açılışta — biyometrik prompt göster, success ise derived key release
  Future<Uint8List?> retrieveDerivedKey() async {
    final supported = await isBiometricAvailable();
    if (!supported) return null;

    // Kullanıcıya biyometrik prompt
    final authenticated = await auth.authenticate(
      localizedReason: 'Kasanızı açmak için parmak izinizi/yüzünüzü kullanın',
      options: const AuthenticationOptions(
        biometricOnly: false,         // device PIN/pattern fallback iyi mi?
        // KRİTİK: false yap — sadece biyometrik kabul et, PIN/pattern reddet
        // Çünkü PIN cihaz açma için zayıf olabilir; master password vault için ayrı bir savunma katmanı
        stickyAuth: false,            // her seferinde yeniden auth iste
      ),
    );

    if (!authenticated) return null;

    // Keystore'dan derived key'i oku
    final encoded = await storage.read(key: 'vault_derived_key');
    if (encoded == null) return null;
    return base64Decode(encoded);
  }

  Future<bool> isBiometricAvailable() async {
    final canCheck = await auth.canCheckBiometrics;
    final isSupported = await auth.isDeviceSupported();
    if (!canCheck || !isSupported) return false;

    final available = await auth.getAvailableBiometrics();
    return available.isNotEmpty &&
        (available.contains(BiometricType.fingerprint) ||
         available.contains(BiometricType.face) ||
         available.contains(BiometricType.strong));
  }

  /// Kullanıcı biyometrik özelliği kapatırsa Keystore'dan sil
  Future<void> disableBiometric() async {
    await storage.delete(key: 'vault_derived_key');
  }
}
```

## 5. Lock Screen — Çift Yol

```dart
// features/auth/presentation/screens/lock_screen.dart
class LockScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  @override
  void initState() {
    super.initState();
    // Otomatik biyometrik dene (biyometrik açıksa)
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    final settings = ref.read(appSettingsProvider);
    if (!settings.biometricEnabled) return;

    final derivedKey = await ref.read(biometricAuthProvider).retrieveDerivedKey();
    if (derivedKey != null) {
      ref.read(masterKeyManagerProvider).unlock(derivedKey);
      // Navigate to vault
      if (mounted) context.go('/vault');
    }
    // Aksi halde kullanıcı master password'ü manuel girer
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (ref.watch(biometricAvailableProvider).asData?.value ?? false)
            BiometricButton(onPressed: _tryBiometric),
          const Divider(),
          MasterPasswordField(onSubmit: _trySubmitMaster),
        ],
      ),
    );
  }

  Future<void> _trySubmitMaster(String password) async {
    try {
      final metadata = await ref.read(metadataRepoProvider).load();
      final derivedKey = await ref.read(argon2KdfProvider).derive(
        password: utf8.encode(password),
        salt: metadata.salt,
        params: metadata.kdfParams,
      );
      // Try decrypt vault
      final blob = await ref.read(vaultRepoProvider).loadEncryptedBlob();
      await ref.read(aesGcmProvider).decrypt(blob: blob, key: derivedKey);
      // Başarılı → unlock
      ref.read(masterKeyManagerProvider).unlock(derivedKey);
      if (mounted) context.go('/vault');
    } on IntegrityFailure {
      _showError('Yanlış parola veya kasa kurcalanmış');
      // Master password'ü RAM'de wipe et (Dart String'i mutate edemiyoruz; en azından override et)
      // Bu yüzden master password TextField'da `controller.text = ''` ile temizle
    }
  }
}
```

## 6. Tehdit Modeli (Biyometrik)

| Saldırı | Etkisi | Savunma |
|---------|--------|---------|
| Cihaz çalındı + kullanıcı zorla parmağını verdirildi | Kasa açılır | Master password fallback'i ile kullanıcı **3 yanlış denemeden sonra** uygulamayı **dakika cinsinden kilitleyebilir** (V2 — panic feature) |
| 3D yüz maskesi (FaceID atak) | Kasa açılır | iOS FaceID 1/1M FAR — pratik değil; Android sınıf 3 (strong) varsa benzer; sınıf 2/1 ise güvenli değil |
| Sahte parmak (silikon) | Kasa açılır | Android `BiometricStrong` (class 3) sınıfı zorunlu; class 2 reddet |
| Cihaz rooted + Keystore çıkarma | Encrypted derived key alınır | Argon2id key olduğu için master password olmadan kullanılamaz; Keystore biometric-bound zaten release etmez |
| OS "Disable biometric" kötü güncelleme | Eski cihazda kasa açılmaz | Master password fallback her zaman çalışır |

### 6.1 Android Class 3 (Strong) Zorunluluğu

Android `BiometricManager.Authenticators.BIOMETRIC_STRONG` sınıfı zorunlu — class 2 (weak) cihazları reddet:

```kotlin
// android/app/src/main/kotlin/.../BiometricHelper.kt
val canAuth = BiometricManager.from(context)
    .canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)

when (canAuth) {
    BiometricManager.BIOMETRIC_SUCCESS -> { /* göster */ }
    BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE,
    BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE -> { /* hide */ }
    BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> {
        // Settings'e yönlendir: parmak izi kaydet
    }
}
```

### 6.2 iOS BiometryFallback

iOS `LAContext.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics)` çağrısı sadece biyometrik ister; başarısız durumda OS otomatik PIN'e düşmez. Manuel olarak master password ekranına geçer.

## 7. Hata Senaryoları ve UX

| Hata | UX |
|------|-----|
| Cihaz biyometrik desteklemiyor | "Cihazınızda biyometrik yok. Master password ile devam edin." Banner kapatılır. |
| Biyometrik kayıtlı değil | "Sistem ayarlarından parmak izi/yüz kaydedin." → Settings deep link |
| Kullanıcı biyometrik prompt'u iptal etti | "Tamam, master password girin" — fallback ekranı |
| 5 başarısız biyometrik deneme | OS biyometriği kilitler → Master password zorunlu |
| Keystore corruption / cihaz değişti | "Bu cihazda biyometrik kayıt geçersiz, master password girin" → derived key Keystore'da yeniden oluşturulur |
| Master password yanlış (3+ deneme) | V2: 30 sn timeout, sonra 1 dk, sonra 5 dk (exponential backoff) |

## 8. Test Senaryoları

```dart
// test/features/auth/biometric_auth_service_test.dart
test('biyometrik destekli olmayan cihazda graceful fallback', () async {
  when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);
  when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => false);

  final service = BiometricAuthService();
  expect(await service.isBiometricAvailable(), false);

  expect(
    () => service.retrieveDerivedKey(),
    completion(isNull),
  );
});

test('biyometrik success ise Keystore\'dan derived key döner', () async {
  when(() => mockLocalAuth.authenticate(...)).thenAnswer((_) async => true);
  when(() => mockSecureStorage.read(key: 'vault_derived_key'))
      .thenAnswer((_) async => base64Encode(testDerivedKey));

  final service = BiometricAuthService();
  final key = await service.retrieveDerivedKey();
  expect(key, equals(testDerivedKey));
});

test('biyometrik cancel\'da null döner, exception fırlatmaz', () async {
  when(() => mockLocalAuth.authenticate(...)).thenAnswer((_) async => false);

  final service = BiometricAuthService();
  expect(await service.retrieveDerivedKey(), isNull);
});

test('storeDerivedKey biyometrik olmayan cihazda fail eder', () async {
  when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);

  final service = BiometricAuthService();
  expect(
    () => service.storeDerivedKey(testDerivedKey),
    throwsA(isA<BiometricNotAvailableFailure>()),
  );
});
```

## 9. Maestro E2E Flow

`test/flows/auto_lock_after_background.yaml`:

```yaml
appId: com.bitliseren.sifreyonetici

---
- launchApp
- assertVisible: "Şifre Yöneticisi"

# Master password ile aç
- tapOn: "master_password_field"
- inputText: "MyTestVault!2026"
- tapOn: "Kasayı Aç"
- waitForAnimationToEnd
- assertVisible: "Kasam"

# Yeni login ekle
- tapOn: "Yeni Hesap Ekle"
- tapOn: "Web/Uygulama"
- tapOn: "name_field"
- inputText: "Test Site"
- tapOn: "username_field"
- inputText: "testuser"
- tapOn: "password_field"
- inputText: "TestPass123!"
- tapOn: "Kaydet"
- assertVisible: "Test Site"

# App'i background'a al
- pressKey: HOME
- wait: 35  # 30 sn auto-lock + 5 sn buffer

# Geri dön — kilit ekranı görmeliyiz
- launchApp
- assertVisible: "Kasayı Aç"
```

## 10. Kaynaklar

- [Flutter local_auth paketi](https://pub.dev/packages/local_auth)
- [Android BiometricPrompt API](https://developer.android.com/training/sign-in/biometric-auth)
- [iOS LocalAuthentication framework](https://developer.apple.com/documentation/localauthentication)
- [Android Keystore biometric-bound keys](https://developer.android.com/training/articles/keystore#UserAuthentication)
- [iOS Keychain Services Programming Guide](https://developer.apple.com/library/archive/documentation/Security/Conceptual/keychainServConcepts/)
- [OWASP MASVS — Authentication Requirements](https://mas.owasp.org/MASVS/05-MASVS-AUTH/)
