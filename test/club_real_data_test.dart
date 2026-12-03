import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/shared/models/club_model.dart';
import 'package:padel_up/shared/models/club_real_data.dart';

ClubModel club({double rating = 0, int reviews = 0, double min = 25, double max = 60, List<Map<String, dynamic>> courts = const []}) =>
    ClubModel.fromJson({
      'id': 7,
      'name': 'Club',
      'latitude': '48.85',
      'longitude': '2.35',
      'rating': rating.toString(),
      'review_count': reviews,
      'price_min': min.toString(),
      'price_max': max.toString(),
      'currency': 'EUR',
      'courts': courts,
    });

// Terrain tel que le serveur l'envoie.
Map<String, dynamic> court(double price) => {'id': 1, 'name': 'Terrain 1', 'is_indoor': true, 'price_per_hour': price};

void main() {
  test('note : seulement avec de vrais avis de joueurs', () {
    expect(club(rating: 4.0).realRating, isNull); // 4.0 saisi, aucun avis
    expect(club(rating: 4.3, reviews: 12).realRating, 4.3);
    expect(club(reviews: 3).realRating, isNull);
  });

  test('prix : celui des terrains du club, jamais la valeur par défaut du serveur', () {
    expect(club().realMinPrice, isNull); // 25–60 € par défaut, aucun terrain
    expect(club(courts: [court(32), court(28)]).realMinPrice, 28);
    expect(club(min: 30, courts: [court(0)]).realMinPrice, 30); // terrains sans prix : fourchette du club
    expect(club(min: 0, courts: [court(0)]).realMinPrice, isNull);
  });

  test('terrains : serveur, sinon OpenStreetMap, sinon rien', () {
    expect(club().courtCountLabel, isNull);
    expect(club(courts: [court(30)]).courtCountLabel, '1 terrain');
    const osm = ZoneClub(osmId: 'way/1', name: 'Padel', latitude: 48.8, longitude: 2.3, courts: 4);
    final m = osm.toClubModel(distanceKm: 2.5);
    expect(m.courtCountLabel, '4 terrains');
    expect(m.realRating, isNull);
    expect(m.realMinPrice, isNull);
    expect(m.withDistance(7).distance, 7);
    expect(m.withDistance(7).knownCourts, 4);
  });
}
