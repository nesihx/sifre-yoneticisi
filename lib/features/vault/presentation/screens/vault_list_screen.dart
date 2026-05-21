import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';
import 'package:sifre_yoneticisi/features/vault/presentation/screens/entry_form_screen.dart';

class VaultListScreen extends ConsumerStatefulWidget {
  const VaultListScreen({super.key});
  @override
  ConsumerState<VaultListScreen> createState() => _VaultListScreenState();
}

class _VaultListScreenState extends ConsumerState<VaultListScreen> {
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(filteredEntriesProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(theme, isDark),
            if (_showSearch) _buildSearchBar(theme, isDark),
            const SizedBox(height: 12),
            Expanded(
              child: entries.isEmpty ? _buildEmpty(theme, isDark) : _buildList(entries, theme, isDark),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EntryFormScreen())),
        child: const Icon(Icons.add_rounded, size: 24),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Şifrelerim', style: theme.textTheme.headlineLarge),
                const SizedBox(height: 2),
                Text(
                  '${ref.watch(vaultEntriesProvider).length} hesap',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          _buildIconButton(
            Icons.search_rounded,
            isDark,
            theme,
            () => setState(() {
              _showSearch = !_showSearch;
              if (!_showSearch) {
                _searchCtrl.clear();
                ref.read(searchQueryProvider.notifier).state = '';
              }
            }),
          ),
          const SizedBox(width: 8),
          _buildIconButton(
            Icons.lock_outline_rounded,
            isDark,
            theme,
            () => ref.read(authStateProvider.notifier).lock(),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, bool isDark, ThemeData theme, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Icon(icon, size: 18, color: isDark ? Colors.white.withValues(alpha: 0.7) : Colors.black.withValues(alpha: 0.6)),
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: TextField(
        controller: _searchCtrl,
        autofocus: true,
        onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
        decoration: const InputDecoration(
          hintText: 'Hesap ara...',
          prefixIcon: Icon(Icons.search_rounded, size: 20),
        ),
      ),
    );
  }

  Widget _buildList(List<VaultEntry> entries, ThemeData theme, bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: entries.length,
      itemBuilder: (context, index) => _buildCard(entries[index], theme, isDark),
    );
  }

  Widget _buildCard(VaultEntry entry, ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: Key(entry.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppTheme.errorColor.withValues(alpha: 0.1),
          ),
          child: Icon(Icons.delete_outline_rounded, color: AppTheme.errorColor),
        ),
        confirmDismiss: (_) => showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Text('Silmek istediğinize emin misiniz?'),
            content: Text('"${entry.title}" kalıcı olarak silinecek.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('İptal')),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text('Sil', style: TextStyle(color: AppTheme.errorColor)),
              ),
            ],
          ),
        ),
        onDismissed: (_) => ref.read(vaultEntriesProvider.notifier).deleteEntry(entry.id),
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EntryFormScreen(entry: entry))),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: isDark ? theme.cardColor : theme.colorScheme.surface,
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Row(
              children: [
                // Favicon from URL
                _buildFavicon(entry, theme, isDark),
                const SizedBox(width: 12),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.username ?? '',
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Copy password
                if (entry.password != null)
                  IconButton(
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.3),
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: entry.password!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Şifre kopyalandı · 30sn sonra temizlenecek'),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      );
                      Future.delayed(const Duration(seconds: 30), () => Clipboard.setData(const ClipboardData(text: '')));
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// URL'den favicon gösterir, yoksa ilk harfi gösterir
  Widget _buildFavicon(VaultEntry entry, ThemeData theme, bool isDark) {
    final url = entry.url;
    String? domain;
    if (url != null && url.isNotEmpty) {
      try {
        final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
        domain = uri.host;
      } catch (_) {}
    }

    if (domain != null && domain.isNotEmpty) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
          border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.network(
          'https://www.google.com/s2/favicons?domain=$domain&sz=64',
          width: 24,
          height: 24,
          errorBuilder: (_, __, ___) => _buildLetterAvatar(entry.title, theme, isDark),
        ),
      );
    }

    return _buildLetterAvatar(entry.title, theme, isDark);
  }

  Widget _buildLetterAvatar(String title, ThemeData theme, bool isDark) {
    final letter = title.isNotEmpty ? title[0].toUpperCase() : '?';
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(ThemeData theme, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.key_outlined,
            size: 48,
            color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.1),
          ),
          const SizedBox(height: 16),
          Text(
            'Henüz hesap yok',
            style: theme.textTheme.titleLarge?.copyWith(
              color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'İlk hesabınızı eklemek için + butonuna dokunun',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
