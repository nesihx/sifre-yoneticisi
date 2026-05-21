import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';

/// Kasa içinde tekrar kullanılan şifreleri tespit eder.
class DuplicateDetector {
  /// Aynı şifreyi paylaşan giriş gruplarını döndürür.
  static Map<String, List<VaultEntry>> findDuplicates(List<VaultEntry> entries) {
    final passwordMap = <String, List<VaultEntry>>{};
    
    for (final entry in entries) {
      if (entry.password != null && entry.password!.isNotEmpty) {
        passwordMap.putIfAbsent(entry.password!, () => []).add(entry);
      }
    }
    
    // Tekil şifreleri çıkar
    passwordMap.removeWhere((_, entries) => entries.length < 2);
    return passwordMap;
  }
  
  /// Tekrar kullanılan şifre sayısı.
  static int countDuplicates(List<VaultEntry> entries) {
    return findDuplicates(entries).length;
  }
}
