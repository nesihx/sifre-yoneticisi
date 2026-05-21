import 'dart:typed_data';
import 'package:equatable/equatable.dart';

/// AES-GCM şifreli veri yapısı: nonce + ciphertext + tag.
class EncryptedBlob extends Equatable {
  final Uint8List nonce;      // 12 byte
  final Uint8List ciphertext;
  final Uint8List tag;        // 16 byte (128-bit)

  const EncryptedBlob({
    required this.nonce,
    required this.ciphertext,
    required this.tag,
  });

  /// Tek bir byte dizisine dönüştür: [nonce][ciphertext][tag]
  Uint8List toBytes() {
    final result = Uint8List(nonce.length + ciphertext.length + tag.length);
    result.setRange(0, nonce.length, nonce);
    result.setRange(nonce.length, nonce.length + ciphertext.length, ciphertext);
    result.setRange(nonce.length + ciphertext.length, result.length, tag);
    return result;
  }

  /// Byte dizisinden geri çöz.
  factory EncryptedBlob.fromBytes(Uint8List bytes) {
    const nonceLen = 12;
    const tagLen = 16;
    final ctLen = bytes.length - nonceLen - tagLen;
    
    return EncryptedBlob(
      nonce: Uint8List.fromList(bytes.sublist(0, nonceLen)),
      ciphertext: Uint8List.fromList(bytes.sublist(nonceLen, nonceLen + ctLen)),
      tag: Uint8List.fromList(bytes.sublist(nonceLen + ctLen)),
    );
  }

  @override
  List<Object?> get props => [nonce, ciphertext, tag];
}
