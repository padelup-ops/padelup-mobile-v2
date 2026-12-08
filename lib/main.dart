import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:device_preview/device_preview.dart';
import 'package:device_preview/presets.dart';
import 'firebase_options.dart';
import 'core/config/api_config.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'core/services/storage_service.dart';
import 'services/fcm_service.dart';
import 'services/analytics_service.dart';
import 'services/deep_link_service.dart';
import 'features/splash/splash_screen.dart';
import 'features/autobook/auto_engine.dart';
import 'features/update/update_checker.dart';
import 'features/plus/padelup_plus.dart';

/// Boot straight into a foldable preview:
///   flutter run --dart-define=FOLD_PREVIEW=true
const _foldPreview = bool.fromEnvironment('FOLD_PREVIEW');

void main() async {
  // Replaces WidgetsFlutterBinding.ensureInitialized() and must run first.
  // Active in debug/profile, completely off in release builds.
  // Switch devices (incl. foldables) from the device_preview tab in DevTools.
  DevicePreview.enable();
  if (_foldPreview) {
    await DevicePreview.maybeController
        ?.applyPreset(DevicePresets.galaxyZFold8);
  }

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Pass all uncaught errors from the Flutter framework to Crashlytics
  FlutterError.onError = (errorDetails) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };

  // Pass all uncaught asynchronous errors that aren't handled by Flutter
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // App version and platform, sent with every API request
  try {
    await ApiConfig.loadClientInfo();
  } catch (e) {
    debugPrint('Could not read the app version: $e');
  }

  // Initialize storage service
  try {
    await StorageService.init();
    // Listen for match share links (before anything that might fail)
    await DeepLinkService.instance.init();
    // Initialize push notifications
    await FCMService.instance.init();
    // Associate user with Analytics if already logged in
    final userId = StorageService.getUserId();
    if (userId != null) {
      await AnalyticsService.instance.setUserId(userId.toString());
    }
  } catch (e, stack) {
    debugPrint('Error initializing services: $e');
    FirebaseCrashlytics.instance.recordError(e, stack, fatal: false);
  }


  // Initialize date formatting for French locale
  await initializeDateFormatting('fr_FR', null);

  // Réservation auto : règles, surveillance des créneaux et notifications (créneau libre, rappels de match).
  AutoBookingEngine.instance.start();
  // PadelUp+ : abonnement de la réservation auto (achats App Store, 3 réservations offertes).
  PadelUpPlus.instance.start();
  // App de test : nouveau build sur TestFlight ? (la vraie app garde son rappel, AppUpdateService)
  UpdateChecker.instance.start();

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const PadelUpApp());
}

/// Point d'entrée du moteur sans écran : iOS ou Android a lancé l'app en arrière-plan pour la réservation auto.
/// Lecture des créneaux des règles et notifications, sans interface (voir ios/Runner/AppDelegate.swift et
/// android/app/src/main/kotlin/com/padelup/padel_up/AutoBookBackground.kt).
@pragma('vm:entry-point')
Future<void> autobookBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR', null);
  await AutoBookingEngine.instance.startInBackground();
}

class PadelUpApp extends StatelessWidget {
  const PadelUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      // Réservation auto : ouvrir la réservation depuis une notification.
      navigatorKey: AutoBookingEngine.instance.navigatorKey,
      home: const SplashScreen(),
      navigatorObservers: [
        AnalyticsService.observer,
      ],
    );
  }
}

