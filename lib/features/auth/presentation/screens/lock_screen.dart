import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';

/// Kilit ekranı — master password veya biyometrik ile açılır.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen>
    with SingleTickerProviderStateMixin {
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isLoading = false;
  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryBiometric();
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final authState = ref.read(authStateProvider);
    if (authState.biometricEnabled) {
      final success = await ref.read(authStateProvider.notifier).unlockWithBiometric();
      if (success && mounted) {
        await ref.read(vaultEntriesProvider.notifier).loadEntries();
      } else if (!success && mounted) {
        _shakeController.forward(from: 0);
        HapticFeedback.heavyImpact();
      }
    }
  }

  Future<void> _unlock() async {
    if (_passwordController.text.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await ref.read(authStateProvider.notifier).unlock(_passwordController.text);
    setState(() => _isLoading = false);

    if (success && mounted) {
      await ref.read(vaultEntriesProvider.notifier).loadEntries();
    } else if (mounted) {
      _shakeController.forward(from: 0);
      HapticFeedback.heavyImpact();
      _passwordController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Lock Icon - minimal circle
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.04),
                    border: Border.all(
                      color: theme.colorScheme.outline,
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 32,
                    color: theme.colorScheme.primary,
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  'Kasa Kilitli',
                  style: theme.textTheme.headlineMedium,
                ),

                const SizedBox(height: 8),

                Text(
                  'Devam etmek için master password girin',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                // Hata mesajı
                if (authState.error != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.errorColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: AppTheme.errorColor, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            authState.error!,
                            style: TextStyle(color: AppTheme.errorColor, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Password field
                AnimatedBuilder(
                  animation: _shakeController,
                  builder: (context, child) {
                    final offset = 12 * _shakeController.value *
                        (1 - _shakeController.value) *
                        (_shakeController.value < 0.5 ? 1 : -1);
                    return Transform.translate(
                      offset: Offset(offset * 4, 0),
                      child: child,
                    );
                  },
                  child: TextField(
                    controller: _passwordController,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _unlock(),
                    style: theme.textTheme.bodyLarge,
                    decoration: InputDecoration(
                      hintText: 'Master password',
                      prefixIcon: Icon(
                        Icons.key_rounded,
                        size: 20,
                        color: theme.colorScheme.primary.withValues(alpha: 0.7),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 20,
                          color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Unlock Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _unlock,
                    child: _isLoading
                        ? SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                              color: isDark ? Colors.black : Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Kilidi Aç'),
                  ),
                ),

                // Biometric button
                if (authState.biometricEnabled) ...[
                  const SizedBox(height: 24),
                  Divider(color: theme.colorScheme.outline),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _tryBiometric,
                    icon: Icon(Icons.fingerprint, size: 22, color: theme.colorScheme.primary),
                    label: const Text('Biyometrik ile Aç'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      side: BorderSide(color: theme.colorScheme.outline),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
