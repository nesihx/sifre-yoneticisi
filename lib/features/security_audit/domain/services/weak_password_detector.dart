import 'package:sifre_yoneticisi/features/generator/domain/services/entropy_calculator.dart';
import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';

/// Zayıf şifre tespit servisi.
class WeakPasswordDetector {
  /// Zayıf şifrelere sahip girişleri döndürür.
  static List<VaultEntry> findWeakPasswords(List<VaultEntry> entries) {
    return entries.where((entry) {
      if (entry.password == null || entry.password!.isEmpty) return false;
      final entropy = EntropyCalculator.calculateEntropy(entry.password!);
      return EntropyCalculator.getStrengthLevel(entropy) < 2; // Orta'nın altı
    }).toList();
  }

  /// Eski şifreleri bul (90 günden eski).
  static List<VaultEntry> findOldPasswords(List<VaultEntry> entries) {
    final threshold = DateTime.now().subtract(const Duration(days: 90));
    return entries.where((e) => e.updatedAt.isBefore(threshold)).toList();
  }
}
