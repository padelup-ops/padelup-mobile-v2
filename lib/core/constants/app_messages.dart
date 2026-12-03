import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Shared user-facing messages. The app speaks French and addresses the user
/// with "vous".
///
/// Never show raw exceptions (`'Erreur: $e'`) to users: log them and show a
/// message from here, or a specific one for the action that failed.
class AppMessages {
  AppMessages._();

  static const String genericError =
      'Une erreur est survenue. Veuillez réessayer.';
  static const String noInternet =
      'Pas de connexion internet. Vérifiez votre réseau et réessayez.';
  static const String timeout =
      'Le serveur met trop de temps à répondre. Réessayez dans un instant.';
  static const String sessionExpired =
      'Votre session a expiré. Veuillez vous reconnecter.';
  static const String loginRequired =
      'Veuillez vous connecter pour continuer.';
  static const String invalidServerResponse =
      'Nous n\'avons pas pu lire la réponse du serveur. Veuillez réessayer.';
  /// Returned when the user closes the Google/Apple sign-in sheet. Screens
  /// compare against it to stay silent, so always use this constant.
  static const String signInCancelled = 'Connexion annulée.';
  static const String serverUnavailable =
      'Le service est momentanément indisponible. Veuillez réessayer dans quelques instants.';

  /// Logs [error] for debugging and returns a message safe to show the user.
  /// Network problems get a network message; anything else gets [fallback]
  /// (or [genericError]).
  static String fromException(Object error, [String? fallback]) {
    debugPrint('[AppMessages] $error');
    if (error is SocketException) return noInternet;
    if (error is TimeoutException) return timeout;
    return fallback ?? genericError;
  }
}
