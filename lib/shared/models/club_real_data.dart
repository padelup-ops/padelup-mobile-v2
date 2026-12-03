import 'dart:math' as math;

import 'club_model.dart';

/// Ce que l'app affiche d'un club : seulement des données réelles.
///
/// - Note : seulement si elle vient d'avis de joueurs (au moins un avis). Une note saisie à la main sans aucun avis
///   n'est pas montrée.
/// - Prix : celui des terrains du club dans PadelUp. Un club sans terrain sur le serveur n'a pas de prix réel (la
///   fourchette 25–60 € est la valeur par défaut du serveur) : rien n'est affiché. Les prix réels des clubs
///   Playtomic / Anybuddy apparaissent avec les créneaux, sur la fiche du club.
/// - Terrains : ceux du serveur, sinon le nombre relevé sur OpenStreetMap ; 0 = inconnu, rien n'est affiché.
extension ClubRealData on ClubModel {
  double? get realRating => reviewCount > 0 && rating > 0 ? rating : null;

  double? get realMinPrice {
    if (courts.isEmpty) return null;
    final prices = courts.map((c) => c.pricePerHour).where((p) => p > 0);
    if (prices.isNotEmpty) return prices.reduce(math.min);
    return priceRange.min > 0 ? priceRange.min : null;
  }

  int get courtCount => courts.isNotEmpty ? courts.length : knownCourts;

  String? get courtCountLabel {
    final n = courtCount;
    if (n <= 0) return null;
    return '$n terrain${n > 1 ? 's' : ''}';
  }
}
