class AppConstants {
  // App Info
  static const String appName = 'PadelUp';
  static const String appVersion = '1.0.0';

  // API Constants
  // static const String baseUrl = 'http://localhost:8000/api';
  static const String baseUrl = 'https://api.padel-up.io/api';
  static const int connectionTimeout = 30000;
  static const int receiveTimeout = 30000;

  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  static const String themeKey = 'theme_mode';
  static const String languageKey = 'language';
  static const String onboardingKey = 'onboarding_completed';

  // Padel Constants
  static const int maxPlayersPerMatch = 4;
  static const int minPlayersPerMatch = 2;
  static const List<int> skillLevels = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
  static const List<String> courtTypes = [
    'Indoor',
    'Outdoor',
    'Glass Court',
    'Concrete Court',
  ];

  // Booking Constants
  static const int maxAdvanceBookingDays = 30;
  static const int minAdvanceBookingHours = 2;
  static const List<String> timeSlots = [
    '08:00',
    '09:00',
    '10:00',
    '11:00',
    '12:00',
    '13:00',
    '14:00',
    '15:00',
    '16:00',
    '17:00',
    '18:00',
    '19:00',
    '20:00',
    '21:00',
    '22:00',
  ];

  // Map Constants
  static const double defaultZoom = 13.0;
  static const double maxZoom = 18.0;
  static const double minZoom = 5.0;

  // Validation Constants
  static const int minPasswordLength = 8;
  static const int maxNameLength = 50;
  static const int maxBioLength = 500;

  // Animation Constants
  static const Duration defaultAnimationDuration = Duration(milliseconds: 300);
  static const Duration fastAnimationDuration = Duration(milliseconds: 150);
  static const Duration slowAnimationDuration = Duration(milliseconds: 500);

  // Image Constants
  static const int maxImageSizeMB = 5;
  static const List<String> allowedImageFormats = ['jpg', 'jpeg', 'png'];

  // Pagination
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;
}
