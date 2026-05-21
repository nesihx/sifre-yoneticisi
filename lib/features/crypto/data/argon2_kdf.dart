import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/derived_key.dart';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/kdf_params.dart';
import 'package:sifre_yoneticisi/features/crypto/data/secure_random.dart' as app_random;

/// Argon2id KDF wrapper — master password'den 256-bit anahtar türetir.
class Argon2Kdf {
  Future<DerivedKey> deriveKey({
    required String password,
    required Uint8List salt,
    KdfParams params = const KdfParams(),
  }) async {
    final algorithm = Argon2id(
      memory: params.memoryKB,
      iterations: params.iterations,
      parallelism: params.parallelism,
      hashLength: params.keyBytes,
    );

    final secretKey = SecretKey(utf8.encode(password));

    final newSecretKey = await algorithm.deriveKey(
      secretKey: secretKey,
      nonce: salt,
    );

    final keyBytes = await newSecretKey.extractBytes();
    return DerivedKey(Uint8List.fromList(keyBytes));
  }

  /// Yeni rastgele salt üretir.
  Uint8List generateSalt([int length = 16]) {
    return app_random.SecureRandom.generateBytes(length);
  }
}
