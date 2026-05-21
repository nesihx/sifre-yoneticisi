import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/entropy_calculator.dart';

/// İlk kurulum — Master Password belirleme ekranı.
class MasterSetupScreen extends ConsumerStatefulWidget {
  const MasterSetupScreen({super.key});

  @override
  ConsumerState<MasterSetupScreen> createState() => _MasterSetupScreenState();
}

class _MasterSetupScreenState extends ConsumerState<MasterSetupScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  bool _agreed = false;
  double _entropy = 0;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _updateEntropy() {
    setState(() {
      _entropy = EntropyCalculator.calculateEntropy(_passwordController.text);
    });
  }

  Future<void> _setup() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (password.isEmpty) {
      _showError('Master password boş olamaz');
      return;
    }
    if (password.length < 8) {
      _showError('En az 8 karakter gerekli');
      return;
    }
    if (password != confirm) {
      _showError('Parolalar eşleşmiyor');
      return;
    }
    if (!_agreed) {
      _showError('Uyarıyı onaylamanız gerekiyor');
      return;
    }

    setState(() => _isLoading = true);
    final success = await ref.read(authStateProvider.notifier).setupMasterPassword(password);
    setState(() => _isLoading = false);

    if (!success && mounted) {
      _showError('Kurulum başarısız');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // Minimal shield icon
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary.withValues(alpha: 0.08),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.shield_outlined,
                    size: 32,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Center(
                child: Text(
                  'Kasanızı Oluşturun',
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 8),

              Center(
                child: Text(
                  'Güçlü bir master password belirleyin.\nBu parolayı unutursanız kasanız kaybolur.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 36),

              // Master Password
              Text('Master Password', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                onChanged: (_) => _updateEntropy(),
                style: theme.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'En az 8 karakter',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                      color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Entropy meter
              _buildEntropyMeter(theme, isDark),

              const SizedBox(height: 20),

              // Confirm Password
              Text('Parolayı Onayla', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              TextField(
                controller: _confirmController,
                obscureText: _obscureConfirm,
                style: theme.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Tekrar girin',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                      color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
                    ),
                    onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Warning card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warningColor.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.warningColor, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Master password unutulursa kasanızı kurtarma imkânı yoktur. Bu bir güvenlik özelliğidir.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.warningColor,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Checkbox
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: _agreed,
                      onChanged: (v) => setState(() => _agreed = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _agreed = !_agreed),
                      child: Text(
                        'Master password\'ü unutursam kasama erişemeyeceğimi anlıyorum.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // Create button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _setup,
                  child: _isLoading
                      ? SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(
                            color: isDark ? Colors.black : Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Kasayı Oluştur'),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEntropyMeter(ThemeData theme, bool isDark) {
    if (_passwordController.text.isEmpty) return const SizedBox.shrink();

    final level = EntropyCalculator.getStrengthLevel(_entropy);
    final label = EntropyCalculator.getStrengthLabel(_entropy);
    final crackTime = EntropyCalculator.formatCrackTime(
      EntropyCalculator.estimateCrackTime(_entropy),
    );

    final colors = [
      AppTheme.errorColor,
      const Color(0xFFEA580C),
      AppTheme.warningColor,
      AppTheme.successColor,
      const Color(0xFF0D9488),
    ];

    final color = colors[level];
    final progress = (_entropy / 128).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Progress bar
        Container(
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$label · ${_entropy.toStringAsFixed(0)} bit',
              style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
            ),
            Text(
              'Kırma: $crackTime',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }
}
