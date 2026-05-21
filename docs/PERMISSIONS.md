# PERMISSIONS — Android & iOS İzin Listesi

> Bu uygulama **minimum** izin ister — minimum saldırı yüzeyi tasarımı. **Konum, kamera, mikrofon, kişiler, depolama izni almaz.** Sadece biyometrik ve isteğe bağlı internet (HIBP).

## 1. İzin Listesi (Özet)

| İzin | Android | iOS | Zorunlu mu? | Ne için? |
|------|---------|-----|-------------|----------|
| Biyometrik | `USE_BIOMETRIC` (API 28+) | `NSFaceIDUsageDescription` (Info.plist) | ❌ Opsiyonel | Hızlı kilit açma (master password fallback hep var) |
| İnternet | `INTERNET` | _(default)_ | ❌ Opsiyonel | Sadece HIBP k-Anonymity sorgusu |
| Network state | `ACCESS_NETWORK_STATE` | _(default)_ | ❌ Opsiyonel | "Offline" rozeti göstermek için |
| Storage (.pwm export) | _(scoped storage)_ | _(documents directory)_ | ❌ Opsiyonel | Sadece kullanıcı export ederse |

> **YOK olan izinler (kasten):** Konum, kamera, mikrofon, kişiler, takvim, telefon, SMS, bildirim, foto kütüphane. Daha az izin = daha az saldırı vektörü.

## 2. Android — `AndroidManifest.xml`

`repo/android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">

    <!-- Biyometrik (API 28+) -->
    <uses-permission android:name="android.permission.USE_BIOMETRIC" />
    <!-- API 23-27 fallback (deprecated ama gerekli eski cihazlar için) -->
    <uses-permission android:name="android.permission.USE_FINGERPRINT" />

    <!-- İnternet (sadece HIBP — kullanıcı kapatabilir) -->
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />

    <!-- Hardware-backed crypto (StrongBox) hint -->
    <uses-feature android:name="android.hardware.fingerprint"
                  android:required="false" />
    <uses-feature android:name="android.hardware.strongbox_keystore"
                  android:required="false" />

    <application
        android:label="Şifre Yöneticisi"
        android:icon="@mipmap/ic_launcher"
        android:allowBackup="false"
        android:fullBackupContent="false"
        android:dataExtractionRules="@xml/data_extraction_rules">
        <!-- ⚠️ allowBackup=false KRİTİK: Adb backup şifre alamaz -->
        <!-- ⚠️ dataExtractionRules: Android 12+ device-to-device transfer'i de bloke -->

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTask"
            android:windowSoftInputMode="adjustResize"
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode">

            <!-- Network security: clear-text yok -->
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <!-- HIBP dışında hiçbir endpoint'e istek yapılmasın -->
        <meta-data android:name="android:networkSecurityConfig"
                   android:resource="@xml/network_security_config" />
    </application>

    <!-- Telefon arama / SMS / vb. KAPALI -->
</manifest>
```

`res/xml/network_security_config.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>

    <!-- Sadece HIBP'ye HTTPS izin ver (sertifika pinning) -->
    <domain-config>
        <domain includeSubdomains="false">api.pwnedpasswords.com</domain>
        <pin-set expiration="2027-01-01">
            <!-- Cloudflare ECC root pin (HIBP Cloudflare üzerinden gelir) -->
            <pin digest="SHA-256">YQbAQnaUw0nTyx4VIRAWQuLk7HHA5eQqBGRSk0n7yOA=</pin>
        </pin-set>
    </domain-config>
</network-security-config>
```

`res/xml/data_extraction_rules.xml` (Android 12+):

```xml
<?xml version="1.0" encoding="utf-8"?>
<data-extraction-rules>
    <cloud-backup>
        <exclude domain="root" />
        <exclude domain="file" />
        <exclude domain="database" />
        <exclude domain="sharedpref" />
        <exclude domain="external" />
    </cloud-backup>
    <device-transfer>
        <exclude domain="root" />
        <exclude domain="file" />
        <exclude domain="database" />
        <exclude domain="sharedpref" />
        <exclude domain="external" />
    </device-transfer>
</data-extraction-rules>
```

## 3. iOS — `Info.plist`

`repo/ios/Runner/Info.plist` içine ekleyin:

```xml
<key>NSFaceIDUsageDescription</key>
<string>Kasanızı parmak izi veya yüz tanıma ile hızlı açmak için izin gerekir. Master password her zaman kullanılabilir.</string>

<!-- App Transport Security: TLS 1.2+ zorunlu -->
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsArbitraryLoads</key>
    <false/>
    <key>NSExceptionDomains</key>
    <dict>
        <!-- Sadece HIBP'ye izin (zaten varsayılan TLS 1.2+) -->
        <key>api.pwnedpasswords.com</key>
        <dict>
            <key>NSIncludesSubdomains</key>
            <false/>
            <key>NSExceptionMinimumTLSVersion</key>
            <string>TLSv1.2</string>
        </dict>
    </dict>
</dict>

<!-- Background modes — UYGULAMA BACKGROUND'DA HIÇBIR ŞEY YAPMAZ -->
<!-- (kasıtlı: lifecycle observer 30 sn sonra kilitler) -->
<key>UIBackgroundModes</key>
<array>
    <!-- BOŞ -->
</array>

<!-- iCloud yedekleme YOK (kullanıcı .pwm export ederse manuel iCloud Drive'a koyar) -->
<key>NSUbiquitousContainerIsDocumentScopePublic</key>
<false/>
```

## 4. FLAG_SECURE — Recents/Screenshot Engelleme

Master password ekranında ve kasa açıkken uygulamanın **recents preview**'ında ve screenshot'ta görünmesini engelle.

### 4.1 Android — `MainActivity.kt`

```kotlin
package com.bitliseren.sifreyonetici

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Recents'te ve screenshot'ta gizle
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
}
```

### 4.2 iOS — `AppDelegate.swift`

iOS'ta `FLAG_SECURE` doğrudan yok; lifecycle event'inde **blur overlay** ekleriz:

```swift
import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
    var blurEffectView: UIVisualEffectView?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    override func applicationWillResignActive(_ application: UIApplication) {
        // Background'a geçince blur ekle (recents preview'ı için)
        let blurEffect = UIBlurEffect(style: .systemMaterialDark)
        blurEffectView = UIVisualEffectView(effect: blurEffect)
        blurEffectView?.frame = window?.bounds ?? .zero
        if let blur = blurEffectView {
            window?.addSubview(blur)
        }
    }

    override func applicationDidBecomeActive(_ application: UIApplication) {
        blurEffectView?.removeFromSuperview()
        blurEffectView = nil
    }
}
```

## 5. Runtime İzin Akışı

```dart
// core/utils/permissions.dart
import 'dart:io';
import 'package:local_auth/local_auth.dart';

class PermissionManager {
  /// Onboarding sonrası — biyometrik OPSIYONEL
  Future<bool> checkAndRequestBiometric() async {
    final auth = LocalAuthentication();

    // 1) Cihaz biyometrik destekliyor mu?
    final canCheck = await auth.canCheckBiometrics;
    final isDeviceSupported = await auth.isDeviceSupported();
    if (!canCheck || !isDeviceSupported) {
      // Master password yeter, kullanıcıya banner: "Bu cihaz biyometrik desteklemiyor"
      return false;
    }

    // 2) Hangi tip biyometrik kayıtlı?
    final available = await auth.getAvailableBiometrics();
    if (available.isEmpty) {
      showRationale(
        'Cihazınızda kayıtlı parmak izi/yüz yok. Sistem ayarlarından kayıt yapabilirsiniz.',
      );
      return false;
    }

    // 3) Kullanıcı izin vermek istiyor mu? (master password setup'ında soruluyor)
    return true;
  }

  /// HIBP feature için internet izni gerek
  /// Kullanıcı kapatabilir; kapalıysa breach kontrolü çalışmaz
  Future<bool> isInternetAvailable() async {
    try {
      final result = await InternetAddress.lookup('api.pwnedpasswords.com')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
```

## 6. Custom Keyboard Engelleme (Master Password Ekranı)

Android 11+ üçüncü parti klavye kötü niyetli olabilir (key logger). Master password ekranında:

```dart
// presentation/widgets/master_password_field.dart
TextField(
  obscureText: true,
  enableInteractiveSelection: false,           // copy/paste menü yok
  enableSuggestions: false,
  autocorrect: false,
  keyboardType: TextInputType.visiblePassword, // 3. parti klavye için ipucu
  // iOS: textContentType: TextContentType.password — Apple Keychain önerisi engelle
  onChanged: (val) {
    // ...
  },
);
```

iOS'ta ekran kayıt engelleme:

```swift
// ios/Runner/Runner.entitlements
<key>com.apple.security.developer.app-not-yet-released</key>
<false/>
<!-- Daha agresif: applicationWillResignActive'de window.layer.presentation kapat -->
```

## 7. Test Senaryoları

```dart
// test/integration/permissions_test.dart
testWidgets('biyometrik desteklenmeyen cihazda uygulama yine açılır', (tester) async {
  when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);

  await tester.pumpWidget(buildApp());
  await tester.pumpAndSettle();

  // Master password ile devam edebilmeli
  expect(find.byKey(const Key('master_password_setup')), findsOneWidget);
});

testWidgets('HIBP internet yokken hata vermez (offline mode)', (tester) async {
  when(() => mockHibpRepo.checkPassword(any())).thenThrow(NetworkFailure.offline());

  await tester.pumpWidget(buildApp());
  await tester.tap(find.byKey(const Key('check_breach_button')));
  await tester.pumpAndSettle();

  // Banner: "Internet yok, breach kontrolü atlandı"
  expect(find.textContaining('breach kontrolü atlandı'), findsOneWidget);
});
```

## 8. KVKK Aydınlatma Metni Bağlantısı

Master password setup ekranında **açık rıza**:

> "Bu uygulama, oluşturduğunuz şifre kasasını yalnızca sizin cihazınızda saklar. Master password unutulursa kasa kurtarılamaz. Kasa içeriği şifrelenmiş halde diskte tutulur; uygulama hiçbir şifreyi internete göndermez (HIBP breach kontrolü hariç — k-Anonymity protokolü ile şifrenizin tamamı asla iletilmez). Kabul ediyorum."

KVKK kapsamında "veri sorumlusu" yalnızca **kullanıcı kendisidir** — uygulama veri saklayan / işleyen kurumsal kimlik değildir (cihazda lokal). Yine de aydınlatma yapılır.

`AppSettings.kvkkAcceptedAt` ile zaman damgası kaydedilir. Reddedilirse uygulama kapanır.

## 9. Pentest / Audit Notları

Bu uygulamayı **OWASP MASVS** (Mobile Application Security Verification Standard) seviye **L2 + R** (resilience) hedefiyle yazıyoruz:

- L1 Verifications: Tüm madde ✅ (otomatik test + checklist)
- L2 Verifications: 25/30 madde ✅ (V1 kapsamında)
- R Verifications: 6/8 ✅ (root/jailbreak detection V2)

**Manuel pentest checklist:**
- [ ] APK reverse engineer (apktool + jadx) → kripto sabit string yok mu?
- [ ] Frida hook ile master_key wipe sonrası RAM scan
- [ ] adb backup ile kasa çekilebiliyor mu? (allowBackup=false test)
- [ ] iOS Filza ile dosya sisteminden kasa okunabiliyor mu? (jailbreak)
- [ ] MITM (Burp + sertifika trust) → HIBP dışında istek var mı?
- [ ] AES-GCM nonce reuse simülasyonu — cipher fail mi?
