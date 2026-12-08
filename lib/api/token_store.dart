import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/current_user_profile_image_store.dart';
import 'package:muntum/services/analytics_service.dart';

class TokenStore {
  TokenStore._();

  static final TokenStore instance = TokenStore._();

  static const _sessionClearedKey = 'sessionCleared';

  String? _accessToken;
  static const _secureStorage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  String? get accessToken => _accessToken;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    String? userId,
    String? email,
    String? nickname,
    String? role,
    String? authProvider,
  }) async {
    // Only publish a session after its refresh token is stored successfully.
    await _secureStorage.write(key: 'refreshToken', value: refreshToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('refreshToken');
    if (prefs.getBool(_sessionClearedKey) == true &&
        !await prefs.remove(_sessionClearedKey)) {
      throw StateError('로그인 상태를 저장하지 못했어요. 다시 시도해주세요.');
    }
    _accessToken = accessToken;
    AuthState.instance.replace(
      accessToken: accessToken,
      userId: userId,
      email: email,
      nickname: nickname,
      role: role,
    );
    if (userId != null) {
      await prefs.setString('userId', userId);
    } else {
      await prefs.remove('userId');
    }
    if (email != null) {
      await prefs.setString('email', email);
    } else {
      await prefs.remove('email');
    }
    if (nickname != null && nickname.isNotEmpty) {
      await prefs.setString('nickname', nickname);
    } else {
      await prefs.remove('nickname');
    }
    if (role != null && role.isNotEmpty) {
      await prefs.setString('role', role);
    } else {
      await prefs.remove('role');
    }
    if (authProvider != null && authProvider.isNotEmpty) {
      await prefs.setString('authProvider', authProvider);
    }
    await AnalyticsService.instance.setUserId(userId);
  }

  Future<String?> readRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    // A failed Keychain deletion must not restore a cleared/deleted account.
    if (prefs.getBool(_sessionClearedKey) == true) return null;
    final stored = await _secureStorage.read(key: 'refreshToken');
    if (stored != null && stored.isNotEmpty) return stored;
    final legacy = prefs.getString('refreshToken');
    if (legacy == null || legacy.isEmpty) return null;
    // Upgrade existing installations without requiring another login.
    await _secureStorage.write(key: 'refreshToken', value: legacy);
    await prefs.remove('refreshToken');
    return legacy;
  }

  Future<String?> readEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('email');
  }

  Future<String?> readNickname() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('nickname');
  }

  Future<String?> readRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('role');
  }

  Future<String?> readAuthProvider() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('authProvider');
  }

  Future<void> saveProfile({
    String? userId,
    String? email,
    String? nickname,
    String? role,
  }) async {
    AuthState.instance.update(
      userId: userId,
      email: email,
      nickname: nickname,
      role: role,
    );
    final prefs = await SharedPreferences.getInstance();
    if (userId != null) await prefs.setString('userId', userId);
    if (email != null) await prefs.setString('email', email);
    if (nickname != null) await prefs.setString('nickname', nickname);
    if (role != null) await prefs.setString('role', role);
  }

  Future<void> clear() async {
    // Clear memory before any fallible disk operation.
    _accessToken = null;
    AuthState.instance.clear();
    CurrentUserProfileImageStore.instance.clear();

    var cleanupFailed = false;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_sessionClearedKey, true)) cleanupFailed = true;
    } catch (_) {
      cleanupFailed = true;
    }
    try {
      await _secureStorage.delete(key: 'refreshToken');
    } catch (_) {
      cleanupFailed = true;
    }
    if (prefs != null) {
      for (final key in [
        'refreshToken',
        'userId',
        'email',
        'nickname',
        'role',
        'authProvider',
      ]) {
        try {
          if (!await prefs.remove(key)) cleanupFailed = true;
        } catch (_) {
          cleanupFailed = true;
        }
      }
    }
    await AnalyticsService.instance.setUserId(null);
    if (cleanupFailed) throw const SessionCleanupException();
  }
}

class SessionCleanupException implements Exception {
  const SessionCleanupException();

  @override
  String toString() => '기기에서 로그인 정보를 완전히 삭제하지 못했어요.';
}
