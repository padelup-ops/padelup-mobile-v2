import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock,
    ),
  );
  static SharedPreferences? _prefs;

  // Keys
  static const String _tokenKey = 'auth_token';
  static const String _userIdKey = 'user_id';
  static const String _usernameKey = 'username';
  static const String _emailKey = 'email';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _onboardingCompleteKey = 'onboarding_complete';

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Token management (secure storage)
  static Future<void> saveToken(String token) async {
    try {
      await _secureStorage.write(key: _tokenKey, value: token);
    } catch (e) {
      debugPrint('StorageService.saveToken error: $e');
      await _handleCorruptedStorage();
      try {
        await _secureStorage.write(key: _tokenKey, value: token);
      } catch (e2) {
        debugPrint('StorageService.saveToken retry failed: $e2');
      }
    }
  }

  static Future<String?> getToken() async {
    try {
      return await _secureStorage.read(key: _tokenKey);
    } catch (e) {
      debugPrint('StorageService.getToken error (recovering): $e');
      await _handleCorruptedStorage();
      return null;
    }
  }

  static Future<void> deleteToken() async {
    try {
      await _secureStorage.delete(key: _tokenKey);
    } catch (e) {
      debugPrint('StorageService.deleteToken error: $e');
      await _handleCorruptedStorage();
    }
  }

  static Future<void> _handleCorruptedStorage() async {
    try {
      await _secureStorage.deleteAll();
    } catch (e) {
      debugPrint('StorageService._handleCorruptedStorage failed: $e');
    }
  }

  // User data management
  static Future<void> saveUserData({
    required int userId,
    required String username,
    required String email,
  }) async {
    await _prefs?.setInt(_userIdKey, userId);
    await _prefs?.setString(_usernameKey, username);
    await _prefs?.setString(_emailKey, email);
    await _prefs?.setBool(_isLoggedInKey, true);
  }

  static int? getUserId() {
    return _prefs?.getInt(_userIdKey);
  }

  static String? getUsername() {
    return _prefs?.getString(_usernameKey);
  }

  static String? getEmail() {
    return _prefs?.getString(_emailKey);
  }

  static bool isLoggedIn() {
    return _prefs?.getBool(_isLoggedInKey) ?? false;
  }

  static Future<void> setOnboardingComplete(bool complete) async {
    await _prefs?.setBool(_onboardingCompleteKey, complete);
  }

  static bool isOnboardingComplete() {
    return _prefs?.getBool(_onboardingCompleteKey) ?? false;
  }

  // Solo matches whose "victory by default" modal was already shown, so the
  // dashboard's pending-match check doesn't show it again on every launch.
  static const String _soloVictorySeenKey = 'solo_victory_seen_match_ids';

  static bool hasSeenSoloVictory(String matchId) {
    return _prefs?.getStringList(_soloVictorySeenKey)?.contains(matchId) ?? false;
  }

  static Future<void> markSoloVictorySeen(String matchId) async {
    final seen = _prefs?.getStringList(_soloVictorySeenKey) ?? <String>[];
    if (seen.contains(matchId)) return;
    seen.add(matchId);
    // Only recent matches matter (the check covers 48 h); keep the list short.
    final trimmed = seen.length > 50 ? seen.sublist(seen.length - 50) : seen;
    await _prefs?.setStringList(_soloVictorySeenKey, trimmed);
  }

  // Clear all user data (logout)
  static Future<void> clearUserData() async {
    await deleteToken();
    await _prefs?.remove(_userIdKey);
    await _prefs?.remove(_usernameKey);
    await _prefs?.remove(_emailKey);
    await _prefs?.setBool(_isLoggedInKey, false);
  }

  // Clear all data
  static Future<void> clearAll() async {
    await _handleCorruptedStorage();
    await _prefs?.clear();
  }

  // Password reset attempt tracking (max 3 per 24 hours)
  static const String _pwdResetAttemptsPrefix = 'pwd_reset_attempts_';
  static const int maxPasswordResetAttempts = 3;

  static Future<int> getPasswordResetAttempts(String email) async {
    final key = '$_pwdResetAttemptsPrefix${email.toLowerCase().trim()}';
    final raw = _prefs?.getStringList(key) ?? [];
    final now = DateTime.now();
    final recent = raw.where((ts) {
      final dt = DateTime.tryParse(ts);
      if (dt == null) return false;
      return now.difference(dt).inHours < 24;
    }).toList();
    if (recent.length != raw.length) {
      await _prefs?.setStringList(key, recent);
    }
    return recent.length;
  }

  static Future<void> recordPasswordResetAttempt(String email) async {
    final key = '$_pwdResetAttemptsPrefix${email.toLowerCase().trim()}';
    final raw = _prefs?.getStringList(key) ?? [];
    final now = DateTime.now();
    final recent = raw.where((ts) {
      final dt = DateTime.tryParse(ts);
      if (dt == null) return false;
      return now.difference(dt).inHours < 24;
    }).toList();
    recent.add(now.toIso8601String());
    await _prefs?.setStringList(key, recent);
  }

  static Future<void> markPasswordResetExceeded(String email) async {
    final key = '$_pwdResetAttemptsPrefix${email.toLowerCase().trim()}';
    final now = DateTime.now();
    final list = [
      now.toIso8601String(),
      now.toIso8601String(),
      now.toIso8601String(),
    ];
    await _prefs?.setStringList(key, list);
  }
}