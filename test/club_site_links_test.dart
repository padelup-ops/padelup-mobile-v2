import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/club_links.dart';
import 'package:padel_up/features/booking/club_platforms.dart';
import 'package:padel_up/features/booking/club_site_links.dart';
import 'package:padel_up/features/booking/playtomic_api.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/shared/models/club_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = '2ea46d91-f7ed-4e4a-aa5c-392ee5995ad9';

ClubModel _club(String id, String name, String website, double lat, double lng) => ClubModel.fromJson({
      'id': id,
      'name': name,
      'address': '',
      'latitude': lat,
      'longitude': lng,
      'website': website,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Liens Playtomic et Anybuddy', () {
    test('lien de partage Playtomic : identifiant et page', () {
      final l = ClubLinks.fromWebsite('https://playtomic.io/padelbreak-bondues/$_id?q=PADEL~2026-12-04')!;
      expect((l.provider, l.key, l.slug), (BookingProvider.playtomic, _id, 'padelbreak-bondues'));
    });

    test('identifiant seul : créneaux lisibles, page ouverte par l\'identifiant', () {
      final l = ClubLinks.fromWebsite('https://playtomic.io/clubs/$_id')!;
      expect((l.key, l.slug), (_id, _id));
      expect(PlaytomicApi.clubUrl(l.slug, DateTime(2026, 12, 4)), startsWith('https://playtomic.io/clubs/$_id?'));
    });

    test('page du club seule : sur Playtomic, sans identifiant', () {
      final l = ClubLinks.fromWebsite('https://playtomic.com/clubs/padelbreak-bondues')!;
      expect((l.provider, l.key, l.slug), (BookingProvider.playtomic, '', 'padelbreak-bondues'));
    });

    test('Anybuddy et adresse ordinaire', () {
      expect(ClubLinks.fromWebsite('https://www.anybuddyapp.com/fr/club/padelshot-lille')?.key, 'padelshot-lille');
      expect(ClubLinks.fromWebsite('https://www.padel-club.fr/'), isNull);
    });

    test('créneaux d\'un club sans identifiant : message clair, aucun appel', () async {
      const club = ZoneClub(osmId: 'way/1', name: 'PadelBreak', latitude: 50.7, longitude: 3.1);
      final l = ClubLinks.fromWebsite('https://playtomic.com/clubs/padelbreak-bondues')!;
      expect(() => ClubLinks.instance.slots(club, l, DateTime(2026, 12, 4)), throwsA(isA<ProviderUnavailable>()));
    });

    test('équipe PadelUp : identifiant Playtomic saisi sur le club du serveur', () {
      final c = ClubModel.fromJson({'id': 7, 'name': 'Club', 'address': '', 'playtomic_tenant_id': _id});
      expect(c.playtomicTenantId, _id);
      expect(ClubPlatforms.providerOf(server: BookingProvider.playtomic), BookingProvider.playtomic);
    });
  });

  group('Bouton « Réserver » du site d\'un club', () {
    test('lien, widget intégré ou adresse échappée dans la page', () {
      expect(ClubSiteLinks.inPage('<a class="btn" href="https://playtomic.io/padel-x/$_id">Réserver</a>')?.key, _id);
      expect(ClubSiteLinks.inPage('<iframe src="https://playtomic.io/clubs/$_id"></iframe>')?.key, _id);
      expect(ClubSiteLinks.inPage('{"url":"https:\\/\\/playtomic.io\\/padel-x\\/$_id"}')?.key, _id);
      expect(ClubSiteLinks.inPage('<a href="https://anybuddyapp.com/fr/club/padel-x">Jouer</a>')?.key, 'padel-x');
      expect(ClubSiteLinks.inPage('<a href="/contact">Contact</a>'), isNull);
    });

    test('page « réservation » du même site seulement', () {
      final base = Uri.parse('https://www.padel-x.fr/');
      const html = '<a href="https://autre.fr/reserver">Réserver</a> <a href="/nos-terrains">Réserver un terrain</a>';
      expect(ClubSiteLinks.bookingPage(html, base).toString(), 'https://www.padel-x.fr/nos-terrains');
      expect(ClubSiteLinks.bookingPage('<a href="/contact">Contact</a>', base), isNull);
    });
  });

  group('Onglets Playtomic / Anybuddy : lecture des sites des clubs', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('lien trouvé sur une sous-page ; site sans lien relu seulement le mois suivant ; jamais Playtomic', () async {
      final asked = <Uri>[];
      final client = MockClient((req) async {
        asked.add(req.url);
        switch ('${req.url.host}${req.url.path.isEmpty ? '/' : req.url.path}') {
          case 'www.padel-x.fr/':
            return http.Response('<a href="/reservation">Réserver</a>', 200, headers: {'content-type': 'text/html'});
          case 'www.padel-x.fr/reservation':
            return http.Response('<a href="https://playtomic.io/padel-x/$_id">Réserver sur Playtomic</a>', 200);
          case 'smash.fr/':
            return http.Response('<p>Bienvenue</p>', 200);
        }
        return http.Response('', 404);
      });
      final clubs = [
        _club('c1', 'Padel X', 'https://www.padel-x.fr/', 50.63, 3.06),
        _club('c2', 'Le Smash', 'smash.fr', 50.70, 3.21),
        _club('c3', 'Club direct', 'https://playtomic.io/club-direct/$_id', 50.65, 3.10),
        _club('c4', 'Sans site', '', 50.66, 3.11),
      ];
      final found = <String, BookingProvider>{};
      final end = await http.runWithClient(
        () => ClubSiteScan.run(clubs, onFound: (id, p) => found[id] = p, nearLat: 50.63, nearLng: 3.06),
        () => client,
      );
      expect(end, SiteScanEnd.done);
      expect(found, {'c1': BookingProvider.playtomic, 'c3': BookingProvider.playtomic});
      expect((await ClubLinks.instance.get('c1'))?.slug, 'padel-x');
      expect(asked.any((u) => u.host.contains('playtomic')), isFalse);
      expect(asked.map((u) => u.host).toSet(), {'www.padel-x.fr', 'smash.fr'});

      asked.clear();
      await http.runWithClient(() => ClubSiteScan.run(clubs, onFound: (_, __) {}), () => client);
      expect(asked, isEmpty); // déjà reliés, ou site lu sans lien ce mois-ci
    });

    test('site en panne : rien n\'est noté, on réessaiera ; page introuvable : notée', () async {
      final client = MockClient((req) async => http.Response('', req.url.host == 'padel-y.fr' ? 503 : 404));
      final clubs = [_club('d1', 'Padel Y', 'https://padel-y.fr', 50.6, 3.0), _club('d2', 'Padel Z', 'padel-z.fr', 50.6, 3.0)];
      await http.runWithClient(() => ClubSiteScan.run(clubs, onFound: (_, __) {}), () => client);
      expect(await ClubLinks.instance.siteToCheck('d1'), isTrue);
      expect(await ClubLinks.instance.siteToCheck('d2'), isFalse);
    });
  });
}
