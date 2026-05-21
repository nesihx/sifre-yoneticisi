import 'package:flutter/services.dart';

/// Android Autofill Service ile iletişim kuran platform channel servisi.
class AutofillService {
  static const _channel = MethodChannel('com.nesihkardas.sifre_yoneticisi/autofill');

  /// Autofill servisinin desteklenip desteklenmediğini kontrol eder (Android 8.0+).
  static Future<bool> isSupported() async {
    try {
      final result = await _channel.invokeMethod<bool>('isAutofillSupported');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Bu uygulamanın autofill servisi olarak ayarlanıp ayarlanmadığını kontrol eder.
  static Future<bool> isEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>('isAutofillServiceEnabled');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Kullanıcıyı autofill ayarlarına yönlendirir.
  static Future<void> openSettings() async {
    try {
      await _channel.invokeMethod('openAutofillSettings');
    } catch (_) {}
  }

  /// Autofill save callback'ini dinler.
  /// Başka bir uygulamadan şifre kaydedildiğinde çağrılır.
  static void setOnSaveCallback(void Function(String username, String password, String domain)? callback) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAutofillSave' && callback != null) {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        callback(
          args['username'] as String? ?? '',
          args['password'] as String? ?? '',
          args['domain'] as String? ?? '',
        );
      }
    });
  }
}
