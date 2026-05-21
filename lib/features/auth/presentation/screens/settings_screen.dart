import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/autofill/autofill_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isExporting = false;
  bool _isImporting = false;
  bool _autofillSupported = false;
  bool _autofillEnabled = false;

  @override
  void initState() {
    super.initState();
    _checkAutofillStatus();
  }

  Future<void> _checkAutofillStatus() async {
    final supported = await AutofillService.isSupported();
    final enabled = supported ? await AutofillService.isEnabled() : false;
    if (mounted) {
      setState(() {
        _autofillSupported = supported;
        _autofillEnabled = enabled;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text('Ayarlar', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 4),
              Text('Uygulama tercihleriniz', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 28),

              // ─── OTOMATİK DOLDURMA ─────────────────────
              _sectionTitle(theme, 'Otomatik Doldurma'),
              const SizedBox(height: 12),

              _settingTile(
                theme, isDark,
                icon: Icons.auto_awesome_outlined,
                title: 'Autofill Servisi',
                subtitle: !_autofillSupported
                    ? 'Android 8.0+ gerekli'
                    : _autofillEnabled
                        ? 'Aktif — Diğer uygulamalarda şifre doldurma açık'
                        : 'Kapalı — Etkinleştirmek için dokunun',
                trailing: _autofillSupported
                    ? Icon(
                        _autofillEnabled ? Icons.check_circle : Icons.chevron_right,
                        size: 20,
                        color: _autofillEnabled ? AppTheme.successColor : (isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                      )
                    : Icon(Icons.block, size: 20,
                        color: isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.2)),
                onTap: _autofillSupported ? () async {
                  await AutofillService.openSettings();
                  // Re-check after returning from settings
                  Future.delayed(const Duration(seconds: 1), _checkAutofillStatus);
                } : null,
              ),

              const SizedBox(height: 28),

              // ─── GÜVENLİK ───────────────────────────────
              _sectionTitle(theme, 'Güvenlik'),
              const SizedBox(height: 12),

              _settingTile(
                theme, isDark,
                icon: Icons.fingerprint,
                title: 'Biyometrik Kilit',
                subtitle: authState.biometricAvailable
                    ? (authState.biometricEnabled ? 'Aktif' : 'Kapalı')
                    : 'Cihaz desteklemiyor',
                trailing: Switch(
                  value: authState.biometricEnabled,
                  onChanged: authState.biometricAvailable
                      ? (v) => ref.read(authStateProvider.notifier).toggleBiometric(v)
                      : null,
                ),
              ),

              _settingTile(
                theme, isDark,
                icon: Icons.timer_outlined,
                title: 'Otomatik Kilit',
                subtitle: '${authState.autoLockMinutes} dakika sonra',
                trailing: Icon(Icons.chevron_right, size: 20,
                  color: isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                onTap: () => _showAutoLockPicker(context, authState.autoLockMinutes),
              ),

              _settingTile(
                theme, isDark,
                icon: Icons.phonelink_lock_outlined,
                title: 'Arka Plan Kilidi',
                subtitle: '${authState.backgroundLockSeconds} saniye sonra',
                trailing: Icon(Icons.chevron_right, size: 20,
                  color: isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                onTap: () => _showBgLockPicker(context, authState.backgroundLockSeconds),
              ),

              const SizedBox(height: 28),

              // ─── VERİ YÖNETİMİ ─────────────────────────
              _sectionTitle(theme, 'Veri Yönetimi'),
              const SizedBox(height: 12),

              _settingTile(
                theme, isDark,
                icon: Icons.upload_outlined,
                title: 'Kasayı Dışa Aktar',
                subtitle: 'Şifreli yedek dosyası oluştur',
                trailing: _isExporting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.chevron_right, size: 20,
                        color: isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                onTap: _isExporting ? null : () => _exportVault(context),
              ),

              _settingTile(
                theme, isDark,
                icon: Icons.download_outlined,
                title: 'Kasayı İçe Aktar',
                subtitle: 'Yedek dosyasından geri yükle',
                trailing: _isImporting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.chevron_right, size: 20,
                        color: isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                onTap: _isImporting ? null : () => _importVault(context),
              ),

              _settingTile(
                theme, isDark,
                icon: Icons.delete_outline_rounded,
                title: 'Tüm Veriyi Sil',
                subtitle: 'Kasadaki tüm kayıtları kalıcı sil',
                titleColor: AppTheme.errorColor,
                trailing: Icon(Icons.chevron_right, size: 20,
                  color: isDark ? Colors.white.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3)),
                onTap: () => _confirmClearAll(context),
              ),

              const SizedBox(height: 28),

              // ─── HAKKINDA ──────────────────────────────
              _sectionTitle(theme, 'Hakkında'),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Şifre Yöneticisi v1.0.0', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'AES-256-GCM · Argon2id KDF\n© 2026 Mehmet Nesih Kardaş\nBMU1422 Mobil Programlama',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Lock button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => ref.read(authStateProvider.notifier).lock(),
                  icon: const Icon(Icons.lock_outline_rounded, size: 18),
                  label: const Text('Kasayı Kilitle'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    side: BorderSide(color: AppTheme.errorColor.withValues(alpha: 0.3)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  // ─── AUTO-LOCK PICKER ─────────────────────────────────
  void _showAutoLockPicker(BuildContext context, int current) {
    final options = [1, 2, 3, 5, 10, 15, 30];
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Otomatik Kilit Süresi', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('İnaktiflik sonrası kasa kilitlenir', style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            ...options.map((min) => ListTile(
              contentPadding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              leading: Icon(
                current == min ? Icons.radio_button_checked : Icons.radio_button_off,
                color: current == min ? theme.colorScheme.primary : theme.colorScheme.outline,
                size: 20,
              ),
              title: Text('$min dakika', style: theme.textTheme.bodyLarge),
              onTap: () {
                ref.read(authStateProvider.notifier).setAutoLockMinutes(min);
                Navigator.pop(ctx);
              },
            )),
          ],
        ),
      ),
    );
  }

  // ─── BACKGROUND LOCK PICKER ───────────────────────────
  void _showBgLockPicker(BuildContext context, int current) {
    final options = [10, 15, 30, 60, 120, 300];
    final labels = ['10 saniye', '15 saniye', '30 saniye', '1 dakika', '2 dakika', '5 dakika'];
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Arka Plan Kilit Süresi', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Uygulama arka plana gidince kilit süresi', style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            ...List.generate(options.length, (i) => ListTile(
              contentPadding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              leading: Icon(
                current == options[i] ? Icons.radio_button_checked : Icons.radio_button_off,
                color: current == options[i] ? theme.colorScheme.primary : theme.colorScheme.outline,
                size: 20,
              ),
              title: Text(labels[i], style: theme.textTheme.bodyLarge),
              onTap: () {
                ref.read(authStateProvider.notifier).setBackgroundLockSeconds(options[i]);
                Navigator.pop(ctx);
              },
            )),
          ],
        ),
      ),
    );
  }

  // ─── EXPORT ───────────────────────────────────────────
  Future<void> _exportVault(BuildContext context) async {
    setState(() => _isExporting = true);
    try {
      final encryptedData = await ref.read(authStateProvider.notifier).exportVault();
      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      final file = File('${dir.path}/kasa_yedek_$timestamp.pwm');
      await file.writeAsString(encryptedData);

      if (context.mounted) {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: 'Şifre Yöneticisi — Şifreli Kasa Yedeği',
        );
        _showSnack(context, 'Kasa başarıyla dışa aktarıldı', AppTheme.successColor);
      }
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, 'Dışa aktarma başarısız: $e', AppTheme.errorColor);
      }
    }
    if (mounted) setState(() => _isExporting = false);
  }

  // ─── IMPORT ───────────────────────────────────────────
  Future<void> _importVault(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: false);
      if (result == null || result.files.isEmpty) return;

      final filePath = result.files.single.path;
      if (filePath == null) return;

      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text('İçe Aktar'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dosya: ${result.files.single.name}',
                style: const TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('Yedek dosyasındaki kayıtlar mevcut kasanıza eklenecek.'),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('İçe Aktar')),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      setState(() => _isImporting = true);

      final file = File(filePath);
      final data = await file.readAsString();
      await ref.read(authStateProvider.notifier).importVault(data);
      await ref.read(vaultEntriesProvider.notifier).loadEntries();

      if (context.mounted) {
        _showSnack(context, 'Kasa başarıyla içe aktarıldı', AppTheme.successColor);
      }
    } catch (e) {
      if (context.mounted) {
        _showSnack(context, 'İçe aktarma başarısız', AppTheme.errorColor);
      }
    }
    if (mounted) setState(() => _isImporting = false);
  }

  // ─── CLEAR ALL ────────────────────────────────────────
  Future<void> _confirmClearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Tüm Veriyi Sil'),
        content: const Text(
          'Kasadaki TÜM kayıtlar kalıcı olarak silinecek.\nBu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Tümünü Sil', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(vaultRepositoryProvider).clearAll();
      await ref.read(vaultEntriesProvider.notifier).loadEntries();
      if (context.mounted) {
        _showSnack(context, 'Tüm veriler silindi', AppTheme.warningColor);
      }
    }
  }

  // ─── WIDGETS ──────────────────────────────────────────
  Widget _sectionTitle(ThemeData theme, String title) => Text(
    title,
    style: theme.textTheme.labelSmall?.copyWith(
      letterSpacing: 1,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.primary,
    ),
  );

  Widget _settingTile(
    ThemeData theme, bool isDark, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    Color? titleColor,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, size: 20,
                color: titleColor ?? (isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium?.copyWith(
                      color: titleColor,
                    )),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(BuildContext context, String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
