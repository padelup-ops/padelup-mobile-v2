class UserModel {
  final String id;
  final String name;
  final String email;
  final String? avatar;
  final int skillLevel;  // User's self-selected level (1-10)
  final String? bio;
  final String evaluationType;
  final DateTime createdAt;
  final UserStats stats;
  final String location;
  final bool isVerified;
  final bool rightHanded;
  final bool isCompleted;

  // Community rating fields
  final double? publicSkillLevel;  // Average rating from other players (1-10)
  final int totalSkillRatings;     // Number of ratings received
  final int ratingPoints;           // Sum of all ratings received
  final int tierLevel;              // Tier 1-10 based on average rating
  final String? tierName;           // Tier name (Découverte, Initiation, etc.)

  int get maxScale => evaluationType == 'old' ? 10 : 8;
  bool get isApplePrivateRelay => email.contains('privaterelay.appleid.com');
  String get displayEmail => isApplePrivateRelay ? 'Email masqué (Apple ID)' : email;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.avatar,
    required this.skillLevel,
    this.evaluationType = 'new',
    this.bio,
    required this.createdAt,
    required this.stats,
    required this.location,
    this.isVerified = false,
    this.rightHanded = true,
    this.isCompleted = false,
    this.publicSkillLevel,
    this.totalSkillRatings = 0,
    this.ratingPoints = 0,
    this.tierLevel = 1,
    this.tierName,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    // Profile data might be nested under 'profile' key
    final profileData = json['profile'] ?? json;

    return UserModel(
      id: json['id']?.toString() ?? '',
      name: (profileData['full_name'] != null && profileData['full_name'].toString().trim().isNotEmpty)
          ? profileData['full_name']
          : (json['username'] ?? json['name'] ?? ''),
      email: json['email'] ?? '',
      avatar: profileData['avatar_url'] ?? profileData['avatar'],
      skillLevel: profileData['skill_level'] ?? profileData['skillLevel'] ?? 5,
      evaluationType: profileData['evaluation_type'] ?? profileData['evaluationType'] ?? 'new',
      bio: profileData['bio'],
      createdAt: profileData['created_at'] != null
          ? DateTime.parse(profileData['created_at'])
          : profileData['createdAt'] != null
              ? DateTime.parse(profileData['createdAt'])
              : DateTime.now(),
      stats: json['stats'] != null
          ? UserStats.fromJson(json['stats'])
          : UserStats(
              matchesPlayed: 0,
              matchesWon: 0,
              matchesLost: 0,
              winRate: 0.0,
              totalHours: 0.0,
              favoriteClubs: 0,
              achievements: [],
            ),
      location: profileData['location'] ?? '',
      isVerified: profileData['is_verified'] ?? profileData['isVerified'] ?? false,
      rightHanded: profileData['right_handed'] ?? profileData['right-handed'] ?? true,
      isCompleted: profileData['is_completed'] == true ||
          profileData['is_completed'] == 1 ||
          profileData['isCompleted'] == true,
      publicSkillLevel: profileData['public_skill_level'] != null
          ? (profileData['public_skill_level'] as num).toDouble()
          : null,
      totalSkillRatings: profileData['total_skill_ratings'] ?? profileData['totalSkillRatings'] ?? 0,
      ratingPoints: profileData['rating_points'] ?? profileData['ratingPoints'] ?? 0,
      tierLevel: profileData['tier_level'] ?? profileData['tierLevel'] ?? 1,
      tierName: profileData['tier_name'] ?? profileData['tierName'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'avatar': avatar,
      'skillLevel': skillLevel,
      'evaluationType': evaluationType,
      'bio': bio,
      'createdAt': createdAt.toIso8601String(),
      'stats': stats.toJson(),
      'location': location,
      'isVerified': isVerified,
      'rightHanded': rightHanded,
      'is_completed': isCompleted,
      'publicSkillLevel': publicSkillLevel,
      'totalSkillRatings': totalSkillRatings,
      'ratingPoints': ratingPoints,
      'tierLevel': tierLevel,
      'tierName': tierName,
    };
  }
}

class UserStats {
  final int matchesPlayed;
  final int matchesWon;
  final int matchesLost;
  final double winRate;
  final double totalHours;  // Changed to double to support decimal hours
  final int favoriteClubs;
  final List<String> achievements;

  UserStats({
    required this.matchesPlayed,
    required this.matchesWon,
    required this.matchesLost,
    required this.winRate,
    required this.totalHours,
    required this.favoriteClubs,
    required this.achievements,
  });

  factory UserStats.fromJson(Map<String, dynamic> json) {
    return UserStats(
      matchesPlayed: json['matches_played'] ?? json['matchesPlayed'] ?? 0,
      matchesWon: json['matches_won'] ?? json['matchesWon'] ?? 0,
      matchesLost: json['matches_lost'] ?? json['matchesLost'] ?? 0,
      winRate: (json['win_rate'] ?? json['winRate'] ?? 0).toDouble(),
      totalHours: (json['total_hours'] ?? json['totalHours'] ?? 0).toDouble(),
      favoriteClubs: json['favorite_clubs'] ?? json['favoriteClubs'] ?? 0,
      achievements: json['achievements'] != null
          ? List<String>.from(json['achievements'])
          : [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'matchesPlayed': matchesPlayed,
      'matchesWon': matchesWon,
      'matchesLost': matchesLost,
      'winRate': winRate,
      'totalHours': totalHours,
      'favoriteClubs': favoriteClubs,
      'achievements': achievements,
    };
  }
}