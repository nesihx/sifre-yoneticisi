import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';

/// Kasa CRUD işlemleri için abstract repository.
abstract class VaultRepository {
  Future<List<VaultEntry>> getAllEntries();
  Future<VaultEntry?> getEntry(String id);
  Future<void> addEntry(VaultEntry entry);
  Future<void> updateEntry(VaultEntry entry);
  Future<void> deleteEntry(String id);
  Future<void> clearAll();
  Future<String> exportVault();
  Future<void> importVault(String encryptedData);
}
