import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/password_generator.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/entropy_calculator.dart';

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key});
  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  String _password = '';
  double _length = 20;
  bool _uppercase = true, _lowercase = true, _digits = true, _symbols = true, _avoidAmbiguous = true;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  void _generate() {
    setState(() {
      _password = PasswordGenerator.generate(
        length: _length.round(),
        uppercase: _uppercase,
        lowercase: _lowercase,
        digits: _digits,
        symbols: _symbols,
        avoidAmbiguous: _avoidAmbiguous,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final entropy = EntropyCalculator.calculateEntropy(_password);
    final level = EntropyCalculator.getStrengthLevel(entropy);
    final crackTime = EntropyCalculator.formatCrackTime(EntropyCalculator.estimateCrackTime(entropy));
    final colors = [
      AppTheme.errorColor,
      const Color(0xFFEA580C),
      AppTheme.warningColor,
      AppTheme.successColor,
      const Color(0xFF0D9488),
    ];
    final color = colors[level];

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text('Şifre Üreteci', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 4),
              Text('Kriptografik güvenli rastgele şifre', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 28),

              // Password display
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  children: [
                    SelectableText(
                      _password,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontFamily: 'monospace',
                        letterSpacing: 1.2,
                        fontSize: 16,
                        height: 1.6,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _actionButton(
                          theme, isDark,
                          icon: Icons.copy_rounded,
                          label: 'Kopyala',
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: _password));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Kopyalandı'),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            );
                            Future.delayed(const Duration(seconds: 30), () => Clipboard.setData(const ClipboardData(text: '')));
                          },
                        ),
                        const SizedBox(width: 10),
                        _actionButton(
                          theme, isDark,
                          icon: Icons.refresh_rounded,
                          label: 'Yenile',
                          onTap: _generate,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Security info
              Container(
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Güvenlik', style: theme.textTheme.titleMedium),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: color.withValues(alpha: 0.1),
                          ),
                          child: Text(
                            EntropyCalculator.getStrengthLabel(entropy),
                            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Progress bar
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: (entropy / 128).clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: color,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _infoChip(theme, isDark, '${entropy.toStringAsFixed(0)} bit'),
                        const SizedBox(width: 8),
                        _infoChip(theme, isDark, crackTime),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Length slider
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Uzunluk', style: theme.textTheme.titleMedium),
                  Text('${_length.round()}', style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  )),
                ],
              ),
              const SizedBox(height: 4),
              Slider(
                min: 8,
                max: 64,
                divisions: 56,
                value: _length,
                onChanged: (v) {
                  setState(() => _length = v);
                  _generate();
                },
              ),
              const SizedBox(height: 20),

              // Character sets
              Text('Karakter Setleri', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _toggleRow(theme, 'Büyük harf (A-Z)', _uppercase, (v) { setState(() => _uppercase = v); _generate(); }),
              _toggleRow(theme, 'Küçük harf (a-z)', _lowercase, (v) { setState(() => _lowercase = v); _generate(); }),
              _toggleRow(theme, 'Rakam (0-9)', _digits, (v) { setState(() => _digits = v); _generate(); }),
              _toggleRow(theme, 'Sembol (!@#\$)', _symbols, (v) { setState(() => _symbols = v); _generate(); }),
              _toggleRow(theme, 'Belirsiz karakterlerden kaçın', _avoidAmbiguous, (v) { setState(() => _avoidAmbiguous = v); _generate(); }),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton(ThemeData theme, bool isDark, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isDark ? Colors.white.withValues(alpha: 0.7) : Colors.black.withValues(alpha: 0.6)),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500,
              color: isDark ? Colors.white.withValues(alpha: 0.8) : Colors.black.withValues(alpha: 0.7))),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(ThemeData theme, bool isDark, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
      ),
      child: Text(label, style: TextStyle(fontSize: 12,
        color: isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5))),
    );
  }

  Widget _toggleRow(ThemeData theme, String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyLarge?.copyWith(fontSize: 14)),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
