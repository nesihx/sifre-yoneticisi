import 'dart:math';
import 'dart:typed_data';

/// Kriptografik güvenli rastgele sayı üreteci.
class SecureRandom {
  static final _random = Random.secure();

  /// [length] byte rastgele veri üretir.
  static Uint8List generateBytes(int length) {
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return bytes;
  }

  /// [min] ile [max] arasında rastgele int üretir.
  static int nextInt(int max) => _random.nextInt(max);
}
