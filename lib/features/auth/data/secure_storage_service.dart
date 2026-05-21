import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Android Keystore / iOS Keychain ile güvenli depolama.
class SecureStorageService {
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const _saltKey = 'vault_salt';
  static const _hashKey = 'master_hash';
  static const _biometricKey = 'biometric_enabled';

  /// Salt kaydet.
  Future<void> saveSalt(List<int> salt) async {
    await _storage.write(key: _saltKey, value: base64Encode(salt));
  }

  /// Salt oku.
  Future<List<int>?> readSalt() async {
    final value = await _storage.read(key: _saltKey);
    if (value == null) return null;
    return base64Decode(value);
  }

  /// Master password hash'i kaydet (doğrulama için).
  Future<void> saveMasterHash(String hash) async {
    await _storage.write(key: _hashKey, value: hash);
  }

  /// Master password hash'i oku.
  Future<String?> readMasterHash() async {
    return await _storage.read(key: _hashKey);
  }

  /// Biyometrik tercih kaydet.
  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricKey, value: enabled.toString());
  }

  /// Biyometrik tercih oku.
  Future<bool> isBiometricEnabled() async {
    final value = await _storage.read(key: _biometricKey);
    return value == 'true';
  }

  static const _masterKeyBytesKey = 'master_key_bytes';

  /// Biyometrik için master key byte'larını kaydet.
  Future<void> saveMasterKey(List<int> bytes) async {
    await _storage.write(key: _masterKeyBytesKey, value: base64Encode(bytes));
  }

  /// Biyometrik ile açılışta master key byte'larını oku.
  Future<List<int>?> readMasterKey() async {
    final value = await _storage.read(key: _masterKeyBytesKey);
    if (value == null) return null;
    return base64Decode(value);
  }

  /// Biyometrik kapatıldığında master key byte'larını sil.
  Future<void> deleteMasterKey() async {
    await _storage.delete(key: _masterKeyBytesKey);
  }

  /// Master password var mı?
  Future<bool> hasMasterPassword() async {
    final hash = await readMasterHash();
    return hash != null && hash.isNotEmpty;
  }

  /// Tüm verileri temizle.
  Future<void> deleteAll() async {
    await _storage.deleteAll();
  }
}
