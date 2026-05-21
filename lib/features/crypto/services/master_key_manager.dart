import 'dart:async';
import 'dart:typed_data';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/derived_key.dart';

/// Master key'i RAM'de yönetir — TTL sonrası otomatik silme.
class MasterKeyManager {
  DerivedKey? _currentKey;
  Uint8List? _salt;
  Timer? _ttlTimer;
  
  static const _ttlDuration = Duration(minutes: 5);

  /// Anahtarı ayarla ve TTL zamanlayıcısını başlat.
  void setKey(DerivedKey key, Uint8List salt) {
    _currentKey?.wipe();
    _currentKey = key;
    _salt = salt;
    _resetTtl();
  }

  /// Geçerli anahtarı al.
  DerivedKey? get currentKey => _currentKey;
  
  /// Geçerli salt'ı al.
  Uint8List? get salt => _salt;

  /// Anahtar mevcut mu?
  bool get hasKey => _currentKey != null;

  /// TTL zamanlayıcısını sıfırla.
  void _resetTtl() {
    _ttlTimer?.cancel();
    _ttlTimer = Timer(_ttlDuration, wipeKey);
  }

  /// Erişimde TTL'i uzat.
  void touch() {
    if (_currentKey != null) {
      _resetTtl();
    }
  }

  /// Anahtarı güvenli şekilde sil.
  void wipeKey() {
    _ttlTimer?.cancel();
    _ttlTimer = null;
    _currentKey?.wipe();
    _currentKey = null;
    _salt = null;
  }

  void dispose() {
    wipeKey();
  }
}
