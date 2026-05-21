import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/entropy_calculator.dart';
import 'package:sifre_yoneticisi/features/security_audit/domain/services/duplicate_detector.dart';
import 'package:sifre_yoneticisi/features/security_audit/domain/services/weak_password_detector.dart';

class SecurityScoreScreen extends ConsumerWidget {
  const SecurityScoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(vaultEntriesProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final weakList = WeakPasswordDetector.findWeakPasswords(entries);
    final dupMap = DuplicateDetector.findDuplicates(entries);
    final oldList = WeakPasswordDetector.findOldPasswords(entries);
    final total = entries.length;
    final withPw = entries.where((e) => e.password != null && e.password!.isNotEmpty).toList();

    // Score calculation
    int score = 100;
    if (total == 0) {
      score = 0;
    } else {
      final weakPenalty = (weakList.length / total * 35).round();
      final dupPenalty = (dupMap.length / total * 30).round();
      final oldPenalty = (oldList.length / total * 15).round();
      score = max(0, 100 - weakPenalty - dupPenalty - oldPenalty);
    }

    final scoreColor = score >= 80
        ? AppTheme.successColor
        : score >= 50
            ? AppTheme.warningColor
            : AppTheme.errorColor;
    final scoreLabel = score >= 80 ? 'Mükemmel' : score >= 50 ? 'Orta' : 'Tehlikede';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text('Güvenlik', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 4),
              Text('Kasanızın genel sağlığı', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 28),

              // Score card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  children: [
                    // Score circle
                    SizedBox(
                      width: 120,
                      height: 120,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 120,
                            height: 120,
                            child: CircularProgressIndicator(
                              value: score / 100,
                              strokeWidth: 8,
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.black.withValues(alpha: 0.04),
                              color: scoreColor,
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$score',
                                style: theme.textTheme.displayLarge?.copyWith(
                                  color: scoreColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                scoreLabel,
                                style: TextStyle(
                                  color: scoreColor,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Stats row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _stat(theme, '$total', 'Toplam'),
                        _stat(theme, '${withPw.length}', 'Şifreli'),
                        _stat(theme, '${weakList.length}', 'Zayıf'),
                        _stat(theme, '${dupMap.length}', 'Tekrar'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Issues
              if (weakList.isNotEmpty)
                _issueCard(theme, isDark, Icons.warning_amber_rounded, AppTheme.warningColor,
                    'Zayıf Şifreler', '${weakList.length} hesabın şifresi zayıf',
                    weakList.map((e) => e.title).toList()),

              if (dupMap.isNotEmpty)
                _issueCard(theme, isDark, Icons.copy_all_rounded, AppTheme.errorColor,
                    'Tekrar Kullanılan', '${dupMap.length} şifre birden fazla hesapta',
                    dupMap.entries.expand((e) => e.value.map((v) => v.title)).toList()),

              if (oldList.isNotEmpty)
                _issueCard(theme, isDark, Icons.schedule_rounded, AppTheme.infoColor,
                    'Eski Şifreler', '${oldList.length} hesap 90+ gündür güncellenmemiş',
                    oldList.map((e) => e.title).toList()),

              // Password details
              if (withPw.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Şifre Detayları', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                ...withPw.map((entry) {
                  final entropy = EntropyCalculator.calculateEntropy(entry.password!);
                  final level = EntropyCalculator.getStrengthLevel(entropy);
                  final colors = [
                    AppTheme.errorColor,
                    const Color(0xFFEA580C),
                    AppTheme.warningColor,
                    AppTheme.successColor,
                    const Color(0xFF0D9488),
                  ];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 32,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: colors[level],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.title, style: theme.textTheme.titleMedium?.copyWith(fontSize: 14)),
                                const SizedBox(height: 2),
                                Text(
                                  '${EntropyCalculator.getStrengthLabel(entropy)} · ${entropy.toStringAsFixed(0)} bit',
                                  style: TextStyle(fontSize: 12, color: colors[level], fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            entropy.toStringAsFixed(0),
                            style: TextStyle(
                              color: colors[level],
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],

              if (total == 0)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Column(
                      children: [
                        Icon(Icons.verified_user_outlined, size: 48,
                          color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.1)),
                        const SizedBox(height: 16),
                        Text('Henüz kayıt yok', style: theme.textTheme.titleMedium?.copyWith(
                          color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4))),
                        const SizedBox(height: 6),
                        Text(
                          'Kasanıza şifre ekledikçe güvenlik analizi burada görünür',
                          style: theme.textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(ThemeData theme, String value, String label) => Column(
    children: [
      Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      Text(label, style: theme.textTheme.bodySmall),
    ],
  );

  Widget _issueCard(ThemeData theme, bool isDark, IconData icon, Color color,
      String title, String subtitle, List<String> items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: color.withValues(alpha: 0.05),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium?.copyWith(fontSize: 14)),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: items.take(5).map((i) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                  ),
                  child: Text(i, style: const TextStyle(fontSize: 11)),
                )).toList(),
              ),
              if (items.length > 5)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '+${items.length - 5} daha',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
