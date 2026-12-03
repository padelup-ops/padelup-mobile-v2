import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';

class ApiConfig {
  // Change this to your backend URL
  // For local development with emulator/simulator:
  // - Android Emulator: use 10.0.2.2
  // - iOS Simulator: use localhost or 127.0.0.1
  // - Physical device: use your computer's IP address
  //
  // Serveur : la production par défaut. L'app de test (« PadelUp Test ») passe une autre adresse à la compilation :
  // flutter build ipa --dart-define=PADELUP_API=https://padelup-test-test.up.railway.app/api/ --dart-define=PADELUP_ENV=test
  static const String baseUrl = String.fromEnvironment('PADELUP_API', defaultValue: 'https://api.padel-up.io/api/');
  static const String environment = String.fromEnvironment('PADELUP_ENV', defaultValue: 'production');
  static bool get isTest => environment == 'test';
  // static const String baseUrl = 'http://localhost:8000/api/';
  // static const String baseUrl = 'https://web-production-14c0d.up.railway.app/api';
  // static const String baseUrl = 'https://web-production-c29e88.up.railway.app/api/';


  // API Endpoints
  static const String register = '/auth/register/';
  static const String registerVerify = '/auth/register/verify/';
  static const String registerResend = '/auth/register/resend/';
  static const String login = '/auth/login/';
  static const String googleLogin = '/auth/google/';
  static const String appleLogin = '/auth/apple/';
  static const String logout = '/auth/logout/';
  static const String profileSetup = '/auth/profile-setup/';
  static const String passwordReset = '/auth/password-reset/';
  static const String passwordResetConfirm = '/auth/password-reset/confirm/';
  static const String changePassword = '/auth/change-password/';

  static const String profile = '/profile/';
  static const String publicProfile = '/profile/'; // append user_id

  static const String clubs = '/clubs/';
  static const String courts = '/courts/';

  static const String matches = '/matches/';
  static const String matchJoin = '/join/'; // append to match detail
  static const String matchChat = '/chat/'; // append to match detail
  static const String matchFinish = '/finish/'; // append to match detail
  static const String matchInvite = '/invite/'; // append to match detail
  static const String matchComments = '/comments/'; // append to match detail
  static const String pendingRatingMatch = '/matches/pending-rating/';

  static const String bookings = '/bookings/';

  static const String playerRatings = '/ratings/players/';
  static const String courtRatings = '/ratings/courts/';

  static const String communityPosts = '/community/posts/';
  static const String postLike = '/like/'; // append to post detail
  static const String postReplies = '/replies/'; // append to post detail

  static const String friends = '/friends/';
  static const String friendSuggestions = '/friends/suggestions/';
  static const String friendRequests = '/friend-requests/';

  static const String notifications = '/notifications/';
  static const String registerDevice = '/notifications/register-device/';
  static const String leaderboard = '/leaderboard/';
  static const String stats = '/stats/';
  static const String userSearch = '/users/search/';
  static const String appVersion = '/app-version/';

  // Request timeout
  static const Duration timeout = Duration(seconds: 30);

  // Headers
  static Map<String, String> headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Sent with every request so the backend knows which app version people
  /// use (admin dashboard). Filled once at startup by [loadClientInfo].
  static final Map<String, String> clientHeaders = {};

  static Future<void> loadClientInfo() async {
    if (kIsWeb) return;
    final info = await PackageInfo.fromPlatform();
    clientHeaders['X-App-Version'] = info.version;
    clientHeaders['X-App-Platform'] = Platform.isIOS ? 'ios' : 'android';
  }

  static Map<String, String> authHeaders(String? token) {
    return {
      ...headers,
      ...clientHeaders,
      if (token != null) 'Authorization': 'Token $token',
    };
  }
}
