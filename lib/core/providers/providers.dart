import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sifre_yoneticisi/features/auth/data/biometric_auth_service.dart';
import 'package:sifre_yoneticisi/features/auth/data/secure_storage_service.dart';
import 'package:sifre_yoneticisi/features/auth/domain/entities/auth_state.dart';
import 'package:sifre_yoneticisi/features/crypto/data/aes_gcm_cipher.dart';
import 'package:sifre_yoneticisi/features/crypto/data/argon2_kdf.dart';
import 'package:sifre_yoneticisi/features/crypto/services/master_key_manager.dart';
import 'package:sifre_yoneticisi/features/crypto/domain/entities/derived_key.dart';
import 'package:sifre_yoneticisi/features/vault/data/vault_repository_impl.dart';
import 'package:sifre_yoneticisi/features/vault/domain/entities/vault_entry.dart';

// ── Servis Sağlayıcıları ────────────────────────────────
final argon2KdfProvider = Provider((_) => Argon2Kdf());
final aesGcmCipherProvider = Provider((_) => AesGcmCipher());
final masterKeyManagerProvider = Provider((_) => MasterKeyManager());
final secureStorageProvider = Provider((_) => SecureStorageService());
final biometricAuthProvider = Provider((_) => BiometricAuthService());

final vaultRepositoryProvider = Provider((ref) {
  return VaultRepositoryImpl(
    cipher: ref.read(aesGcmCipherProvider),
    keyManager: ref.read(masterKeyManagerProvider),
  );
});

// ── Auth State ──────────────────────────────────────────
final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    kdf: ref.read(argon2KdfProvider),
    keyManager: ref.read(masterKeyManagerProvider),
    storage: ref.read(secureStorageProvider),
    biometric: ref.read(biometricAuthProvider),
    vaultRepo: ref.read(vaultRepositoryProvider),
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final Argon2Kdf _kdf;
  final MasterKeyManager _keyManager;
  final SecureStorageService _storage;
  final BiometricAuthService _biometric;
  final VaultRepositoryImpl _vaultRepo;

  AuthNotifier({
    required Argon2Kdf kdf,
    required MasterKeyManager keyManager,
    required SecureStorageService storage,
    required BiometricAuthService biometric,
    required VaultRepositoryImpl vaultRepo,
  })  : _kdf = kdf,
        _keyManager = keyManager,
        _storage = storage,
        _biometric = biometric,
        _vaultRepo = vaultRepo,
        super(const AuthState());

  /// Uygulama başlangıcında durumu kontrol et.
  Future<void> initialize() async {
    final hasMaster = await _storage.hasMasterPassword();
    final biometricAvailable = await _biometric.isAvailable();
    final biometricEnabled = await _storage.isBiometricEnabled();

    // Auto-lock ayarlarını oku
    final prefs = await SharedPreferences.getInstance();
    final autoLockMinutes = prefs.getInt('auto_lock_minutes') ?? 5;
    final bgLockSeconds = prefs.getInt('bg_lock_seconds') ?? 30;

    state = state.copyWith(
      status: hasMaster ? AuthStatus.locked : AuthStatus.initial,
      biometricAvailable: biometricAvailable,
      biometricEnabled: biometricEnabled && biometricAvailable,
      autoLockMinutes: autoLockMinutes,
      backgroundLockSeconds: bgLockSeconds,
    );
  }

  /// Master password belirle (ilk kurulum).
  Future<bool> setupMasterPassword(String password) async {
    try {
      state = state.copyWith(error: null);
      final salt = _kdf.generateSalt();
      final derivedKey = await _kdf.deriveKey(password: password, salt: salt);

      final hash = sha256.convert(derivedKey.bytes).toString();
      await _storage.saveSalt(salt);
      await _storage.saveMasterHash(hash);

      _keyManager.setKey(derivedKey, salt);
      await _vaultRepo.init();

      state = state.copyWith(status: AuthStatus.unlocked);
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Kurulum başarısız: $e');
      return false;
    }
  }

  /// Master password ile kilit aç.
  Future<bool> unlock(String password) async {
    try {
      state = state.copyWith(error: null);
      final saltBytes = await _storage.readSalt();
      if (saltBytes == null) return false;

      final salt = Uint8List.fromList(saltBytes);
      final derivedKey = await _kdf.deriveKey(password: password, salt: salt);

      final hash = sha256.convert(derivedKey.bytes).toString();
      final storedHash = await _storage.readMasterHash();

      if (hash != storedHash) {
        derivedKey.wipe();
        state = state.copyWith(error: 'Yanlış master password');
        return false;
      }

      _keyManager.setKey(derivedKey, salt);
      await _vaultRepo.init();

      state = state.copyWith(status: AuthStatus.unlocked, error: null);
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Kilit açma başarısız');
      return false;
    }
  }

  /// Biyometrik ile kilit aç.
  Future<bool> unlockWithBiometric() async {
    if (!state.biometricEnabled) return false;
    
    final success = await _biometric.authenticate();
    if (!success) return false;

    try {
      final keyBytes = await _storage.readMasterKey();
      final saltBytes = await _storage.readSalt();
      
      if (keyBytes == null || saltBytes == null) {
        state = state.copyWith(error: 'Biyometrik kilit verisi bozuk');
        return false;
      }

      final salt = Uint8List.fromList(saltBytes);
      final derivedKey = DerivedKey(Uint8List.fromList(keyBytes));

      _keyManager.setKey(derivedKey, salt);
      await _vaultRepo.init();

      state = state.copyWith(status: AuthStatus.unlocked, error: null);
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Biyometrik kilit açma başarısız');
      return false;
    }
  }

  /// Biyometrik ayarını değiştir.
  Future<void> toggleBiometric(bool enabled) async {
    if (enabled && _keyManager.hasKey) {
      // Biyometrik açılırken key'i secure storage'a kaydet
      await _storage.saveMasterKey(_keyManager.currentKey!.bytes);
    } else if (!enabled) {
      // Kapatılırken storage'dan sil
      await _storage.deleteMasterKey();
    }
    await _storage.setBiometricEnabled(enabled);
    state = state.copyWith(biometricEnabled: enabled);
  }

  /// Auto-lock süresini değiştir (dakika).
  Future<void> setAutoLockMinutes(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('auto_lock_minutes', minutes);
    state = state.copyWith(autoLockMinutes: minutes);
  }

  /// Arka plan kilit süresini değiştir (saniye).
  Future<void> setBackgroundLockSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('bg_lock_seconds', seconds);
    state = state.copyWith(backgroundLockSeconds: seconds);
  }

  /// Kasayı kilitle.
  void lock() {
    _keyManager.wipeKey();
    state = state.copyWith(status: AuthStatus.locked, error: null);
  }

  /// Kasayı dışa aktar — şifreli string döndürür.
  Future<String> exportVault() async {
    return await _vaultRepo.exportVault();
  }

  /// Kasayı içe aktar.
  Future<void> importVault(String data) async {
    await _vaultRepo.importVault(data);
  }
}

// ── Vault Entries ───────────────────────────────────────
final vaultEntriesProvider = StateNotifierProvider<VaultNotifier, List<VaultEntry>>((ref) {
  return VaultNotifier(ref.read(vaultRepositoryProvider));
});

class VaultNotifier extends StateNotifier<List<VaultEntry>> {
  final VaultRepositoryImpl _repo;

  VaultNotifier(this._repo) : super([]);

  Future<void> loadEntries() async {
    state = await _repo.getAllEntries();
  }

  Future<void> addEntry(VaultEntry entry) async {
    await _repo.addEntry(entry);
    await loadEntries();
  }

  Future<void> updateEntry(VaultEntry entry) async {
    await _repo.updateEntry(entry);
    await loadEntries();
  }

  Future<void> deleteEntry(String id) async {
    await _repo.deleteEntry(id);
    await loadEntries();
  }

  Future<void> toggleFavorite(String id) async {
    final entry = state.firstWhere((e) => e.id == id);
    await updateEntry(entry.copyWith(
      isFavorite: !entry.isFavorite,
      updatedAt: DateTime.now(),
    ));
  }
}

// ── Search & Filter ─────────────────────────────────────
final searchQueryProvider = StateProvider<String>((_) => '');
final selectedCategoryProvider = StateProvider<EntryType?>((_) => null);

final filteredEntriesProvider = Provider<List<VaultEntry>>((ref) {
  final entries = ref.watch(vaultEntriesProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  final category = ref.watch(selectedCategoryProvider);

  var filtered = entries;

  if (category != null) {
    filtered = filtered.where((e) => e.type == category).toList();
  }

  if (query.isNotEmpty) {
    filtered = filtered.where((e) {
      return e.title.toLowerCase().contains(query) ||
          (e.username?.toLowerCase().contains(query) ?? false) ||
          (e.url?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  return filtered;
});

// ── Bottom Nav ──────────────────────────────────────────
final bottomNavIndexProvider = StateProvider<int>((_) => 0);
