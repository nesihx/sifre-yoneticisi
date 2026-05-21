import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sifre_yoneticisi/core/constants/app_constants.dart';
import 'package:sifre_yoneticisi/features/crypto/data/aes_gcm_cipher.dart';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/encrypted_blob.dart';
import 'package:sifre_yoneticisi/features/crypto/services/master_key_manager.dart';
import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';
import 'package:sifre_yoneticisi/features/vault/domain/repositories/vault_repository.dart';

/// Hive tabanlı AES-GCM şifreli kasa implementasyonu.
class VaultRepositoryImpl implements VaultRepository {
  final AesGcmCipher _cipher;
  final MasterKeyManager _keyManager;
  late Box<String> _box;

  VaultRepositoryImpl({
    required AesGcmCipher cipher,
    required MasterKeyManager keyManager,
  })  : _cipher = cipher,
        _keyManager = keyManager;

  Future<void> init() async {
    _box = await Hive.openBox<String>(AppConstants.vaultBoxName);
  }

  @override
  Future<List<VaultEntry>> getAllEntries() async {
    if (!_keyManager.hasKey) return [];
    
    final entries = <VaultEntry>[];
    for (final key in _box.keys) {
      final entry = await getEntry(key as String);
      if (entry != null) entries.add(entry);
    }
    
    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return entries;
  }

  @override
  Future<VaultEntry?> getEntry(String id) async {
    final encrypted = _box.get(id);
    if (encrypted == null || !_keyManager.hasKey) return null;

    try {
      final blob = EncryptedBlob.fromBytes(base64Decode(encrypted));
      final json = await _cipher.decrypt(
        blob: blob,
        key: _keyManager.currentKey!.bytes,
      );
      _keyManager.touch();
      return VaultEntry.fromJson(jsonDecode(json));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> addEntry(VaultEntry entry) async {
    if (!_keyManager.hasKey) throw Exception('Kasa kilitli');
    
    final json = jsonEncode(entry.toJson());
    final blob = await _cipher.encrypt(
      plaintext: json,
      key: _keyManager.currentKey!.bytes,
    );
    
    await _box.put(entry.id, base64Encode(blob.toBytes()));
    _keyManager.touch();
  }

  @override
  Future<void> updateEntry(VaultEntry entry) async {
    await addEntry(entry);
  }

  @override
  Future<void> deleteEntry(String id) async {
    await _box.delete(id);
  }

  @override
  Future<void> clearAll() async {
    await _box.clear();
  }

  @override
  Future<String> exportVault() async {
    if (!_keyManager.hasKey) throw Exception('Kasa kilitli');
    
    final allEntries = await getAllEntries();
    final jsonList = allEntries.map((e) => e.toJson()).toList();
    final json = jsonEncode(jsonList);
    
    final blob = await _cipher.encrypt(
      plaintext: json,
      key: _keyManager.currentKey!.bytes,
    );
    
    return base64Encode(blob.toBytes());
  }

  @override
  Future<void> importVault(String encryptedData) async {
    if (!_keyManager.hasKey) throw Exception('Kasa kilitli');
    
    final blob = EncryptedBlob.fromBytes(base64Decode(encryptedData));
    final json = await _cipher.decrypt(
      blob: blob,
      key: _keyManager.currentKey!.bytes,
    );
    
    final list = jsonDecode(json) as List;
    for (final item in list) {
      final entry = VaultEntry.fromJson(item);
      await addEntry(entry);
    }
  }
}
