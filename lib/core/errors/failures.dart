import 'package:equatable/equatable.dart';

/// Uygulama genelinde hata hiyerarşisi (sealed class).
sealed class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object?> get props => [message];
}

/// Kripto işlemlerinde oluşan hatalar.
class CryptoFailure extends Failure {
  const CryptoFailure(super.message);
}

/// Yanlış master password.
class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Biyometrik kimlik doğrulama hatası.
class BiometricFailure extends Failure {
  const BiometricFailure(super.message);
}

/// Kasa okuma/yazma hatası.
class VaultFailure extends Failure {
  const VaultFailure(super.message);
}

/// Ağ hatası (HIBP gibi).
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Genel beklenmeyen hata.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}
