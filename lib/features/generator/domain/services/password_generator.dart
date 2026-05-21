import 'dart:math';

/// Kriptografik güvenli şifre üreteci — Random.secure() kullanır.
class PasswordGenerator {
  static final _random = Random.secure();

  static const _lowercase = 'abcdefghijkmnopqrstuvwxyz';
  static const _uppercase = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const _digits = '23456789';
  static const _symbols = r'!@#$%^&*()_+-=[]{}|;:,.<>?';
  
  // Tam karakter setleri (belirsiz karakterler dahil)
  static const _lowercaseFull = 'abcdefghijklmnopqrstuvwxyz';
  static const _uppercaseFull = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _digitsFull = '0123456789';

  /// Rastgele şifre üret.
  static String generate({
    int length = 20,
    bool uppercase = true,
    bool lowercase = true,
    bool digits = true,
    bool symbols = true,
    bool avoidAmbiguous = true,
  }) {
    String chars = '';
    final required = <String>[];

    if (lowercase) {
      final set = avoidAmbiguous ? _lowercase : _lowercaseFull;
      chars += set;
      required.add(set[_random.nextInt(set.length)]);
    }
    if (uppercase) {
      final set = avoidAmbiguous ? _uppercase : _uppercaseFull;
      chars += set;
      required.add(set[_random.nextInt(set.length)]);
    }
    if (digits) {
      final set = avoidAmbiguous ? _digits : _digitsFull;
      chars += set;
      required.add(set[_random.nextInt(set.length)]);
    }
    if (symbols) {
      chars += _symbols;
      required.add(_symbols[_random.nextInt(_symbols.length)]);
    }

    if (chars.isEmpty) {
      chars = _lowercaseFull + _uppercaseFull + _digitsFull;
    }

    // Gerekli karakterleri yerleştir, geri kalan rastgele
    final password = List<String>.generate(length, (i) {
      if (i < required.length) return required[i];
      return chars[_random.nextInt(chars.length)];
    });

    // Fisher-Yates shuffle
    for (int i = password.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final temp = password[i];
      password[i] = password[j];
      password[j] = temp;
    }

    return password.join();
  }
}
