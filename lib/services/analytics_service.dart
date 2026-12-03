import 'package:flutter/foundation.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

/// Centralized service for Google Analytics (GA4 via Firebase)
class AnalyticsService {
  static AnalyticsService? _instance;
  AnalyticsService._();

  static AnalyticsService get instance => _instance ??= AnalyticsService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  /// Global navigator observer for automatic screen view tracking
  static FirebaseAnalyticsObserver get observer =>
      FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance);

  FirebaseAnalytics get analytics => _analytics;

  /// Set the authenticated user ID for user tracking across sessions
  Future<void> setUserId(String? userId) async {
    try {
      await _analytics.setUserId(id: userId);
    } catch (e) {
      debugPrint('Analytics error setUserId: $e');
    }
  }

  /// Set user role or level (e.g. 'player', 'club_manager', 'admin')
  Future<void> setUserProperty({required String name, required String value}) async {
    try {
      await _analytics.setUserProperty(name: name, value: value);
    } catch (e) {
      debugPrint('Analytics error setUserProperty: $e');
    }
  }

  /// Clear user identification on logout
  Future<void> resetUser() async {
    try {
      await _analytics.setUserId(id: null);
    } catch (e) {
      debugPrint('Analytics error resetUser: $e');
    }
  }

  /// Log custom or automatic screen view
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {
    try {
      await _analytics.logScreenView(
        screenName: screenName,
        screenClass: screenClass ?? screenName,
      );
    } catch (e) {
      debugPrint('Analytics error logScreenView: $e');
    }
  }

  /// Log login event
  Future<void> logLogin({String method = 'email'}) async {
    try {
      await _analytics.logLogin(loginMethod: method);
    } catch (e) {
      debugPrint('Analytics error logLogin: $e');
    }
  }

  /// Log sign up event
  Future<void> logSignUp({String method = 'email'}) async {
    try {
      await _analytics.logSignUp(signUpMethod: method);
    } catch (e) {
      debugPrint('Analytics error logSignUp: $e');
    }
  }

  /// Log booking creation (conversion event)
  Future<void> logBookingCreated({
    required int bookingId,
    required double price,
    String? clubName,
    String? courtName,
  }) async {
    try {
      await _analytics.logEvent(
        name: 'booking_created',
        parameters: {
          'booking_id': bookingId,
          'value': price,
          'currency': 'EUR',
          if (clubName != null) 'club_name': clubName,
          if (courtName != null) 'court_name': courtName,
        },
      );
    } catch (e) {
      debugPrint('Analytics error logBookingCreated: $e');
    }
  }

  /// Log match joined
  Future<void> logMatchJoined({
    required int matchId,
    String? title,
  }) async {
    try {
      await _analytics.logEvent(
        name: 'match_joined',
        parameters: {
          'match_id': matchId,
          if (title != null) 'match_title': title,
        },
      );
    } catch (e) {
      debugPrint('Analytics error logMatchJoined: $e');
    }
  }

  /// Log match created
  Future<void> logMatchCreated({
    required int matchId,
    String? matchType,
  }) async {
    try {
      await _analytics.logEvent(
        name: 'match_created',
        parameters: {
          'match_id': matchId,
          if (matchType != null) 'match_type': matchType,
        },
      );
    } catch (e) {
      debugPrint('Analytics error logMatchCreated: $e');
    }
  }

  /// Log friend request sent
  Future<void> logFriendRequestSent() async {
    try {
      await _analytics.logEvent(name: 'friend_request_sent');
    } catch (e) {
      debugPrint('Analytics error logFriendRequestSent: $e');
    }
  }

  /// Log generic custom event
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    try {
      await _analytics.logEvent(
        name: name,
        parameters: parameters,
      );
    } catch (e) {
      debugPrint('Analytics error logEvent: $e');
    }
  }
}
