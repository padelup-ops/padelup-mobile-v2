import 'package:flutter/material.dart';

/// Information about a specific tier or level
class TierInfo {
  final int level;
  final String name;
  final String description;
  final String criteria;
  final double minRating;
  final double maxRating;
  final Color color;
  final IconData icon;

  const TierInfo({
    required this.level,
    required this.name,
    required this.description,
    this.criteria = '',
    required this.minRating,
    required this.maxRating,
    required this.color,
    required this.icon,
  });

  /// Get a formatted display name with level
  String get displayName => '$level. $name';

  /// Get rating range as string
  String get ratingRange =>
      '${minRating.toStringAsFixed(1)} - ${maxRating.toStringAsFixed(1)}';

  /// Check if a rating falls within this tier
  bool containsRating(double rating) {
    return rating >= minRating && rating <= maxRating;
  }
}

/// Tier and level constants supporting both the 8-level (FFT) and 10-level scales
class TierConstants {
  TierConstants._();

  /// 8-Level FFT Scale Definitions
  static final Map<int, TierInfo> _scale8Map = {
    1: const TierInfo(
      level: 1,
      name: 'Débutant',
      description: "Je commence à jouer. J'apprends les coups de base.",
      criteria: '',
      minRating: 1.0,
      maxRating: 1.9,
      color: Color(0xFFB0BEC5), // Grey
      icon: Icons.explore,
    ),
    2: const TierInfo(
      level: 2,
      name: 'Perfectionnement',
      description:
          "Je joue les coups de base. Je joue lentement des échanges courts. Je commence à voler.",
      criteria: '',
      minRating: 2.0,
      maxRating: 2.9,
      color: Color(0xFF90A4AE), // Blue Grey
      icon: Icons.school,
    ),
    3: const TierInfo(
      level: 3,
      name: 'Élémentaire',
      description:
          "Je joue en loisir. Je sais servir et je joue des matches avec échanges, en essayant de garder la balle en jeu. Je commence à jouer avec la vitre du fond.",
      criteria: '',
      minRating: 3.0,
      maxRating: 3.9,
      color: Color(0xFF81C784), // Light Green
      icon: Icons.sports,
    ),
    4: const TierInfo(
      level: 4,
      name: 'Intermédiaire',
      description:
          "Je joue des matches avec de longs échanges et montées-descentes répétées au filet. Je monte au filet au service et après un lob. Je redescends en défense sur lob adverse pour rejouer la balle. Je joue la balle après rebond sur la vitre. Je maîtrise le placement.",
      criteria:
          "Matches gagnés en P25 et P100 avec classement en fin de tableau de P100. Moyenne de points par tournoi : 5 à 25 pts.",
      minRating: 4.0,
      maxRating: 4.9,
      color: Color(0xFF66BB6A), // Green
      icon: Icons.people,
    ),
    5: const TierInfo(
      level: 5,
      name: 'Confirmé',
      description:
          "Je maîtrise mon jeu, avec service-volée, repli sur les lobs, remontée en contre-attaque, coups avec effets, retours de service en lob dans les pieds. Je monte toujours au filet après un lob. Je finis des points à la volée et en smash.",
      criteria:
          "Top 1.050 française (femmes) / Top 10.000 française (hommes). P100 50% victoires, P250 fin de tableau.",
      minRating: 5.0,
      maxRating: 5.9,
      color: Color(0xFF42A5F5), // Blue
      icon: Icons.sports_tennis,
    ),
    6: const TierInfo(
      level: 6,
      name: 'Avancé',
      description:
          "Je maîtrise le jeu rapide et les effets, au service ou dans le jeu. Je varie les zones et vitesses de mes volées. Je défends les doubles vitres. Je maîtrise parfaitement le 360. Je contre-attaque les smashs de l'adversaire.",
      criteria:
          "Top 900 française (femmes) / Top 6.000 française (hommes). P100 (70% victoires), P250 (50% victoires), P500.",
      minRating: 6.0,
      maxRating: 6.9,
      color: Color(0xFF5C6BC0), // Indigo
      icon: Icons.psychology,
    ),
    7: const TierInfo(
      level: 7,
      name: 'Expert',
      description:
          "Je maîtrise tous les aspects du jeu et les tactiques. J'utilise un jeu avec des effets maîtrisés, comme la bandeja et la vibora. Je maîtrise parfaitement les doubles vitres, et j'utilise les vitres en contre-attaque.",
      criteria:
          "Top 450 française (femmes) / Top 3.000 française (hommes). P250 fin de série, P500 matchs gagnés.",
      minRating: 7.0,
      maxRating: 7.9,
      color: Color(0xFFAB47BC), // Purple
      icon: Icons.star,
    ),
    8: const TierInfo(
      level: 8,
      name: 'Élite',
      description:
          "Joueuse experte : top 150 française. Joueur expert : top 100 française.",
      criteria: "Joueuses et joueurs de P1000, P1500 et P2000.",
      minRating: 8.0,
      maxRating: 8.0,
      color: Color(0xFFFFD700), // Gold
      icon: Icons.workspace_premium,
    ),
  };

  /// 10-Level Scale Definitions
  static final Map<int, TierInfo> _scale10Map = {
    1: const TierInfo(
      level: 1,
      name: 'Découverte',
      description: "Premiers pas sur le court, découverte des règles et du matériel.",
      criteria: '',
      minRating: 1.0,
      maxRating: 1.9,
      color: Color(0xFFB0BEC5), // Grey
      icon: Icons.explore,
    ),
    2: const TierInfo(
      level: 2,
      name: 'Initiation',
      description: "Apprentissage des coups de base, du service et du positionnement.",
      criteria: '',
      minRating: 2.0,
      maxRating: 2.9,
      color: Color(0xFF90A4AE), // Blue Grey
      icon: Icons.school,
    ),
    3: const TierInfo(
      level: 3,
      name: 'Loisir',
      description: "Échanges réguliers à vitesse modérée, pratique récréative et conviviale.",
      criteria: '',
      minRating: 3.0,
      maxRating: 3.9,
      color: Color(0xFF81C784), // Light Green
      icon: Icons.sports,
    ),
    4: const TierInfo(
      level: 4,
      name: 'Partenaire',
      description: "Bonne régularité, placement synchronisé avec le partenaire, jeu avec vitres simples.",
      criteria: '',
      minRating: 4.0,
      maxRating: 4.9,
      color: Color(0xFF66BB6A), // Green
      icon: Icons.people,
    ),
    5: const TierInfo(
      level: 5,
      name: 'Adversaire',
      description: "Jeu dynamique, montées au filet après service/lob, finition des points à la volée.",
      criteria: '',
      minRating: 5.0,
      maxRating: 5.9,
      color: Color(0xFF42A5F5), // Blue
      icon: Icons.sports_tennis,
    ),
    6: const TierInfo(
      level: 6,
      name: 'Stratège',
      description: "Jeu tactique, maîtrise des smashs, bandejas et utilisation intelligente des vitres.",
      criteria: '',
      minRating: 6.0,
      maxRating: 6.9,
      color: Color(0xFF5C6BC0), // Indigo
      icon: Icons.psychology,
    ),
    7: const TierInfo(
      level: 7,
      name: 'Perfectionniste',
      description: "Jeu rapide et précis, variation des effets, solide en défense et contre-attaque.",
      criteria: '',
      minRating: 7.0,
      maxRating: 7.9,
      color: Color(0xFFAB47BC), // Purple
      icon: Icons.star,
    ),
    8: const TierInfo(
      level: 8,
      name: 'Challenger',
      description: "Niveau tournoi confirmé, grande régularité sous pression, viboras et 360.",
      criteria: 'Matches de tournois régionaux et nationaux réguliers.',
      minRating: 8.0,
      maxRating: 8.9,
      color: Color(0xFFE91E63), // Pink/Magenta
      icon: Icons.shield,
    ),
    9: const TierInfo(
      level: 9,
      name: 'Compétiteur',
      description: "Joueur de compétition chevronné, maîtrise de tous les coups et schémas tactiques.",
      criteria: 'Tournois majeurs et classements avancés.',
      minRating: 9.0,
      maxRating: 9.9,
      color: Color(0xFFFF9800), // Orange
      icon: Icons.military_tech,
    ),
    10: const TierInfo(
      level: 10,
      name: 'Élite',
      description: "Joueur de très haut niveau / professionnel, circuit national et international.",
      criteria: 'Tournois professionnels, Top classement.',
      minRating: 10.0,
      maxRating: 10.0,
      color: Color(0xFFFFD700), // Gold
      icon: Icons.workspace_premium,
    ),
  };

  /// Get max scale (8 or 10) based on evaluationType ('new' = 8, 'old' = 10)
  static int getMaxScale([String evaluationType = 'new']) {
    return evaluationType == 'old' ? 10 : 8;
  }

  /// Get tier information based on level and evaluationType
  static TierInfo getTierInfo(int tierLevel, [String evaluationType = 'new']) {
    final isOld = evaluationType == 'old';
    final maxScale = isOld ? 10 : 8;
    final validTier = tierLevel.clamp(1, maxScale);
    final map = isOld ? _scale10Map : _scale8Map;
    return map[validTier] ?? map[1]!;
  }

  /// Get tier information based on average rating
  static TierInfo getTierFromRating(double rating, [String evaluationType = 'new']) {
    final maxScale = evaluationType == 'old' ? 10 : 8;
    final tierLevel = rating.round().clamp(1, maxScale);
    return getTierInfo(tierLevel, evaluationType);
  }

  /// Get tier color
  static Color getTierColor(int tierLevel, [String evaluationType = 'new']) {
    return getTierInfo(tierLevel, evaluationType).color;
  }

  /// Get tier name
  static String getTierName(int tierLevel, [String evaluationType = 'new']) {
    return getTierInfo(tierLevel, evaluationType).name;
  }

  /// List of all tiers for a given scale
  static List<TierInfo> getAllTiers([String evaluationType = 'new']) {
    final isOld = evaluationType == 'old';
    final count = isOld ? 10 : 8;
    final map = isOld ? _scale10Map : _scale8Map;
    return List.generate(count, (index) => map[index + 1]!);
  }

  /// Backward compatibility for legacy calls
  static List<TierInfo> get allTiers => getAllTiers('new');
}
