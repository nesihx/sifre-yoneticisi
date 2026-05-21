/// Uygulama genelinde kullanılan sabit değerler.
class AppConstants {
  AppConstants._();

  // ── Uygulama ──────────────────────────────────────────
  static const String appName = 'Şifre Yöneticisi';
  static const String appVersion = '1.0.0';

  // ── Argon2id KDF Parametreleri ────────────────────────
  static const int argon2MemoryKB = 65536; // 64 MiB
  static const int argon2Iterations = 3;
  static const int argon2Parallelism = 1;
  static const int argon2SaltBytes = 16;
  static const int argon2KeyBytes = 32; // 256-bit

  // ── AES-GCM ───────────────────────────────────────────
  static const int aesNonceBytes = 12;
  static const int aesTagBits = 128;

  // ── Auto-lock ─────────────────────────────────────────
  static const int autoLockMinutes = 5;
  static const int backgroundLockSeconds = 30;

  // ── Clipboard ─────────────────────────────────────────
  static const int clipboardClearSeconds = 30;

  // ── Şifre Üreteci Varsayılanları ──────────────────────
  static const int defaultPasswordLength = 20;
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 64;

  // ── HIBP ──────────────────────────────────────────────
  static const String hibpBaseUrl = 'https://api.pwnedpasswords.com';

  // ── Hive Box İsimleri ─────────────────────────────────
  static const String vaultBoxName = 'vault_entries';
  static const String settingsBoxName = 'app_settings';
}
