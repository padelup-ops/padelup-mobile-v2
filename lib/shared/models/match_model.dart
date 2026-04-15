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
  final double pricePerPlayer;
  final String currency;
  final String? description;
  final String organizerId;
  final bool isPublic;
  final DateTime createdAt;
  final MatchLocation location;
  final PaymentInfo payment;
  final List<int> winnerIds;
  final List<int> loserIds;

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
    required this.pricePerPlayer,
    this.currency = 'EUR',
    this.description,
    required this.organizerId,
    this.isPublic = true,
    required this.createdAt,
    required this.location,
    required this.payment,
    this.winnerIds = const [],
    this.loserIds = const [],
  });

  factory MatchModel.fromJson(Map<String, dynamic> json) {
    return MatchModel(
      id: json['id'],
      title: json['title'],
      clubId: json['clubId'],
      courtId: json['courtId'],
      dateTime: DateTime.parse(json['dateTime']),
      duration: Duration(minutes: json['duration']),
      type: MatchType.values.byName(json['type']),
      status: MatchStatus.values.byName(json['status']),
      players: (json['players'] as List).map((p) => PlayerSlot.fromJson(p)).toList(),
      maxPlayers: json['maxPlayers'],
      minSkillLevel: json['minSkillLevel'],
      maxSkillLevel: json['maxSkillLevel'],
      pricePerPlayer: json['pricePerPlayer'].toDouble(),
      currency: json['currency'] ?? 'EUR',
      description: json['description'],
      organizerId: json['organizerId'],
      isPublic: json['isPublic'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      location: MatchLocation.fromJson(json['location']),
      payment: PaymentInfo.fromJson(json['payment']),
      winnerIds: (json['winnerIds'] as List?)?.map((e) => e as int).toList() ?? [],
      loserIds: (json['loserIds'] as List?)?.map((e) => e as int).toList() ?? [],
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
      'pricePerPlayer': pricePerPlayer,
      'currency': currency,
      'description': description,
      'organizerId': organizerId,
      'isPublic': isPublic,
      'createdAt': createdAt.toIso8601String(),
      'location': location.toJson(),
      'payment': payment.toJson(),
      'winnerIds': winnerIds,
      'loserIds': loserIds,
    };
  }

  bool get isFull => players.where((p) => p.status == PlayerStatus.confirmed).length >= maxPlayers;
  int get availableSpots => maxPlayers - players.where((p) => p.status == PlayerStatus.confirmed).length;
}

enum MatchType {
  casual,
  competitive,
  tournament,
  training,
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
  final String? userAvatar;
  final int? userSkillLevel;
  final PlayerStatus status;
  final DateTime? joinedAt;
  final double? amountPaid;

  PlayerSlot({
    this.userId,
    this.userName,
    this.userAvatar,
    this.userSkillLevel,
    required this.status,
    this.joinedAt,
    this.amountPaid,
  });

  factory PlayerSlot.fromJson(Map<String, dynamic> json) {
    return PlayerSlot(
      userId: json['userId'],
      userName: json['userName'],
      userAvatar: json['userAvatar'],
      userSkillLevel: json['userSkillLevel'],
      status: PlayerStatus.values.byName(json['status']),
      joinedAt: json['joinedAt'] != null ? DateTime.parse(json['joinedAt']) : null,
      amountPaid: json['amountPaid']?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'userName': userName,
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
      paidAt: json['paidAt'] != null ? DateTime.parse(json['paidAt']) : null,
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