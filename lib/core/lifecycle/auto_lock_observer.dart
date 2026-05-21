import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sifre_yoneticisi/core/providers/providers.dart';

/// Uygulama lifecycle'ını izleyerek otomatik kilitleme sağlar.
class AutoLockObserver extends WidgetsBindingObserver {
  final WidgetRef _ref;
  Timer? _backgroundTimer;
  Timer? _inactivityTimer;

  AutoLockObserver(this._ref);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _startBackgroundTimer();
        break;
      case AppLifecycleState.resumed:
        _cancelBackgroundTimer();
        _resetInactivityTimer();
        break;
      default:
        break;
    }
  }

  void _startBackgroundTimer() {
    _backgroundTimer?.cancel();
    final authState = _ref.read(authStateProvider);
    _backgroundTimer = Timer(
      Duration(seconds: authState.backgroundLockSeconds),
      _lockApp,
    );
  }

  void _cancelBackgroundTimer() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    final authState = _ref.read(authStateProvider);
    _inactivityTimer = Timer(
      Duration(minutes: authState.autoLockMinutes),
      _lockApp,
    );
  }

  void _lockApp() {
    _ref.read(authStateProvider.notifier).lock();
  }

  /// Kullanıcı etkileşimlerinde çağrılmalı.
  void onUserActivity() {
    _resetInactivityTimer();
  }

  void dispose() {
    _backgroundTimer?.cancel();
    _inactivityTimer?.cancel();
  }
}
