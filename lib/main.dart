import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'core/services/storage_service.dart';
import 'features/splash/splash_screen.dart';
import 'features/autobook/auto_engine.dart';
import 'features/update/update_checker.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize storage service
  await StorageService.init();
  await initializeDateFormatting('fr_FR', null);

  // Réservation auto : règles, surveillance des créneaux et notifications (créneau libre, rappels de match).
  AutoBookingEngine.instance.start();
  // Nouvelle version disponible ? (vérifiée au démarrage et au retour dans l'app, au plus toutes les 6 h)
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

class PadelUpApp extends StatelessWidget {
  const PadelUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: AutoBookingEngine.instance.navigatorKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const SplashScreen(),
    );
  }
}

