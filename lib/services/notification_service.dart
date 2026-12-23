import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/notification_model.dart';
import '../core/constants/app_messages.dart';

class NotificationService {
  static NotificationService? _instance;

  NotificationService._();

  static NotificationService get instance {
    _instance ??= NotificationService._();
    return _instance!;
  }

  // Cache for unread count
  int _unreadCount = 0;
  int get unreadCount => _unreadCount;

  // Get notifications
  Future<Map<String, dynamic>> getNotifications({bool unreadOnly = false}) async {
    try {
      final queryParams = <String, String>{'target': 'mobile'};
      if (unreadOnly) {
        queryParams['unread_only'] = 'true';
      }
      final response = await HttpService.getList(
        ApiConfig.notifications,
        queryParams: queryParams,
      );

      // Response is a list of notifications
      final notifications = response
          .map((json) => NotificationModel.fromJson(json as Map<String, dynamic>))
          .toList();

      // Update unread count
      _unreadCount = notifications.where((n) => !n.isRead).length;

      return {
        'success': true,
        'notifications': notifications,
        'unread_count': _unreadCount,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger vos notifications. Veuillez réessayer.")};
    }
  }

  // Mark notifications as read
  Future<Map<String, dynamic>> markAsRead({List<int>? notificationIds}) async {
    try {
      final Map<String, dynamic> body = {};
      if (notificationIds != null && notificationIds.isNotEmpty) {
        body['notification_ids'] = notificationIds;
      }

      final response = await HttpService.put(
        ApiConfig.notifications,
        body: body,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Update unread count - refetch to get accurate count
      await getNotifications();

      return {
        'success': true,
        'message': response['message'] ?? 'Notifications marked as read',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de marquer les notifications comme lues. Veuillez réessayer.")};
    }
  }

  // Mark single notification as read
  Future<Map<String, dynamic>> markSingleAsRead(int notificationId) async {
    return markAsRead(notificationIds: [notificationId]);
  }

  // Mark all notifications as read
  Future<Map<String, dynamic>> markAllAsRead() async {
    return markAsRead();
  }

  // Get unread count
  Future<Map<String, dynamic>> getUnreadCount() async {
    try {
      final result = await getNotifications(unreadOnly: true);

      if (!result['success']) {
        return result;
      }

      final notifications = result['notifications'] as List<NotificationModel>;
      _unreadCount = notifications.length;

      return {
        'success': true,
        'count': _unreadCount,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger vos notifications. Veuillez réessayer.")};
    }
  }

  // Invite friends to a match
  Future<Map<String, dynamic>> inviteFriendsToMatch({
    required int matchId,
    required List<int> friendIds,
    bool add = false,
  }) async {
    try {
      final response = await HttpService.post(
        '${ApiConfig.matches}$matchId${ApiConfig.matchInvite}',
        body: {
          'friend_ids': friendIds,
          // « add » : l'organisateur pose ses amis dans le match, sans qu'ils aient à rejoindre.
          if (add) 'add': true,
        },
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Invitations sent successfully',
        'invited_count': response['invited_count'] ?? 0,
        'total_requested': response['total_requested'] ?? 0,
        'results': response['results'] ?? [],
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'inviter vos amis. Veuillez réessayer.")};
    }
  }

  // Reset unread count cache (useful after logout)
  void resetUnreadCount() {
    _unreadCount = 0;
  }

  // Delete single notification
  Future<Map<String, dynamic>> deleteNotification(int notificationId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.notifications}$notificationId/',
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      await getNotifications();
      return {
        'success': true,
        'message': response['message'] ?? 'Notification supprimée',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de supprimer la notification. Veuillez réessayer.")};
    }
  }

  // Delete all notifications (bulk)
  Future<Map<String, dynamic>> deleteAllNotifications() async {
    try {
      final response = await HttpService.delete(
        ApiConfig.notifications,
        body: {'target': 'mobile'},
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      _unreadCount = 0;
      return {
        'success': true,
        'message': response['message'] ?? 'Toutes les notifications ont été supprimées',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de supprimer la notification. Veuillez réessayer.")};
    }
  }
}
