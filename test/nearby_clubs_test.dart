import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/zone/nearby_clubs.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/shared/models/club_model.dart';

ClubModel server(int id, String name, double lat, double lng) => ClubModel.fromJson({
      'id': id,
      'name': name,
      'latitude': '$lat',
      'longitude': '$lng',
      'currency': 'EUR',
    });

void main() {
  test('recherche d\'un lieu : le nom ou le code postal de la ville, pas un nom de club', () {
    expect(NearbyClubs.placeMatches('lille', ['Lille', null, 'Nord', '59000']), isTrue);
    expect(NearbyClubs.placeMatches('59000', ['Lille', null, 'Nord', '59000']), isTrue);
    expect(NearbyClubs.placeMatches("villeneuve d'ascq", ["Villeneuve-d'Ascq"]), isTrue);
    expect(NearbyClubs.placeMatches('villeneuve', ["Villeneuve-d'Ascq"]), isTrue);
    expect(NearbyClubs.placeMatches('padel shot', ['Lille', '59000']), isFalse);
    expect(NearbyClubs.placeMatches('li', ['Lille']), isFalse);
    expect(NearbyClubs.fold('  Marcq-en-Barœul '), 'marcq-en-baroeul');
  });

  test('tri : par distance au lieu cherché, distance affichée depuis le joueur', () {
    const lille = (lat: 50.6292, lng: 3.0573);
    const paris = (lat: 48.8566, lng: 2.3522);
    final lomme = server(1, 'Padel Horizon Lomme', 50.6436, 2.9876);
    final bondues = server(2, 'PadelBreak Bondues', 50.7034, 3.0950);
    final croix = server(3, 'Caramel Padel Croix', 50.6782, 3.1500);
    final sorted = NearbyClubs.sortByDistance([bondues, croix, lomme], me: paris, from: lille);
    expect(sorted.map((c) => c.id), ['1', '3', '2']);
    expect(sorted.first.distance, greaterThan(190)); // depuis Paris
    // Sans lieu cherché : par distance au joueur ; sans position : par nom.
    expect(NearbyClubs.sortByDistance([bondues, lomme], me: lille).first.id, '1');
    expect(NearbyClubs.sortByDistance([lomme, croix]).map((c) => c.name).first, 'Caramel Padel Croix');
  });

  test('club du serveur : utilisé tel quel pour le match', () async {
    final c = server(9, 'Club', 50.6, 3.0);
    expect(identical(await NearbyClubs.forMatch(c), c), isTrue);
    expect(ZoneClub.isZoneId(c.id), isFalse);
  });

  test('recensement des équipements sportifs : source affichée, fusion avec un club OpenStreetMap', () {
    const res = ZoneClub(osmId: 'res/I595080012', name: 'Footsal Roncq', latitude: 50.75, longitude: 3.12, courts: 2, city: 'Roncq');
    const osm = ZoneClub(osmId: 'way/42', name: '', latitude: 50.7502, longitude: 3.1201, courts: 1);
    expect(res.fromRecensement, isTrue);
    expect(res.id, 'osm:res/I595080012');
    expect(res.sourceNotice, contains('Recensement des équipements sportifs'));
    expect(osm.fromRecensement, isFalse);
    expect(osm.sourceNotice, contains('OpenStreetMap'));
    final merged = res.mergedWith(osm, takeId: true);
    expect((merged.osmId, merged.name, merged.city, merged.courts), ('way/42', 'Footsal Roncq', 'Roncq', 2));
    expect(res.mergedWith(osm).osmId, 'res/I595080012');
    final compact = ZoneClubService.parseCompact(
        '{"fields":["id","name","lat","lon","courts","city"],"clubs":[["res/I595080012","Footsal Roncq",50.75,3.12,2,"Roncq"]]}');
    expect(compact.single.fromRecensement, isTrue);
  });

  test('répertoire Sirene : source affichée, remplacé par le club OpenStreetMap du même lieu', () {
    const sirene = ZoneClub(osmId: 'sirene/91161385900022', name: 'Padel Campus Arena', latitude: 50.4776, longitude: 2.9292,
        city: 'Carvin', street: '795 Route de Lens');
    const osm = ZoneClub(osmId: 'way/43', name: '', latitude: 50.4778, longitude: 2.9290, courts: 6);
    expect((sirene.fromSirene, sirene.fromOpenDataFr, sirene.fromRecensement), (true, true, false));
    expect(sirene.id, 'osm:sirene/91161385900022');
    expect(sirene.sourceNotice, contains('répertoire Sirene'));
    expect(osm.fromOpenDataFr, isFalse);
    final merged = sirene.mergedWith(osm, takeId: true);
    expect((merged.osmId, merged.name, merged.street, merged.courts), ('way/43', 'Padel Campus Arena', '795 Route de Lens', 6));
  });
}
