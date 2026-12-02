class ApiConfig {
  // Change this to your backend URL
  // For local development with emulator/simulator:
  // - Android Emulator: use 10.0.2.2
  // - iOS Simulator: use localhost or 127.0.0.1
  // - Physical device: use your computer's IP address
  //
  // Serveur : la production par défaut. La version de test (app « PadelUp Test ») passe une autre adresse à la
  // compilation : flutter build ipa --dart-define=PADELUP_API=https://padelup-test-test.up.railway.app/api/
  static const String baseUrl = String.fromEnvironment('PADELUP_API', defaultValue: 'https://api.padel-up.io/');
  static const String environment = String.fromEnvironment('PADELUP_ENV', defaultValue: 'production');
  static bool get isTest => environment == 'test';

  /// Adresse complète d'un appel, sans double « / » entre le serveur et le chemin (« …io/ » + « /auth/login/ »).
  static Uri url(String endpoint) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final path = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$base$path');
  }

  // API Endpoints
  static const String register = '/auth/register/';
  static const String login = '/auth/login/';
  static const String logout = '/auth/logout/';
  static const String profileSetup = '/auth/profile-setup/';

  static const String profile = '/profile/';
  static const String publicProfile = '/profile/'; // append user_id

  static const String clubs = '/clubs/';
  static const String courts = '/courts/';

  static const String matches = '/matches/';
  static const String matchJoin = '/join/'; // append to match detail
  static const String matchChat = '/chat/'; // append to match detail
  static const String matchFinish = '/finish/'; // append to match detail
  static const String matchInvite = '/invite/'; // append to match detail

  static const String bookings = '/bookings/';

  static const String playerRatings = '/ratings/players/';
  static const String courtRatings = '/ratings/courts/';

  static const String communityPosts = '/community/posts/';
  static const String postLike = '/like/'; // append to post detail
  static const String postReplies = '/replies/'; // append to post detail

  static const String friends = '/friends/';
  static const String friendRequests = '/friend-requests/';

  static const String notifications = '/notifications/';
  static const String leaderboard = '/leaderboard/';
  static const String stats = '/stats/';
  static const String userSearch = '/users/search/';


  // Matchmaking
  static const String radar = 'radar/';
  static const String availabilities = 'availabilities/';
  static const String proposals = 'proposals/';
  static const String fcmToken = 'fcm-token/';
  // Request timeout
  static const Duration timeout = Duration(seconds: 30);

  // Headers
  static Map<String, String> headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static Map<String, String> authHeaders(String? token) {
    return {...headers, if (token != null) 'Authorization': 'Token $token'};
  }
}
