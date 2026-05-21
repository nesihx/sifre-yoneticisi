import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/encrypted_blob.dart';
import 'package:sifre_yoneticisi/features/crypto/data/secure_random.dart' as app_random;

/// AES-256-GCM şifreleme/çözme — NIST SP 800-38D standardı.
class AesGcmCipher {
  final _algorithm = AesGcm.with256bits();

  /// Plaintext'i [key] ile şifreleyerek [EncryptedBlob] döndürür.
  Future<EncryptedBlob> encrypt({
    required String plaintext,
    required Uint8List key,
  }) async {
    final nonce = app_random.SecureRandom.generateBytes(12);
    final secretKey = SecretKey(key);

    final secretBox = await _algorithm.encrypt(
      utf8.encode(plaintext),
      secretKey: secretKey,
      nonce: nonce,
    );

    // SecretBox concatenatedBytes = nonce + ciphertext + mac
    // Nonce'u biliyoruz, mac'i biliyoruz, ciphertext'i çıkarabiliriz
    final concatenated = secretBox.concatenation();
    final ctStart = secretBox.nonce.length;
    final ctEnd = concatenated.length - secretBox.mac.bytes.length;

    return EncryptedBlob(
      nonce: Uint8List.fromList(secretBox.nonce),
      ciphertext: Uint8List.fromList(concatenated.sublist(ctStart, ctEnd)),
      tag: Uint8List.fromList(secretBox.mac.bytes),
    );
  }

  /// [EncryptedBlob]'u [key] ile çözerek plaintext döndürür.
  Future<String> decrypt({
    required EncryptedBlob blob,
    required Uint8List key,
  }) async {
    final secretKey = SecretKey(key);

    final secretBox = SecretBox(
      blob.ciphertext,
      nonce: blob.nonce,
      mac: Mac(blob.tag),
    );

    final decrypted = await _algorithm.decrypt(
      secretBox,
      secretKey: secretKey,
    );

    return utf8.decode(decrypted);
  }
}
