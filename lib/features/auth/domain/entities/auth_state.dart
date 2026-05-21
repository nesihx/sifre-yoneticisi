import 'package:equatable/equatable.dart';

/// Uygulama kimlik doğrulama durumu.
enum AuthStatus {
  /// İlk açılış — master password henüz belirlenmemiş.
  initial,
  /// Master password belirlenmiş ama kasa kilitli.
  locked,
  /// Kasa açık.
  unlocked,
}

class AuthState extends Equatable {
  final AuthStatus status;
  final bool biometricAvailable;
  final bool biometricEnabled;
  final int autoLockMinutes;       // İnaktiflik süresi (dakika)
  final int backgroundLockSeconds; // Arka plan kilit süresi (saniye)
  final String? error;

  const AuthState({
    this.status = AuthStatus.initial,
    this.biometricAvailable = false,
    this.biometricEnabled = false,
    this.autoLockMinutes = 5,
    this.backgroundLockSeconds = 30,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    bool? biometricAvailable,
    bool? biometricEnabled,
    int? autoLockMinutes,
    int? backgroundLockSeconds,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      biometricAvailable: biometricAvailable ?? this.biometricAvailable,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      backgroundLockSeconds: backgroundLockSeconds ?? this.backgroundLockSeconds,
      error: error,
    );
  }

  @override
  List<Object?> get props => [status, biometricAvailable, biometricEnabled, 
    autoLockMinutes, backgroundLockSeconds, error];
}
