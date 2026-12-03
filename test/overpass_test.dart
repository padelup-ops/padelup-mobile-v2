import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';

void main() {
  group('Clubs OpenStreetMap en direct', () {
    test('la requête vise tout ce qui porte sport=padel dans la zone', () {
      final q = Overpass.query(43.5, 1.3, 43.7, 1.5);
      expect(q, contains(r'nwr["sport"~"(^|;)padel(;|$)"](43.50000,1.30000,43.70000,1.50000)'));
      expect(q, contains('out center tags'));
    });

    test('les terrains rejoignent le club nommé le plus proche', () {
      final clubs = Overpass.group([
        {
          'type': 'way',
          'id': 1,
          'center': {'lat': 43.6, 'lon': 1.4},
          'tags': {'leisure': 'sports_centre', 'sport': 'padel', 'name': 'Padel Club', 'website': 'padel.example', 'addr:city': 'Toulouse'},
        },
        {'type': 'way', 'id': 2, 'center': {'lat': 43.6005, 'lon': 1.4005}, 'tags': {'leisure': 'pitch', 'sport': 'padel', 'covered': 'yes'}},
        {'type': 'way', 'id': 3, 'center': {'lat': 43.6006, 'lon': 1.4004}, 'tags': {'leisure': 'pitch', 'sport': 'padel', 'indoor': 'no'}},
        // Terrain isolé, loin du club : un club à lui seul.
        {'type': 'node', 'id': 4, 'lat': 43.7, 'lon': 1.5, 'tags': {'leisure': 'pitch', 'sport': 'padel'}},
        // Terrain privé : ignoré.
        {'type': 'node', 'id': 5, 'lat': 43.65, 'lon': 1.45, 'tags': {'leisure': 'pitch', 'sport': 'padel', 'access': 'private'}},
      ]);
      expect(clubs, hasLength(2));
      final club = clubs.firstWhere((c) => c.osmId == 'way/1');
      expect(club.id, 'osm:way/1');
      expect(club.courts, 2);
      expect(club.indoor, 1);
      expect(club.outdoor, 1);
      expect(club.website, 'https://padel.example');
      expect(club.city, 'Toulouse');
      expect(clubs.firstWhere((c) => c.osmId == 'node/4').courts, 1);
    });

    test('les infos en direct complètent le club embarqué sans rien effacer', () {
      const embedded = ZoneClub(osmId: 'way/1', name: 'Padel Club', latitude: 43.6, longitude: 1.4, courts: 3, phone: '0102');
      const fresh = ZoneClub(osmId: 'way/1', name: '', latitude: 43.6, longitude: 1.4, courts: 2, website: 'https://x.fr');
      final merged = embedded.mergedWith(fresh);
      expect(merged.name, 'Padel Club');
      expect(merged.courts, 3);
      expect(merged.phone, '0102');
      expect(merged.website, 'https://x.fr');
    });
  });
}
