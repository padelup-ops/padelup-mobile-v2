import 'package:flutter/material.dart';

/// Tier level constants for the community rating system
/// Players are assigned to tiers 1-8 based on their average rating from other players
class TierConstants {
  // Prevent instantiation
  TierConstants._();

  /// Get tier information based on tier level (1-8)
  static TierInfo getTierInfo(int tierLevel) {
    final validTier = tierLevel.clamp(1, 8);
    return _tierInfoMap[validTier] ?? _tierInfoMap[1]!;
  }

  /// Get tier information based on average rating (1.0-8.0)
  static TierInfo getTierFromRating(double rating) {
    final tierLevel = rating.round().clamp(1, 8);
    return getTierInfo(tierLevel);
  }

  /// Get tier color based on tier level
  static Color getTierColor(int tierLevel) {
    return getTierInfo(tierLevel).color;
  }

  /// Get tier name based on tier level
  static String getTierName(int tierLevel) {
    return getTierInfo(tierLevel).name;
  }

  /// All tier information mapped by level
  static final Map<int, TierInfo> _tierInfoMap = {
    1: TierInfo(
      level: 1,
      name: 'Découverte',
      description: 'Just starting your padel journey',
      minRating: 1.0,
      maxRating: 1.9,
      color: const Color(0xFFB0BEC5), // Grey
      icon: Icons.explore,
    ),
    2: TierInfo(
      level: 2,
      name: 'Initiation',
      description: 'Learning the basics',
      minRating: 2.0,
      maxRating: 2.9,
      color: const Color(0xFF90A4AE), // Blue Grey
      icon: Icons.school,
    ),
    3: TierInfo(
      level: 3,
      name: 'Loisir',
      description: 'Playing for fun and recreation',
      minRating: 3.0,
      maxRating: 3.9,
      color: const Color(0xFF81C784), // Light Green
      icon: Icons.sports,
    ),
    4: TierInfo(
      level: 4,
      name: 'Partenaire',
      description: 'Reliable team player',
      minRating: 4.0,
      maxRating: 4.9,
      color: const Color(0xFF66BB6A), // Green
      icon: Icons.people,
    ),
    5: TierInfo(
      level: 5,
      name: 'Adversaire',
      description: 'Challenging opponent',
      minRating: 5.0,
      maxRating: 5.9,
      color: const Color(0xFF42A5F5), // Blue
      icon: Icons.sports_tennis,
    ),
    6: TierInfo(
      level: 6,
      name: 'Stratège',
      description: 'Tactical and strategic player',
      minRating: 6.0,
      maxRating: 6.9,
      color: const Color(0xFF5C6BC0), // Indigo
      icon: Icons.psychology,
    ),
    7: TierInfo(
      level: 7,
      name: 'Perfectionniste',
      description: 'Refining skills to perfection',
      minRating: 7.0,
      maxRating: 7.9,
      color: const Color(0xFFAB47BC), // Purple
      icon: Icons.star,
    ),
    8: TierInfo(
      level: 8,
      name: 'Élite',
      description: 'Top-tier professional level',
      minRating: 8.0,
      maxRating: 8.0,
      color: const Color(0xFFFFD700), // Gold
      icon: Icons.workspace_premium,
    ),
  };

  /// List of all tiers in order
  static List<TierInfo> get allTiers =>
      List.generate(8, (index) => _tierInfoMap[index + 1]!);
}

/// Information about a specific tier level
class TierInfo {
  final int level;
  final String name;
  final String description;
  final double minRating;
  final double maxRating;
  final Color color;
  final IconData icon;

  const TierInfo({
    required this.level,
    required this.name,
    required this.description,
    required this.minRating,
    required this.maxRating,
    required this.color,
    required this.icon,
  });

  /// Get a formatted display name with level
  String get displayName => '$level. $name';

  /// Get rating range as string
  String get ratingRange => '${minRating.toStringAsFixed(1)} - ${maxRating.toStringAsFixed(1)}';

  /// Check if a rating falls within this tier
  bool containsRating(double rating) {
    return rating >= minRating && rating <= maxRating;
  }
}
