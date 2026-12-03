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
          ? DateTime.parse(json['created_at']).toLocal()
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
  bool get isMatchEnded => type == 'match_ended';
  bool get isMatchAutoResolved => type == 'match_auto_resolved';
  bool get isMatchComment => type == 'match_comment';
  bool get isMatchPlayerLeft => type == 'match_player_left';
  bool get isMatchPlayerKicked => type == 'match_player_kicked';
  bool get isMatchPlayerJoined => type == 'match_player_joined';
  bool get isMatchEdited => type == 'match_edited';
  bool get isMatchDeleted => type == 'match_deleted';
  bool get isPublicMatchCreated => type == 'public_match_created';
  bool get isFriendRequest => type == 'friend_request';
  bool get isFriendAccepted => type == 'friend_accepted';
  bool get isAchievement => type == 'achievement';

  // Helper to determine navigation destination
  String? get navigationDestination {
    if (isMatchDeleted) {
      return null;
    } else if (isMatchEnded ||
        (isMatchReminder &&
            (message.toLowerCase().contains('terminé') ||
                message.toLowerCase().contains('évaluer') ||
                message.toLowerCase().contains('noter')))) {
      return 'match_rating';
    } else if (isMatchInvite ||
        isMatchReminder ||
        isMatchAccepted ||
        isMatchCancelled ||
        isMatchAutoResolved ||
        isMatchComment ||
        isMatchPlayerLeft ||
        isMatchPlayerKicked ||
        isMatchPlayerJoined ||
        isMatchEdited ||
        isPublicMatchCreated) {
      return matchId != null ? 'match_detail' : null;
    } else if (isFriendRequest || isFriendAccepted) {
      return 'friends';
    } else if (isAchievement) {
      return 'profile';
    }
    return null;
  }

  // Helper to get the ID for navigation
  int? get navigationId {
    if (isMatchInvite ||
        isMatchReminder ||
        isMatchAccepted ||
        isMatchCancelled ||
        isMatchEnded ||
        isMatchAutoResolved ||
        isMatchComment ||
        isMatchPlayerLeft ||
        isMatchPlayerKicked ||
        isMatchPlayerJoined ||
        isMatchEdited ||
        isPublicMatchCreated) {
      return matchId;
    } else if (isFriendRequest || isFriendAccepted) {
      return friendRequestId;
    }
    return null;
  }

  // Helper to get formatted message preferring full names where applicable
  String get displayMessage {
    if (isFriendRequest && friendRequestInfo != null) {
      final senderName = friendRequestInfo!['sender_full_name'] ??
          friendRequestInfo!['sender_name'];
      if (senderName != null && senderName.toString().trim().isNotEmpty) {
        return "$senderName vous a envoyé une demande d'ami";
      }
    } else if (isFriendAccepted && friendRequestInfo != null) {
      final responderName = friendRequestInfo!['receiver_full_name'] ??
          friendRequestInfo!['receiver_name'] ??
          friendRequestInfo!['sender_full_name'] ??
          friendRequestInfo!['sender_name'];
      if (responderName != null && responderName.toString().trim().isNotEmpty) {
        return "$responderName a accepté votre demande d'ami";
      }
    }
    return message;
  }
}
