import 'package:local_auth/local_auth.dart';

/// Biyometrik kimlik doğrulama servisi — local_auth wrapper.
class BiometricAuthService {
  final LocalAuthentication _localAuth = LocalAuthentication();

  /// Cihaz biyometrik destekliyor mu?
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  /// Mevcut biyometrik türleri.
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// Biyometrik doğrulama yap.
  Future<bool> authenticate({
    String reason = 'Kasanızı açmak için kimliğinizi doğrulayın',
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
