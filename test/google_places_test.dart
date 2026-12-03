import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/club_links.dart';
import 'package:padel_up/features/zone/google_places.dart';
import 'package:padel_up/features/zone/google_thumb.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';

void main() {
  const json = {
    'id': 'ChIJpadel000001',
    'name': '4Padel Lille',
    'address': '1 Rue X, 59000 Lille, France',
    'short_address': '1 Rue X, Lille',
    'city': 'Lille',
    'postcode': '59000',
    'country': 'FR',
    'lat': 50.63,
    'lng': 3.06,
    'maps_url': 'https://maps.google.com/?cid=1',
    'website': 'https://playtomic.io/4padel-lille/0b7d8c5e-1234-4abc-9def-0123456789ab',
    'phone': '03 20 00 00 00',
    'rating': 4.6,
    'rating_count': 213,
    'open_now': true,
    'hours': ['lundi: 08:00–23:00'],
    'photos': [
      {
        'name': 'places/ChIJpadel000001/photos/AbCd',
        'width': 1200,
        'height': 800,
        'attributions': [
          {'name': 'Marie', 'uri': 'https://maps.google.com/maps/contrib/1'}
        ]
      }
    ],
    'booking': {'provider': 'playtomic', 'url': 'https://playtomic.io/4padel-lille/0b7d8c5e-1234-4abc-9def-0123456789ab'},
  };

  test('fiche Google lue depuis le serveur, puis club de la carte (en mémoire seulement)', () {
    final p = GooglePlace.fromJson(json)!;
    expect((p.name, p.rating, p.ratingCount, p.openNow, p.bookingProvider), ('4Padel Lille', 4.6, 213, true, 'playtomic'));
    expect(p.photos.single.authors.single.name, 'Marie');
    final z = p.toZoneClub();
    expect((z.id, z.fromGoogle, z.googlePlaceId, z.street, z.city, z.country),
        ('osm:google/ChIJpadel000001', true, 'ChIJpadel000001', '1 Rue X', 'Lille', 'FR'));
    expect(z.replaceableByOsm, isTrue);
    expect(z.sourceNotice, contains('Google Maps'));
    expect(GooglePlace.fromJson({'id': 'x'}), isNull);
    expect(GooglePlace.fromJson('nope'), isNull);
  });

  test('serveur sans Google (pas de clé, limite du jour, route absente) : la partie Google est masquée', () {
    expect(GooglePlaces.offFor(503, {'code': 'not_configured'}), isTrue);
    expect(GooglePlaces.offFor(404, null), isTrue); // page 404 : serveur pas à jour
    expect(GooglePlaces.offFor(404, {'error': 'Club introuvable sur Google Maps'}), isFalse);
    expect(GooglePlaces.offFor(200, {}), isFalse);
    expect(GooglePlaces.offFor(502, {'error': 'x'}), isFalse);
  });

  test('clubs Google ajoutés à la carte sans doublon', () {
    final service = ZoneClubService.instance;
    const near = ZoneClub(osmId: 'google/ChIJnear00001', name: 'Autre nom', latitude: 0.0005, longitude: 0.0005);
    const sameName = ZoneClub(osmId: 'google/ChIJsame00001', name: 'Padel Club', latitude: 0.006, longitude: 0.0);
    const fresh = ZoneClub(osmId: 'google/ChIJfresh0001', name: 'Nouveau Padel', latitude: 0.05, longitude: 0.05);
    expect(service.addFound(const [ZoneClub(osmId: 'way/1', name: 'Padel Club', latitude: 0, longitude: 0)]), 1);
    expect(service.addFound(const [near, sameName, fresh, fresh]), 1);
    expect(service.byId(fresh.id), isNotNull);
    expect(service.byId(near.id), isNull);
  });

  test('lien de réservation lu dans le site du club', () {
    final a = ClubLinks.fromWebsite('https://www.anybuddyapp.com/fr/club/padel-horizon-lomme?x=1')!;
    expect((a.provider, a.key), (BookingProvider.anybuddy, 'padel-horizon-lomme'));
    final p = ClubLinks.fromWebsite('https://playtomic.io/4padel-lille/0b7d8c5e-1234-4abc-9def-0123456789ab')!;
    expect((p.provider, p.key, p.slug), (BookingProvider.playtomic, '0b7d8c5e-1234-4abc-9def-0123456789ab', '4padel-lille'));
    expect(ClubLinks.fromWebsite('https://playtomic.com/clubs/4padel-lille'), isNull); // identifiant manquant
    expect(ClubLinks.fromWebsite('https://www.4padel.fr'), isNull);
    expect(ClubLinks.fromWebsite(''), isNull);
  });

  test('pas de match dans un club que seul Google connaît', () {
    const g = ZoneClub(osmId: 'google/ChIJx0000001', name: 'X', latitude: 1, longitude: 1);
    expect(g.fromGoogle, isTrue);
    expect(const ZoneClub(osmId: 'way/2', name: 'Y', latitude: 1, longitude: 1).fromGoogle, isFalse);
  });

  test('club Google dont le nom ne parle pas de padel : « padel à confirmer »', () {
    for (final n in ['Padel Station', '4PADEL Annemasse', 'Tennis Padel Crans VD', 'Club de pádel', 'Paddle Club']) {
      expect(ZoneClub.namesPadel(n), isTrue, reason: n);
    }
    for (final n in ['Tennis Club de Gex', 'Pickleball Pays de Gex', 'Le Shaft']) {
      expect(ZoneClub.namesPadel(n), isFalse, reason: n);
    }
    const tennis = ZoneClub(osmId: 'google/ChIJx0000002', name: 'Tennis Club de Gex', latitude: 46.3, longitude: 6.05);
    expect(tennis.padelUnconfirmed, isTrue);
    expect(tennis.sourceNotice, contains('pas confirmé'));
    const osm = ZoneClub(osmId: 'way/3', name: 'Tennis Club de Gex', latitude: 46.3, longitude: 6.05);
    expect(osm.padelUnconfirmed, isFalse); // OpenStreetMap : terrains de padel cartographiés
  });

  test('vignette Google des cartes de club : le club tel que le client Google le cherche', () {
    const osm = ZoneClub(osmId: 'way/42', name: 'Padel Arena', latitude: 46.24, longitude: 6.02);
    final fromOsm = GoogleThumb.zoneOf(osm.toClubModel())!;
    expect((fromOsm.id, fromOsm.name, fromOsm.latitude), ('osm:way/42', 'Padel Arena', 46.24));
    const google = ZoneClub(osmId: 'google/ChIJabcdefghij', name: 'Padel Club', latitude: 46.2, longitude: 6.1);
    // Club trouvé par Google : son identifiant de lieu est repris, pas de nouvelle recherche.
    expect(GoogleThumb.zoneOf(google.toClubModel())!.googlePlaceId, 'ChIJabcdefghij');
    // Sans position : rien n'est demandé.
    const nowhere = ZoneClub(osmId: 'way/1', name: 'X', latitude: 0, longitude: 0);
    expect(GoogleThumb.zoneOf(nowhere.toClubModel()), isNull);
  });
}
