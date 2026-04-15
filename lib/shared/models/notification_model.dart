class NotificationModel {
  final int id;
  final int userId;
  final String type; // 'match_invite', 'match_reminder', 'match_accepted', 'match_cancelled', 'friend_request', 'friend_accepted', 'achievement'
  final String typeDisplay;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  // Match-related notification data
  final int? matchId;
  final Map<String, dynamic>? matchInfo;

  // Friend request-related notification data
  final int? friendRequestId;
  final Map<String, dynamic>? friendRequestInfo;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.typeDisplay,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.matchId,
    this.matchInfo,
    this.friendRequestId,
    this.friendRequestInfo,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] ?? 0,
      userId: json['user'] ?? 0,
      type: json['type'] ?? '',
      typeDisplay: json['type_display'] ?? '',
      message: json['message'] ?? '',
      isRead: json['is_read'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      matchId: json['match'],
      matchInfo: json['match_info'],
      friendRequestId: json['friend_request'],
      friendRequestInfo: json['friend_request_info'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': userId,
      'type': type,
      'type_display': typeDisplay,
      'message': message,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
      'match': matchId,
      'match_info': matchInfo,
      'friend_request': friendRequestId,
      'friend_request_info': friendRequestInfo,
    };
  }

  // Helper getters for notification types
  bool get isMatchInvite => type == 'match_invite';
  bool get isMatchReminder => type == 'match_reminder';
  bool get isMatchAccepted => type == 'match_accepted';
  bool get isMatchCancelled => type == 'match_cancelled';
  bool get isFriendRequest => type == 'friend_request';
  bool get isFriendAccepted => type == 'friend_accepted';
  bool get isAchievement => type == 'achievement';

  // Helper to determine navigation destination
  String? get navigationDestination {
    if (isMatchInvite || isMatchReminder || isMatchAccepted || isMatchCancelled) {
      return 'match_detail';
    } else if (isFriendRequest || isFriendAccepted) {
      return 'friends';
    } else if (isAchievement) {
      return 'profile';
    }
    return null;
  }

  // Helper to get the ID for navigation
  int? get navigationId {
    if (isMatchInvite || isMatchReminder || isMatchAccepted || isMatchCancelled) {
      return matchId;
    } else if (isFriendRequest || isFriendAccepted) {
      return friendRequestId;
    }
    return null;
  }
}
