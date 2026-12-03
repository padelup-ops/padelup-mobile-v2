import '../../services/auth_service.dart';

class MatchModel {
  final String id;
  final String title;
  final String clubId;
  final String courtId;
  final DateTime dateTime;
  final Duration duration;
  final MatchType type;
  final MatchStatus status;
  final List<PlayerSlot> players;
  final int maxPlayers;
  final int minSkillLevel;
  final int maxSkillLevel;
  final String evaluationType;
  final double pricePerPlayer;
  final String currency;
  final String? description;
  final String organizerId;
  final String? organizerName;
  final String? organizerAvatar;
  final bool isPublic;
  final DateTime createdAt;
  final MatchLocation location;
  final PaymentInfo payment;
  final List<int> winnerIds;
  final List<int> loserIds;
  final String? shareCode;
  final String? shareLink;
  final int commentsCount;
  final bool isEdited;
  final DateTime? editedAt;

  int get maxScale => evaluationType == 'old' ? 10 : 8;

  String get formattedCommentsCount {
    if (commentsCount >= 1000000) {
      final val = commentsCount / 1000000.0;
      return '${val.toStringAsFixed(val >= 10 || val % 1 == 0 ? 0 : 1)}M';
    } else if (commentsCount >= 1000) {
      final val = commentsCount / 1000.0;
      return '${val.toStringAsFixed(val >= 10 || val % 1 == 0 ? 0 : 1)}K';
    }
    return commentsCount.toString();
  }

  String get organizerDisplayName {
    final currentUserId = AuthService.instance.currentUser?.id;
    if (organizerId.isNotEmpty && currentUserId != null && organizerId == currentUserId) {
      final myName = AuthService.instance.currentUser?.name;
      if (myName != null && myName.trim().isNotEmpty) {
        return myName.trim();
      }
    }
    if (organizerName != null && organizerName!.trim().isNotEmpty) {
      return organizerName!.trim();
    }
    for (final p in players) {
      if (p.userId == organizerId && p.displayName.trim().isNotEmpty) {
        return p.displayName.trim();
      }
    }
    return 'Organisateur';
  }

  String? get organizerDisplayAvatar {
    if (organizerAvatar != null && organizerAvatar!.trim().isNotEmpty) {
      return organizerAvatar;
    }
    for (final p in players) {
      if (p.userId == organizerId && p.userAvatar != null && p.userAvatar!.trim().isNotEmpty) {
        return p.userAvatar;
      }
    }
    return null;
  }

  MatchModel({
    required this.id,
    required this.title,
    required this.clubId,
    required this.courtId,
    required this.dateTime,
    required this.duration,
    required this.type,
    required this.status,
    required this.players,
    required this.maxPlayers,
    required this.minSkillLevel,
    required this.maxSkillLevel,
    this.evaluationType = 'new',
    required this.pricePerPlayer,
    this.currency = 'EUR',
    this.description,
    required this.organizerId,
    this.organizerName,
    this.organizerAvatar,
    this.isPublic = true,
    required this.createdAt,
    required this.location,
    required this.payment,
    this.winnerIds = const [],
    this.loserIds = const [],
    this.shareCode,
    this.shareLink,
    this.commentsCount = 0,
    this.isEdited = false,
    this.editedAt,
  });

  factory MatchModel.fromJson(Map<String, dynamic> json) {
    return MatchModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? '',
      clubId: json['clubId']?.toString() ?? json['club_id']?.toString() ?? '',
      courtId: json['courtId']?.toString() ?? json['court_id']?.toString() ?? '',
      dateTime: (DateTime.tryParse(json['dateTime'] ?? json['date_time'] ?? '') ?? DateTime.now()).toLocal(),
      duration: Duration(minutes: json['duration'] ?? 90),
      type: MatchType.values.byName(json['type'] ?? 'casual'),
      status: MatchStatus.values.byName(json['status'] ?? 'open'),
      players: (json['players'] as List?)?.map((p) => PlayerSlot.fromJson(p)).toList() ?? [],
      maxPlayers: json['maxPlayers'] ?? json['max_players'] ?? 4,
      minSkillLevel: json['minSkillLevel'] ?? json['min_skill_level'] ?? 1,
      maxSkillLevel: json['maxSkillLevel'] ?? json['max_skill_level'] ?? 8,
      evaluationType: json['evaluationType'] ?? json['evaluation_type'] ?? 'new',
      pricePerPlayer: (json['pricePerPlayer'] ?? json['price_per_player'] ?? 0).toDouble(),
      currency: json['currency'] ?? 'EUR',
      description: json['description'],
      organizerId: json['organizerId']?.toString() ?? json['organizer']?.toString() ?? '',
      organizerName: (() {
        final info = json['organizer_info'];
        if (info is Map) {
          final n = info['name'] ?? info['full_name'];
          if (n != null && n.toString().trim().isNotEmpty) return n.toString().trim();
          final u = info['username'];
          if (u != null && u.toString().trim().isNotEmpty) return u.toString().trim();
        }
        final directName = json['organizer_name'] ?? json['organizerName'];
        if (directName != null && directName.toString().trim().isNotEmpty) {
          return directName.toString().trim();
        }
        return null;
      })(),
      organizerAvatar: json['organizer_info']?['avatar'] ??
          json['organizer_avatar'] ??
          json['organizerAvatar'],
      isPublic: json['isPublic'] ?? json['is_public'] ?? true,
      createdAt: (DateTime.tryParse(json['createdAt'] ?? json['created_at'] ?? '') ?? DateTime.now()).toLocal(),
      location: MatchLocation.fromJson(json['location'] ?? {}),
      payment: PaymentInfo.fromJson(json['payment'] ?? {}),
      winnerIds: (json['winnerIds'] as List? ?? json['winners'] as List? ?? json['winner_ids'] as List?)?.map((e) {
        if (e is int) return e;
        if (e is num) return e.toInt();
        return int.tryParse(e.toString()) ?? 0;
      }).where((id) => id > 0).toList() ?? [],
      loserIds: (json['loserIds'] as List? ?? json['losers'] as List? ?? json['loser_ids'] as List?)?.map((e) {
        if (e is int) return e;
        if (e is num) return e.toInt();
        return int.tryParse(e.toString()) ?? 0;
      }).where((id) => id > 0).toList() ?? [],
      shareCode: json['shareCode'] ?? json['share_code'],
      shareLink: json['shareLink'] ?? json['share_link'],
      commentsCount: json['commentsCount'] ?? json['comments_count'] ?? 0,
      isEdited: json['isEdited'] ?? json['is_edited'] ?? false,
      editedAt: (json['editedAt'] != null || json['edited_at'] != null)
          ? DateTime.tryParse(json['editedAt'] ?? json['edited_at'])?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'clubId': clubId,
      'courtId': courtId,
      'dateTime': dateTime.toIso8601String(),
      'duration': duration.inMinutes,
      'type': type.name,
      'status': status.name,
      'players': players.map((p) => p.toJson()).toList(),
      'maxPlayers': maxPlayers,
      'minSkillLevel': minSkillLevel,
      'maxSkillLevel': maxSkillLevel,
      'evaluationType': evaluationType,
      'pricePerPlayer': pricePerPlayer,
      'currency': currency,
      'description': description,
      'organizerId': organizerId,
      'organizerName': organizerName,
      'organizerAvatar': organizerAvatar,
      'isPublic': isPublic,
      'createdAt': createdAt.toIso8601String(),
      'location': location.toJson(),
      'payment': payment.toJson(),
      'winnerIds': winnerIds,
      'loserIds': loserIds,
      'shareCode': shareCode,
      'shareLink': shareLink,
      'comments_count': commentsCount,
      'is_edited': isEdited,
      'edited_at': editedAt?.toIso8601String(),
    };
  }

  MatchModel copyWith({
    String? id,
    String? title,
    String? clubId,
    String? courtId,
    DateTime? dateTime,
    Duration? duration,
    MatchType? type,
    MatchStatus? status,
    List<PlayerSlot>? players,
    int? maxPlayers,
    int? minSkillLevel,
    int? maxSkillLevel,
    String? evaluationType,
    double? pricePerPlayer,
    String? currency,
    String? description,
    String? organizerId,
    String? organizerName,
    String? organizerAvatar,
    bool? isPublic,
    DateTime? createdAt,
    MatchLocation? location,
    PaymentInfo? payment,
    List<int>? winnerIds,
    List<int>? loserIds,
    String? shareCode,
    String? shareLink,
    int? commentsCount,
    bool? isEdited,
    DateTime? editedAt,
  }) {
    return MatchModel(
      id: id ?? this.id,
      title: title ?? this.title,
      clubId: clubId ?? this.clubId,
      courtId: courtId ?? this.courtId,
      dateTime: dateTime ?? this.dateTime,
      duration: duration ?? this.duration,
      type: type ?? this.type,
      status: status ?? this.status,
      players: players ?? this.players,
      maxPlayers: maxPlayers ?? this.maxPlayers,
      minSkillLevel: minSkillLevel ?? this.minSkillLevel,
      maxSkillLevel: maxSkillLevel ?? this.maxSkillLevel,
      evaluationType: evaluationType ?? this.evaluationType,
      pricePerPlayer: pricePerPlayer ?? this.pricePerPlayer,
      currency: currency ?? this.currency,
      description: description ?? this.description,
      organizerId: organizerId ?? this.organizerId,
      organizerName: organizerName ?? this.organizerName,
      organizerAvatar: organizerAvatar ?? this.organizerAvatar,
      isPublic: isPublic ?? this.isPublic,
      createdAt: createdAt ?? this.createdAt,
      location: location ?? this.location,
      payment: payment ?? this.payment,
      winnerIds: winnerIds ?? this.winnerIds,
      loserIds: loserIds ?? this.loserIds,
      shareCode: shareCode ?? this.shareCode,
      shareLink: shareLink ?? this.shareLink,
      commentsCount: commentsCount ?? this.commentsCount,
      isEdited: isEdited ?? this.isEdited,
      editedAt: editedAt ?? this.editedAt,
    );
  }

  bool get isFull => players.where((p) => p.status == PlayerStatus.confirmed).length >= maxPlayers;

  /// True when no confirmed player besides the organizer is in the match.
  /// There is no result to declare: the organizer wins by default (the
  /// backend records it when the match ends). Same rule as the backend's
  /// `Match._check_and_set_solo_creator_winner`.
  bool get isSoloMatch => !players.any((p) =>
      p.status == PlayerStatus.confirmed &&
      p.userId != null &&
      p.userId != organizerId);
  int get availableSpots => maxPlayers - players.where((p) => p.status == PlayerStatus.confirmed).length;
}

enum MatchType {
  casual,
  competitive,
  tournament,
  training,
}

extension MatchTypeExtension on MatchType {
  String get displayName {
    switch (this) {
      case MatchType.casual:
        return 'Amical';
      case MatchType.competitive:
        return 'Compétitif';
      case MatchType.tournament:
        return 'Tournoi';
      case MatchType.training:
        return 'Entraînement';
    }
  }
}

enum MatchStatus {
  open,
  full,
  inProgress,
  completed,
  cancelled,
}

class PlayerSlot {
  final String? userId;
  final String? userName;
  final String? userFullName;
  final String? userAvatar;
  final int? userSkillLevel;
  final PlayerStatus status;
  final DateTime? joinedAt;
  final double? amountPaid;

  PlayerSlot({
    this.userId,
    this.userName,
    this.userFullName,
    this.userAvatar,
    this.userSkillLevel,
    required this.status,
    this.joinedAt,
    this.amountPaid,
  });

  String get displayName {
    final currentUserId = AuthService.instance.currentUser?.id;
    if (userId != null && currentUserId != null && userId == currentUserId) {
      final myName = AuthService.instance.currentUser?.name;
      if (myName != null && myName.trim().isNotEmpty) {
        return myName.trim();
      }
    }
    if (userFullName != null && userFullName!.trim().isNotEmpty) {
      return userFullName!.trim();
    }
    if (userName != null && userName!.trim().isNotEmpty) {
      return userName!.trim();
    }
    return 'Joueur';
  }

  factory PlayerSlot.fromJson(Map<String, dynamic> json) {
    final rawFullName = json['userFullName'] ??
        json['user_full_name'] ??
        json['full_name'] ??
        json['name'] ??
        json['user_info']?['full_name'] ??
        json['user_info']?['name'];
    final rawUserName = json['userName'] ??
        json['user_name'] ??
        json['username'] ??
        json['user_info']?['username'];

    final parsedFullName = rawFullName != null && rawFullName.toString().trim().isNotEmpty
        ? rawFullName.toString().trim()
        : null;
    final parsedUserName = parsedFullName ??
        (rawUserName != null && rawUserName.toString().trim().isNotEmpty
            ? rawUserName.toString().trim()
            : null);

    final statusRaw = json['status'];
    PlayerStatus parsedStatus = PlayerStatus.pending;
    if (statusRaw is PlayerStatus) {
      parsedStatus = statusRaw;
    } else if (statusRaw != null) {
      try {
        parsedStatus = PlayerStatus.values.byName(statusRaw.toString());
      } catch (_) {
        parsedStatus = PlayerStatus.pending;
      }
    }

    return PlayerSlot(
      userId: json['userId']?.toString() ?? json['user_id']?.toString() ?? json['user']?.toString(),
      userName: parsedUserName,
      userFullName: parsedFullName,
      userAvatar: json['userAvatar'] ?? json['user_avatar'] ?? json['avatar'] ?? json['user_info']?['avatar'],
      userSkillLevel: json['userSkillLevel'] ?? json['user_skill_level'] ?? json['skill_level'] ?? json['user_info']?['skill_level'],
      status: parsedStatus,
      joinedAt: json['joinedAt'] != null
          ? DateTime.tryParse(json['joinedAt'].toString())
          : (json['joined_at'] != null ? DateTime.tryParse(json['joined_at'].toString()) : null),
      amountPaid: (json['amountPaid'] ?? json['amount_paid'])?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'userName': userName,
      'userFullName': userFullName,
      'userAvatar': userAvatar,
      'userSkillLevel': userSkillLevel,
      'status': status.name,
      'joinedAt': joinedAt?.toIso8601String(),
      'amountPaid': amountPaid,
    };
  }

  bool get isEmpty => userId == null;
}

enum PlayerStatus {
  empty,
  pending,
  confirmed,
  declined,
  cancelled,
}

class MatchLocation {
  final String clubName;
  final String courtName;
  final String address;
  final double latitude;
  final double longitude;

  MatchLocation({
    required this.clubName,
    required this.courtName,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  factory MatchLocation.fromJson(Map<String, dynamic> json) {
    return MatchLocation(
      clubName: json['clubName'],
      courtName: json['courtName'],
      address: json['address'],
      latitude: json['latitude'].toDouble(),
      longitude: json['longitude'].toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'clubName': clubName,
      'courtName': courtName,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}

class PaymentInfo {
  final double totalAmount;
  final String currency;
  final PaymentStatus status;
  final String? paymentMethod;
  final DateTime? paidAt;

  PaymentInfo({
    required this.totalAmount,
    this.currency = 'EUR',
    required this.status,
    this.paymentMethod,
    this.paidAt,
  });

  factory PaymentInfo.fromJson(Map<String, dynamic> json) {
    return PaymentInfo(
      totalAmount: json['totalAmount'].toDouble(),
      currency: json['currency'] ?? 'EUR',
      status: PaymentStatus.values.byName(json['status']),
      paymentMethod: json['paymentMethod'],
      paidAt: json['paidAt'] != null ? DateTime.tryParse(json['paidAt'])?.toLocal() : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'totalAmount': totalAmount,
      'currency': currency,
      'status': status.name,
      'paymentMethod': paymentMethod,
      'paidAt': paidAt?.toIso8601String(),
    };
  }
}

enum PaymentStatus {
  pending,
  paid,
  failed,
  refunded,
}