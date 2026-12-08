import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lecture des créneaux app fermée. iPhone : iOS réveille l'app en arrière-plan, au mieux toutes les 15 minutes
/// (moins souvent si le téléphone est peu utilisé, jamais si l'app a été fermée de force en la balayant) ; côté iOS
/// dans ios/Runner/AppDelegate.swift (BGAppRefreshTask « com.padelup.autobook.refresh »). Android : WorkManager la
/// relance toutes les 15 minutes au mieux, avec du réseau ; côté Android dans
/// android/app/src/main/kotlin/com/padelup/padel_up/AutoBookBackground.kt.
class AutoBookBackground {
  static const _channel = MethodChannel('padelup/autobook');
  static bool get _supported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  /// [run] lit les créneaux des règles et répond true s'il reste des règles actives (prochain réveil programmé).
  static Future<void> init(Future<bool> Function() run) async {
    if (!_supported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'run') return null;
      try {
        // iOS laisse environ 30 secondes, Android jusqu'à 10 minutes.
        return await run().timeout(Duration(seconds: Platform.isAndroid ? 300 : 25));
      } catch (e) {
        debugPrint('Réservation auto en arrière-plan : $e');
        return true;
      }
    });
    try {
      await _channel.invokeMethod('ready');
    } catch (_) {}
  }

  /// À la mise en arrière-plan : prochain réveil dans 15 min au plus tôt (le système choisit le moment exact).
  static Future<void> schedule() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('schedule', {'minutes': 15});
    } catch (_) {}
  }

  static Future<void> cancel() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod('cancel');
    } catch (_) {}
  }
}
