import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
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
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  static Future<String?> getToken() async {
    return await _secureStorage.read(key: _tokenKey);
  }

  static Future<void> deleteToken() async {
    await _secureStorage.delete(key: _tokenKey);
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
    await _secureStorage.deleteAll();
    await _prefs?.clear();
  }
}