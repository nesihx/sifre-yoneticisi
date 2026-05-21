import 'dart:math';

/// Shannon entropy hesaplayıcı — brüt force süresi tahmini dahil.
class EntropyCalculator {
  /// Shannon entropy (bit/karakter) hesapla.
  static double calculateEntropy(String password) {
    if (password.isEmpty) return 0;

    int poolSize = 0;
    bool hasLower = false, hasUpper = false, hasDigit = false, hasSymbol = false;

    for (final char in password.codeUnits) {
      if (char >= 97 && char <= 122) {
        hasLower = true;
      } else if (char >= 65 && char <= 90) {
        hasUpper = true;
      } else if (char >= 48 && char <= 57) {
        hasDigit = true;
      } else {
        hasSymbol = true;
      }
    }

    if (hasLower) poolSize += 26;
    if (hasUpper) poolSize += 26;
    if (hasDigit) poolSize += 10;
    if (hasSymbol) poolSize += 33;

    if (poolSize == 0) return 0;

    return password.length * (log(poolSize) / log(2));
  }

  /// Güvenlik seviyesi (0-4).
  static int getStrengthLevel(double entropy) {
    if (entropy < 28) return 0;
    if (entropy < 36) return 1;
    if (entropy < 60) return 2;
    if (entropy < 100) return 3;
    return 4;
  }

  /// Güvenlik seviyesi Türkçe açıklama.
  static String getStrengthLabel(double entropy) {
    switch (getStrengthLevel(entropy)) {
      case 0: return 'Çok Zayıf';
      case 1: return 'Zayıf';
      case 2: return 'Orta';
      case 3: return 'Güçlü';
      case 4: return 'Çok Güçlü';
      default: return 'Bilinmiyor';
    }
  }

  /// Brüt force süresi tahmini (saniye).
  static double estimateCrackTime(double entropy) {
    const guessesPerSecond = 1e10;
    return pow(2, entropy) / guessesPerSecond;
  }

  /// Okunabilir süre.
  static String formatCrackTime(double seconds) {
    if (seconds < 1) return 'Anında';
    if (seconds < 60) return '${seconds.toStringAsFixed(0)} saniye';
    if (seconds < 3600) return '${(seconds / 60).toStringAsFixed(0)} dakika';
    if (seconds < 86400) return '${(seconds / 3600).toStringAsFixed(0)} saat';
    if (seconds < 31536000) return '${(seconds / 86400).toStringAsFixed(0)} gün';
    if (seconds < 31536000 * 1000) return '${(seconds / 31536000).toStringAsFixed(0)} yıl';
    if (seconds < 31536000 * 1e6) return '${(seconds / (31536000 * 1000)).toStringAsFixed(0)} bin yıl';
    if (seconds < 31536000 * 1e9) return '${(seconds / (31536000 * 1e6)).toStringAsFixed(0)} milyon yıl';
    return '${(seconds / (31536000 * 1e9)).toStringAsFixed(0)} milyar yıl';
  }
}
