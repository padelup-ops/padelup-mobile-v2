class FriendRequest {
  final int id;
  final int senderId;
  final String senderUsername;
  final String? senderAvatar;
  final int receiverId;
  final String receiverUsername;
  final String? receiverAvatar;
  final String? message;
  final String status; // 'pending', 'accepted', 'rejected'
  final DateTime createdAt;

  FriendRequest({
    required this.id,
    required this.senderId,
    required this.senderUsername,
    this.senderAvatar,
    required this.receiverId,
    required this.receiverUsername,
    this.receiverAvatar,
    this.message,
    required this.status,
    required this.createdAt,
  });

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    // Sender info might be nested or at root level
    final senderData = json['sender_info'] ?? json;
    final receiverData = json['receiver_info'] ?? json;

    return FriendRequest(
      id: json['id'] ?? 0,
      senderId: senderData['sender_id'] ?? senderData['sender'] ?? 0,
      senderUsername: senderData['sender_username'] ?? senderData['username'] ?? '',
      senderAvatar: senderData['sender_avatar'] ?? senderData['avatar'],
      receiverId: receiverData['receiver_id'] ?? receiverData['receiver'] ?? 0,
      receiverUsername: receiverData['receiver_username'] ?? receiverData['username'] ?? '',
      receiverAvatar: receiverData['receiver_avatar'] ?? receiverData['avatar'],
      message: json['message'],
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'sender_username': senderUsername,
      'sender_avatar': senderAvatar,
      'receiver_id': receiverId,
      'receiver_username': receiverUsername,
      'receiver_avatar': receiverAvatar,
      'message': message,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
}

class Friendship {
  final int id;
  final int userId;
  final String username;
  final String? avatar;
  final int? skillLevel;
  final DateTime createdAt;

  Friendship({
    required this.id,
    required this.userId,
    required this.username,
    this.avatar,
    this.skillLevel,
    required this.createdAt,
  });

  factory Friendship.fromJson(Map<String, dynamic> json) {
    // Friend info might be nested under 'friend', 'friend_info', or 'user_info'
    final friendData = json['friend'] ?? json['friend_info'] ?? json['user_info'] ?? json;

    return Friendship(
      id: json['id'] ?? 0,
      userId: friendData['user_id'] ?? friendData['id'] ?? 0,
      username: friendData['username'] ?? '',
      avatar: friendData['avatar'],
      skillLevel: friendData['skill_level'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'username': username,
      'avatar': avatar,
      'skill_level': skillLevel,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
