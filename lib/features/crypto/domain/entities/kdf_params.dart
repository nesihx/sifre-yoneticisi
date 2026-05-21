import 'package:equatable/equatable.dart';
import 'package:sifre_yoneticisi/core/constants/app_constants.dart';

/// Argon2id KDF parametreleri.
class KdfParams extends Equatable {
  final int memoryKB;
  final int iterations;
  final int parallelism;
  final int saltBytes;
  final int keyBytes;

  const KdfParams({
    this.memoryKB = AppConstants.argon2MemoryKB,
    this.iterations = AppConstants.argon2Iterations,
    this.parallelism = AppConstants.argon2Parallelism,
    this.saltBytes = AppConstants.argon2SaltBytes,
    this.keyBytes = AppConstants.argon2KeyBytes,
  });

  /// Düşük bellekli cihazlar için azaltılmış parametreler.
  const KdfParams.lowMemory()
      : memoryKB = 32768,
        iterations = 4,
        parallelism = 1,
        saltBytes = AppConstants.argon2SaltBytes,
        keyBytes = AppConstants.argon2KeyBytes;

  @override
  List<Object?> get props => [memoryKB, iterations, parallelism, saltBytes, keyBytes];
}
