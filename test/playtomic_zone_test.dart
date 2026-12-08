import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/club_links.dart';
import 'package:padel_up/features/booking/playtomic_zone.dart';

void main() {
  const id = '1b2c3d4e-0000-4a4a-8b8b-0123456789ab';

  test('réponse JSON de la recherche : clubs avec identifiant, page et position', () {
    const payload = '{"data":[{"tenant_id":"$id","tenant_name":"Padel Break Lille","slug":"padel-break-lille",'
        '"address":{"street":"1 rue du Sport","postal_code":"59910","city":"Bondues","country_code":"FR",'
        '"coordinate":{"lat":50.70,"lon":3.09}}},'
        '{"resource_id":"x","name":"Pista 1"}]}';
    final clubs = PlaytomicParse.clubs(payload);
    expect(clubs, hasLength(1));
    final c = clubs.single;
    expect(c.id, id);
    expect(c.slug, 'padel-break-lille');
    expect(c.city, 'Bondues');
    expect(c.lat, 50.70);
    expect(c.lng, 3.09);
    final link = ClubLinks.fromWebsite(c.url)!;
    expect(link.provider, BookingProvider.playtomic);
    expect(link.key, id);
    expect(link.slug, 'padel-break-lille');
    expect(c.toZoneClub().fromPlaytomic, isTrue);
  });

  test('données de page échappées (Next.js) et forme « id / name »', () {
    const payload = r'self.__next_f.push([1,"{\"clubs\":[{\"id\":\"' + id + r'\",\"name\":\"Urban Padel\",'
        r'\"slug\":\"urban-padel-lille\",\"address\":{\"city\":\"Lille\",\"coordinate\":{\"lat\":50.6,\"lon\":3.0}}}]}"])';
    final clubs = PlaytomicParse.clubs(payload);
    expect(clubs.map((c) => c.slug), ['urban-padel-lille']);
    expect(clubs.single.located, isTrue);
  });

  test('liens de la page vers les clubs, sans identifiant : page du club seulement', () {
    final clubs = PlaytomicParse.links([
      {'h': 'https://playtomic.com/clubs/le-five-villeneuve?sport=PADEL', 't': 'Le Five Villeneuve\n4 km'},
      {'h': 'https://playtomic.com/clubs/le-five-villeneuve', 't': 'Le Five Villeneuve'},
      {'h': 'https://playtomic.com/search?q=lille', 't': 'Rechercher'},
    ]);
    expect(clubs, hasLength(1));
    final link = ClubLinks.fromWebsite(clubs.single.url)!;
    expect(link.pageOnly, isTrue);
    expect(link.slug, 'le-five-villeneuve');
  });

  test('club de la carte : même nom tout près, jamais un homonyme lointain', () {
    final candidates = [
      (id: 'osm:way/1', name: 'PadelBreak Lille Bondues', lat: 50.701, lng: 3.091, postcode: '59910'),
      (id: 'osm:way/2', name: 'Padel Break Roubaix', lat: 50.69, lng: 3.18, postcode: '59100'),
      (id: 'osm:way/3', name: 'Terrains de padel', lat: 50.6001, lng: 3.0001, postcode: ''),
    ];
    const near = PlaytomicClub(id: id, name: 'Padel Break Bondues', slug: 'pb', lat: 50.70, lng: 3.09);
    expect(PlaytomicMatch.find(near, candidates), 'osm:way/1');
    // À quelques mètres d'un club sans nom : c'est lui.
    const unnamed = PlaytomicClub(id: id, name: 'Urban Padel', slug: 'up', lat: 50.6, lng: 3.0);
    expect(PlaytomicMatch.find(unnamed, candidates), 'osm:way/3');
    // Loin de tout : aucun.
    const far = PlaytomicClub(id: id, name: 'Padel Break', slug: 'x', lat: 48.85, lng: 2.35);
    expect(PlaytomicMatch.find(far, candidates), isNull);
    // Sans position : seulement si un seul club porte ce nom.
    const noPos = PlaytomicClub(id: '', name: 'Padel Break', slug: 'y');
    expect(PlaytomicMatch.find(noPos, candidates), isNull);
    const noPos2 = PlaytomicClub(id: '', name: 'Padel Break Roubaix', slug: 'z', postalCode: '59100');
    expect(PlaytomicMatch.find(noPos2, candidates), 'osm:way/2');
  });

  test('cache : un club relu tel quel', () {
    const c = PlaytomicClub(id: id, name: 'A', slug: 'a', city: 'Lille', lat: 1, lng: 2);
    final back = PlaytomicClub.fromJson(c.toJson())!;
    expect(back.url, c.url);
    expect(back.lat, 1);
    expect(PlaytomicZone.placeKey('Villeneuve-d\'Ascq'), 'villeneuvedascq');
  });
}
