import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';
import 'package:sifre_yoneticisi/core/theme/app_theme.dart';
import 'package:sifre_yoneticisi/features/auth/domain/entities/auth_state.dart';
import 'package:sifre_yoneticisi/features/auth/presentation/screens/lock_screen.dart';
import 'package:sifre_yoneticisi/features/auth/presentation/screens/master_setup_screen.dart';
import 'package:sifre_yoneticisi/features/vault/presentation/screens/vault_list_screen.dart';
import 'package:sifre_yoneticisi/features/generator/presentation/screens/generator_screen.dart';
import 'package:sifre_yoneticisi/features/security_audit/presentation/screens/security_score_screen.dart';
import 'package:sifre_yoneticisi/features/auth/presentation/screens/settings_screen.dart';

import 'package:sifre_yoneticisi/core/lifecycle/auto_lock_observer.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final AutoLockObserver _observer;

  @override
  void initState() {
    super.initState();
    _observer = AutoLockObserver(ref);
    WidgetsBinding.instance.addObserver(_observer);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_observer);
    _observer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _observer.onUserActivity,
      onPanDown: (_) => _observer.onUserActivity,
      behavior: HitTestBehavior.translucent,
      child: MaterialApp(
        title: 'Şifre Yöneticisi',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        home: _buildHome(ref),
      ),
    );
  }

  Widget _buildHome(WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    switch (authState.status) {
      case AuthStatus.initial:
        return const MasterSetupScreen();
      case AuthStatus.locked:
        return const LockScreen();
      case AuthStatus.unlocked:
        return const MainShell();
    }
  }
}

/// Ana ekran kabuğu — bottom nav ile vault, generator, security, settings.
class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(bottomNavIndexProvider);
    final theme = Theme.of(context);

    final screens = const [
      VaultListScreen(),
      GeneratorScreen(),
      SecurityScoreScreen(),
      SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: theme.colorScheme.outline, width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: index,
          onTap: (i) => ref.read(bottomNavIndexProvider.notifier).state = i,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.shield_outlined), activeIcon: Icon(Icons.shield_rounded), label: 'Kasa'),
            BottomNavigationBarItem(icon: Icon(Icons.auto_fix_high_outlined), activeIcon: Icon(Icons.auto_fix_high_rounded), label: 'Üretici'),
            BottomNavigationBarItem(icon: Icon(Icons.security_outlined), activeIcon: Icon(Icons.security_rounded), label: 'Güvenlik'),
            BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), activeIcon: Icon(Icons.settings_rounded), label: 'Ayarlar'),
          ],
        ),
      ),
    );
  }
}
