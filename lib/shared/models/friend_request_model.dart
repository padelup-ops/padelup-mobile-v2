class FriendRequest {
  final int id;
  final int senderId;
  final String senderUsername;
  final String? senderFullName;
  final String? senderAvatar;
  final int receiverId;
  final String receiverUsername;
  final String? receiverFullName;
  final String? receiverAvatar;
  final String? message;
  final String status; // 'pending', 'accepted', 'rejected'
  final DateTime createdAt;

  FriendRequest({
    required this.id,
    required this.senderId,
    required this.senderUsername,
    this.senderFullName,
    this.senderAvatar,
    required this.receiverId,
    required this.receiverUsername,
    this.receiverFullName,
    this.receiverAvatar,
    this.message,
    required this.status,
    required this.createdAt,
  });

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    // Sender info might be nested or at root level
    final senderData = json['sender_info'] ?? json;
    final receiverData = json['receiver_info'] ?? json;

    final sUsername = senderData['sender_username'] ?? senderData['username'] ?? '';
    final rUsername = receiverData['receiver_username'] ?? receiverData['username'] ?? '';

    final sFn = senderData['full_name'] ?? senderData['name'] ?? senderData['sender_full_name'] ?? json['sender_full_name'] ?? json['sender_name'];
    final rFn = receiverData['full_name'] ?? receiverData['name'] ?? receiverData['receiver_full_name'] ?? json['receiver_full_name'] ?? json['receiver_name'];

    final senderFullNameStr = (sFn != null && sFn.toString().trim().isNotEmpty && sFn.toString().trim() != sUsername)
        ? sFn.toString().trim()
        : (sFn != null && sFn.toString().trim().isNotEmpty ? sFn.toString().trim() : null);

    final receiverFullNameStr = (rFn != null && rFn.toString().trim().isNotEmpty && rFn.toString().trim() != rUsername)
        ? rFn.toString().trim()
        : (rFn != null && rFn.toString().trim().isNotEmpty ? rFn.toString().trim() : null);

    return FriendRequest(
      id: json['id'] ?? 0,
      senderId: senderData['sender_id'] ?? senderData['sender'] ?? senderData['id'] ?? 0,
      senderUsername: sUsername,
      senderFullName: senderFullNameStr,
      senderAvatar: senderData['sender_avatar'] ?? senderData['avatar_url'] ?? senderData['avatar'],
      receiverId: receiverData['receiver_id'] ?? receiverData['receiver'] ?? receiverData['id'] ?? 0,
      receiverUsername: rUsername,
      receiverFullName: receiverFullNameStr,
      receiverAvatar: receiverData['receiver_avatar'] ?? receiverData['avatar_url'] ?? receiverData['avatar'],
      message: json['message'],
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  String get senderDisplayName => (senderFullName != null && senderFullName!.trim().isNotEmpty) ? senderFullName!.trim() : senderUsername;
  String get receiverDisplayName => (receiverFullName != null && receiverFullName!.trim().isNotEmpty) ? receiverFullName!.trim() : receiverUsername;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'sender_username': senderUsername,
      'sender_full_name': senderFullName,
      'sender_avatar': senderAvatar,
      'receiver_id': receiverId,
      'receiver_username': receiverUsername,
      'receiver_full_name': receiverFullName,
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
  final String? fullName;
  final String? email;
  final String? avatar;
  final int? skillLevel;
  final DateTime createdAt;

  Friendship({
    required this.id,
    required this.userId,
    required this.username,
    this.fullName,
    this.email,
    this.avatar,
    this.skillLevel,
    required this.createdAt,
  });

  factory Friendship.fromJson(Map<String, dynamic> json) {
    // Friend info might be nested under 'friend', 'friend_info', or 'user_info'
    final friendData = json['friend'] ?? json['friend_info'] ?? json['user_info'] ?? json;
    final fn = friendData['full_name'] as String?;

    return Friendship(
      id: json['id'] ?? 0,
      userId: friendData['user_id'] ?? friendData['id'] ?? 0,
      username: friendData['username'] ?? '',
      fullName: (fn != null && fn.isNotEmpty) ? fn : null,
      email: friendData['email'],
      avatar: friendData['avatar_url'] ?? friendData['avatar'],
      skillLevel: friendData['skill_level'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  String get displayName => (fullName != null && fullName!.isNotEmpty) ? fullName! : username;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'username': username,
      'full_name': fullName,
      'email': email,
      'avatar': avatar,
      'skill_level': skillLevel,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

class FriendSuggestion {
  final int id;
  final String username;
  final String? fullName;
  final String? email;
  final String? avatar;
  final int? skillLevel;
  final String? evaluationType;
  final String? city;
  bool isRequestSent;

  FriendSuggestion({
    required this.id,
    required this.username,
    this.fullName,
    this.email,
    this.avatar,
    this.skillLevel,
    this.evaluationType,
    this.city,
    this.isRequestSent = false,
  });

  factory FriendSuggestion.fromJson(Map<String, dynamic> json) {
    final fn = json['full_name'] as String?;
    return FriendSuggestion(
      id: json['id'] ?? 0,
      username: json['username'] ?? '',
      fullName: (fn != null && fn.isNotEmpty) ? fn : null,
      email: json['email'],
      avatar: json['avatar_url'] ?? json['avatar'],
      skillLevel: json['skill_level'],
      evaluationType: json['evaluation_type'],
      city: json['city'],
      isRequestSent: json['has_pending_request'] == true || json['request_sent'] == true,
    );
  }

  String get displayName => (fullName != null && fullName!.isNotEmpty) ? fullName! : username;
}

