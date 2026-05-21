import 'dart:typed_data';
import 'package:equatable/equatable.dart';

/// Argon2id ile türetilmiş 256-bit güvenli anahtar.
class DerivedKey extends Equatable {
  final Uint8List bytes;
  
  const DerivedKey(this.bytes);
  
  int get length => bytes.length;
  
  /// RAM'den güvenli silme.
  void wipe() {
    for (int i = 0; i < bytes.length; i++) {
      bytes[i] = 0;
    }
  }
  
  @override
  List<Object?> get props => [bytes];
}
