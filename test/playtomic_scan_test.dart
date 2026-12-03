import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padel_up/features/booking/club_links.dart';
import 'package:padel_up/features/booking/club_platforms.dart';
import 'package:padel_up/features/booking/playtomic_api.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/shared/models/club_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _pt(String id, String name, String postcode, {double? lat, double? lon}) => {
      'id': id,
      'name': name,
      'slug': name.toLowerCase().replaceAll(' ', '-'),
      'address': {
        'country_code': 'fr',
        'postal_code': postcode,
        'city': 'Ville',
        if (lat != null) 'coordinate': {'lat': lat, 'lon': lon},
      },
    };

const _lille = '11111111-1111-4111-8111-111111111111';
const _roubaix = '22222222-2222-4222-8222-222222222222';

ClubModel _club(String id, String name, String address, double lat, double lng) => ClubModel.fromJson({
      'id': id,
      'name': name,
      'address': address,
      'city': '',
      'latitude': lat,
      'longitude': lng,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Playtomic : bon club, au bon endroit', () {
    const roubaix = ZoneClub(osmId: 'way/1', name: 'Urban Padel Roubaix', latitude: 50.69, longitude: 3.18, postcode: '59100');

    test('coordonnées et ville lues dans la recherche', () {
      final payload = jsonEncode({
        'clubs': [_pt(_lille, 'Urban Padel Lille', '59000', lat: 50.63, lon: 3.06)]
      });
      final c = PlaytomicApi.parseClubs(payload).single;
      expect(c.lat, 50.63);
      expect(c.lng, 3.06);
      expect(c.city, 'Ville');
      expect(c.postalCode, '59000');
    });

    test('« Urban Padel Lille » n\'est pas « Urban Padel Roubaix »', () {
      const lille = PlaytomicClub(id: _lille, name: 'Urban Padel Lille', slug: 'l', postalCode: '59000');
      const rbx = PlaytomicClub(id: _roubaix, name: 'Urban Padel Roubaix', slug: 'r', postalCode: '59100');
      expect(PlaytomicApi.samePlace(roubaix, lille), isFalse);
      expect(PlaytomicApi.samePlace(roubaix, rbx), isTrue);
      expect(PlaytomicApi.pick(roubaix, [lille, rbx])?.id, _roubaix);
      expect(PlaytomicApi.pick(roubaix, [lille]), isNull);
    });

    test('distance : moins de 1,5 km = même endroit, plus de 5 km = autre club', () {
      const near = PlaytomicClub(id: _roubaix, name: 'Urban Padel', slug: 'r', lat: 50.695, lng: 3.18);
      const far = PlaytomicClub(id: _lille, name: 'Urban Padel', slug: 'l', lat: 50.63, lng: 3.06);
      expect(PlaytomicApi.samePlace(roubaix, near), isTrue);
      expect(PlaytomicApi.samePlace(roubaix, far), isFalse);
    });

    test('endroit inconnu : accepté pour une recherche du club, pas pour relier un autre club', () {
      const unknown = PlaytomicClub(id: _roubaix, name: 'Urban Padel Roubaix', slug: 'r');
      expect(PlaytomicApi.samePlace(roubaix, unknown), isNull);
      expect(PlaytomicApi.pick(roubaix, [unknown]), isNotNull);
      expect(PlaytomicApi.pick(roubaix, [unknown], sure: true), isNull);
    });
  });

  group('Onglet Playtomic : recherche des clubs de la carte', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('une recherche sert aussi au club voisin ; un club absent n\'est pas recherché deux fois', () async {
      final asked = <String>[];
      final client = MockClient((req) async {
        final q = req.url.queryParameters['q'] ?? '';
        asked.add(q);
        if (q.contains('Urban')) {
          return http.Response(
            jsonEncode({
              'clubs': [_pt(_lille, 'Urban Padel Lille', '59000'), _pt(_roubaix, 'Urban Padel Roubaix', '59100')]
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'clubs': []}), 200);
      });
      final clubs = [
        _club('c1', 'Urban Padel Lille', '1 rue A, 59000 Lille', 50.63, 3.06),
        _club('c2', 'Urban Padel Roubaix', '2 rue B, 59100 Roubaix', 50.69, 3.18),
        _club('c3', 'Le Smash Wattrelos', '3 rue C, 59150 Wattrelos', 50.70, 3.21),
        _club('c4', 'Terrains de padel', '', 50.65, 3.10),
      ];
      final found = <String>[];
      final end = await http.runWithClient(
        () => PlaytomicScan.run(clubs, onFound: found.add, gap: Duration.zero, nearLat: 50.63, nearLng: 3.06),
        () => client,
      );
      expect(end, PlaytomicScanEnd.done);
      expect(found, ['c1', 'c2']);
      // Lille cherché, Roubaix relié par la même réponse, Wattrelos cherché (deux formes), « Terrains de padel » jamais.
      expect(asked.where((q) => q.contains('Urban')).length, 1);
      expect(asked.where((q) => q.contains('Smash')).length, 2);
      expect((await ClubLinks.instance.get('c2'))?.key, _roubaix);

      asked.clear();
      await http.runWithClient(
        () => PlaytomicScan.run([clubs[2]], onFound: found.add, gap: Duration.zero),
        () => client,
      );
      expect(asked, isEmpty); // absent cette semaine : pas de nouvelle recherche
    });

    test('Playtomic refuse (403) : arrêt immédiat, plus aucune demande pendant 24 h', () async {
      var calls = 0;
      final client = MockClient((req) async {
        calls++;
        return http.Response('Forbidden', 403);
      });
      final clubs = [
        _club('d1', 'Padel Factory Lomme', '59160 Lomme', 50.64, 2.99),
        _club('d2', 'Padel Square Lesquin', '59810 Lesquin', 50.59, 3.11),
      ];
      final end = await http.runWithClient(
        () => PlaytomicScan.run(clubs, onFound: (_) {}, gap: Duration.zero),
        () => client,
      );
      expect(end, PlaytomicScanEnd.blocked);
      expect(calls, 1);
      expect(await ClubLinks.instance.playtomicPaused(), isTrue);
      final again = await http.runWithClient(
        () => PlaytomicScan.run(clubs, onFound: (_) {}, gap: Duration.zero),
        () => client,
      );
      expect(again, PlaytomicScanEnd.blocked);
      expect(calls, 1);
    });
  });
}
