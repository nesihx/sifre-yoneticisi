import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/password_generator.dart';
import 'package:sifre_yoneticisi/features/generator/domain/services/entropy_calculator.dart';

/// Popüler uygulama/site listesi
class PopularApp {
  final String name;
  final String domain;
  const PopularApp(this.name, this.domain);
}

const _popularApps = [
  PopularApp('Google', 'google.com'),
  PopularApp('Instagram', 'instagram.com'),
  PopularApp('Twitter / X', 'x.com'),
  PopularApp('Facebook', 'facebook.com'),
  PopularApp('YouTube', 'youtube.com'),
  PopularApp('Netflix', 'netflix.com'),
  PopularApp('Spotify', 'spotify.com'),
  PopularApp('Discord', 'discord.com'),
  PopularApp('GitHub', 'github.com'),
  PopularApp('LinkedIn', 'linkedin.com'),
  PopularApp('Amazon', 'amazon.com'),
  PopularApp('Apple', 'apple.com'),
  PopularApp('Microsoft', 'microsoft.com'),
  PopularApp('Reddit', 'reddit.com'),
  PopularApp('TikTok', 'tiktok.com'),
  PopularApp('WhatsApp', 'whatsapp.com'),
  PopularApp('Telegram', 'telegram.org'),
  PopularApp('Steam', 'steampowered.com'),
  PopularApp('Epic Games', 'epicgames.com'),
  PopularApp('Twitch', 'twitch.tv'),
  PopularApp('Pinterest', 'pinterest.com'),
  PopularApp('Snapchat', 'snapchat.com'),
  PopularApp('PayPal', 'paypal.com'),
  PopularApp('Binance', 'binance.com'),
];

class EntryFormScreen extends ConsumerStatefulWidget {
  final VaultEntry? entry;
  const EntryFormScreen({super.key, this.entry});
  @override
  ConsumerState<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends ConsumerState<EntryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _url = TextEditingController();
  bool _obscure = true;
  bool _isEditing = false;
  
  // Uygulama seçimi
  PopularApp? _selectedApp;
  bool _isCustomUrl = false;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.entry != null;
    if (_isEditing) {
      final e = widget.entry!;
      _title.text = e.title;
      _username.text = e.username ?? '';
      _password.text = e.password ?? '';
      _url.text = e.url ?? '';
      
      // Mevcut URL'yi popüler uygulamalardan bul
      if (e.url != null && e.url!.isNotEmpty) {
        final match = _popularApps.where((app) => 
          e.url!.contains(app.domain)).toList();
        if (match.isNotEmpty) {
          _selectedApp = match.first;
          _isCustomUrl = false;
        } else {
          _isCustomUrl = true;
        }
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    
    // URL'yi belirle
    String? finalUrl;
    if (_selectedApp != null && !_isCustomUrl) {
      finalUrl = _selectedApp!.domain;
    } else if (_url.text.isNotEmpty) {
      finalUrl = _url.text;
    }
    
    // Başlık boşsa seçilen uygulamadan al
    String finalTitle = _title.text;
    if (finalTitle.isEmpty && _selectedApp != null) {
      finalTitle = _selectedApp!.name;
    }
    
    final now = DateTime.now();
    final entry = VaultEntry(
      id: widget.entry?.id ?? const Uuid().v4(),
      title: finalTitle,
      type: EntryType.login,
      username: _username.text.isEmpty ? null : _username.text,
      password: _password.text.isEmpty ? null : _password.text,
      url: finalUrl,
      isFavorite: widget.entry?.isFavorite ?? false,
      createdAt: widget.entry?.createdAt ?? now,
      updatedAt: now,
    );
    if (_isEditing) {
      await ref.read(vaultEntriesProvider.notifier).updateEntry(entry);
    } else {
      await ref.read(vaultEntriesProvider.notifier).addEntry(entry);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Düzenle' : 'Yeni Hesap'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Kaydet'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Uygulama seçimi
            Text('Uygulama', style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            _buildAppSelector(theme, isDark),
            const SizedBox(height: 20),

            // Custom URL (sadece "Diğer" seçildiğinde)
            if (_isCustomUrl) ...[
              Text('Web Adresi', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              TextFormField(
                controller: _url,
                decoration: const InputDecoration(hintText: 'ör. example.com'),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),
            ],

            // Title
            Text('Hesap Adı', style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            TextFormField(
              controller: _title,
              decoration: InputDecoration(
                hintText: _selectedApp != null ? _selectedApp!.name : 'ör. Google, Twitter, Netflix',
              ),
              validator: (v) {
                if ((v == null || v.isEmpty) && _selectedApp == null) {
                  return 'Hesap adı gerekli';
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 20),

            // Username
            Text('Kullanıcı Adı / E-posta', style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            TextFormField(
              controller: _username,
              decoration: const InputDecoration(hintText: 'ör. kullanici@email.com'),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 20),

            // Password
            _buildPasswordField(theme, isDark),

            const SizedBox(height: 32),

            // URL preview (favicon)
            if (_getPreviewDomain() != null) _buildUrlPreview(theme, isDark),
          ],
        ),
      ),
    );
  }

  /// Uygulama seçici dropdown
  Widget _buildAppSelector(ThemeData theme, bool isDark) {
    return InkWell(
      onTap: () => _showAppPicker(theme, isDark),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Row(
          children: [
            if (_selectedApp != null && !_isCustomUrl) ...[
              Image.network(
                'https://www.google.com/s2/favicons?domain=${_selectedApp!.domain}&sz=64',
                width: 24,
                height: 24,
                errorBuilder: (_, __, ___) => Icon(Icons.language, size: 24,
                  color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.3)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selectedApp!.name,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            ] else if (_isCustomUrl) ...[
              Icon(Icons.edit_outlined, size: 22,
                color: isDark ? Colors.white.withValues(alpha: 0.5) : Colors.black.withValues(alpha: 0.4)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Diğer (özel URL)',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ] else ...[
              Icon(Icons.apps_rounded, size: 22,
                color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.3)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Uygulama seçin',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ],
            Icon(Icons.keyboard_arrow_down_rounded, size: 22,
              color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.3)),
          ],
        ),
      ),
    );
  }

  /// Uygulama seçim bottom sheet
  void _showAppPicker(ThemeData theme, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    'Uygulama Seçin',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: _popularApps.length + 1, // +1 for "Diğer"
                    itemBuilder: (_, index) {
                      // Son eleman: "Diğer"
                      if (index == _popularApps.length) {
                        return _buildOtherOption(theme, isDark, ctx);
                      }
                      
                      final app = _popularApps[index];
                      final isSelected = _selectedApp == app && !_isCustomUrl;
                      
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            'https://www.google.com/s2/favicons?domain=${app.domain}&sz=64',
                            width: 32,
                            height: 32,
                            errorBuilder: (_, __, ___) => Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Center(
                                child: Text(
                                  app.name[0],
                                  style: TextStyle(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        title: Text(app.name),
                        subtitle: Text(
                          app.domain,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle, color: theme.colorScheme.primary, size: 22)
                            : null,
                        onTap: () {
                          setState(() {
                            _selectedApp = app;
                            _isCustomUrl = false;
                            _url.text = app.domain;
                            // Başlık boşsa otomatik doldur
                            if (_title.text.isEmpty) {
                              _title.text = app.name;
                            }
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// "Diğer" seçeneği
  Widget _buildOtherOption(ThemeData theme, bool isDark, BuildContext ctx) {
    return Column(
      children: [
        const Divider(height: 1),
        ListTile(
          leading: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              Icons.add_rounded,
              size: 20,
              color: isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5),
            ),
          ),
          title: const Text('Diğer'),
          subtitle: Text(
            'Kendi URL adresinizi girin',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
            ),
          ),
          trailing: _isCustomUrl
              ? Icon(Icons.check_circle, color: theme.colorScheme.primary, size: 22)
              : null,
          onTap: () {
            setState(() {
              _selectedApp = null;
              _isCustomUrl = true;
            });
            Navigator.pop(ctx);
          },
        ),
      ],
    );
  }

  String? _getPreviewDomain() {
    if (_selectedApp != null && !_isCustomUrl) {
      return _selectedApp!.domain;
    }
    if (_url.text.isNotEmpty) {
      try {
        final url = _url.text;
        final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
        return uri.host.isNotEmpty ? uri.host : null;
      } catch (_) {}
    }
    return null;
  }

  Widget _buildPasswordField(ThemeData theme, bool isDark) {
    final entropy = EntropyCalculator.calculateEntropy(_password.text);
    final level = EntropyCalculator.getStrengthLevel(entropy);
    final colors = [
      AppTheme.errorColor,
      const Color(0xFFEA580C),
      AppTheme.warningColor,
      AppTheme.successColor,
      const Color(0xFF0D9488),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Şifre', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        TextFormField(
          controller: _password,
          obscureText: _obscure,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Şifre girin veya üretin',
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    size: 20,
                    color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.4),
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                IconButton(
                  icon: Icon(Icons.auto_fix_high_rounded, size: 20, color: theme.colorScheme.primary),
                  onPressed: () => setState(() => _password.text = PasswordGenerator.generate()),
                  tooltip: 'Güçlü şifre üret',
                ),
              ],
            ),
          ),
        ),
        if (_password.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            height: 3,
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
                  color: colors[level],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${EntropyCalculator.getStrengthLabel(entropy)} · ${entropy.toStringAsFixed(0)} bit',
            style: TextStyle(fontSize: 11, color: colors[level], fontWeight: FontWeight.w500),
          ),
        ],
      ],
    );
  }

  Widget _buildUrlPreview(ThemeData theme, bool isDark) {
    final domain = _getPreviewDomain();
    if (domain == null || domain.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        children: [
          Image.network(
            'https://www.google.com/s2/favicons?domain=$domain&sz=64',
            width: 24,
            height: 24,
            errorBuilder: (_, __, ___) => Icon(Icons.language, size: 24,
              color: isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(domain, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
