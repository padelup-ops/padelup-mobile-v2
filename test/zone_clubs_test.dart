import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';

void main() {
  test('lit le fichier compact des clubs de la zone', () {
    final raw = File('assets/data/clubs-zone.json').readAsStringSync();
    final clubs = ZoneClubService.parseCompact(raw);
    expect(clubs.length, greaterThan(5000));
    final named = clubs.firstWhere((c) => c.name.isNotEmpty);
    expect(named.id, startsWith('osm:'));
    expect(ZoneClub.isZoneId(named.id), isTrue);
    expect(named.latitude, inInclusiveRange(20, 60));
    expect(clubs.any((c) => c.country == 'FR'), isTrue);
  });

  test('clubs proches de Lille, triés par distance, avec un club converti pour la carte', () {
    final raw = File('assets/data/clubs-zone.json').readAsStringSync();
    final service = ZoneClubService.instance;
    final clubs = ZoneClubService.parseCompact(raw);
    // Recherche manuelle (le service charge normalement le fichier depuis les ressources de l'app).
    final near = clubs
        .map((c) => (c, ZoneClubService.distanceKm(50.6292, 3.0573, c.latitude, c.longitude)))
        .where((x) => x.$2 <= 20)
        .toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    expect(near, isNotEmpty);
    expect(near.first.$2, lessThan(near.last.$2 + 0.0001));
    final model = near.first.$1.toClubModel(distanceKm: near.first.$2);
    expect(model.id, startsWith('osm:'));
    expect(model.isPartner, isFalse);
    expect(service.isLoaded, isFalse);
  });

  test('distance et monnaies attendues', () {
    expect(ZoneClubService.distanceKm(48.8566, 2.3522, 50.6292, 3.0573), closeTo(204, 3));
    const ch = ZoneClub(osmId: 'n/1', name: 'X', latitude: 46.2, longitude: 6.1, country: 'CH');
    expect(ch.expectedCurrencies, contains('CHF'));
    const fr = ZoneClub(osmId: 'n/2', name: 'Y', latitude: 50.6, longitude: 3.0, country: 'FR');
    expect(fr.expectedCurrencies, {'EUR'});
    expect(fr.expectedCurrencies.contains('ZAR'), isFalse);
  });
}
