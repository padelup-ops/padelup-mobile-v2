import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/season/seasons.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/features/zone/zone_match.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Saisons', () {
    test('dates du calendrier, comme dans Neo', () {
      expect(Season.current(DateTime(2026, 12, 31)), Season.newYear);
      expect(Season.current(DateTime(2027, 1, 2)), Season.newYear);
      expect(Season.current(DateTime(2026, 12, 3)), Season.christmas);
      expect(Season.current(DateTime(2026, 10, 25)), Season.halloween);
      expect(Season.current(DateTime(2026, 10, 24)), Season.autumn);
      expect(Season.current(DateTime(2026, 9, 22)), Season.autumn);
      expect(Season.current(DateTime(2026, 11, 30)), Season.autumn);
      expect(Season.current(DateTime(2027, 3, 19)), Season.winter);
      expect(Season.current(DateTime(2027, 3, 20)), Season.spring);
      expect(Season.current(DateTime(2027, 6, 20)), Season.spring);
      expect(Season.current(DateTime(2027, 6, 21)), Season.summer);
      expect(Season.current(DateTime(2027, 9, 21)), Season.summer);
    });

    test('réglage : selon la date, aucune, ou saison imposée', () {
      final d = DateTime(2026, 7, 14);
      expect(SeasonSetting.resolve(SeasonSetting.auto, d), Season.summer);
      expect(SeasonSetting.resolve(SeasonSetting.off, d), isNull);
      expect(SeasonSetting.resolve('christmas', d), Season.christmas);
      expect(SeasonSetting.resolve('inconnu', d), Season.summer);
      expect(SeasonSetting.labelFor('autumn'), 'Automne');
      expect(SeasonSetting.labelFor(SeasonSetting.off), 'Aucune');
    });

    test('moins de particules quand les animations sont réduites', () {
      final t = ValueNotifier<double>(0);
      expect(SeasonPainter(season: Season.christmas, t: t, density: 0.6, reduceMotion: false).count, 22);
      expect(SeasonPainter(season: Season.christmas, t: t, density: 0.6, reduceMotion: true).count, 12);
    });

    test('Noël : tout décembre sauf le 31, ou imposé dans le profil', () {
      expect(isChristmasShown(SeasonSetting.auto, DateTime(2026, 12, 3)), isTrue);
      expect(isChristmasShown(SeasonSetting.auto, DateTime(2026, 12, 31)), isFalse);
      expect(isChristmasShown(SeasonSetting.auto, DateTime(2026, 11, 30)), isFalse);
      expect(isChristmasShown('christmas', DateTime(2026, 7, 14)), isTrue);
      expect(isChristmasShown(SeasonSetting.off, DateTime(2026, 12, 24)), isFalse);
    });

    test('guirlande : festons sur toute la largeur, ampoules sous le fil', () {
      const phone = Size(390, SeasonGarland.height);
      expect(GarlandPainter.swags(390), 3);
      expect(GarlandPainter.swags(1024), 9);
      final bulbs = GarlandPainter.bulbs(phone);
      expect(bulbs.length, 15);
      for (final b in bulbs) {
        expect(b.dx, inInclusiveRange(0, phone.width));
        // Ampoule (20 points sous son accroche) entière dans la hauteur de la guirlande.
        expect(b.dy + 20, lessThanOrEqualTo(SeasonGarland.height));
      }
      // Le fil pend : l'ampoule du milieu d'un feston est plus bas que celle du bord.
      expect(bulbs[2].dy, greaterThan(bulbs[0].dy));
    });
  });

  testWidgets('Noël : guirlande et bonnet affichés, rien quand l\'ambiance est coupée', (tester) async {
    SharedPreferences.setMockInitialValues({'season_mode': 'christmas'});
    SeasonSetting.mode.value = 'christmas';
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Column(children: [SeasonGarland(), SantaHat()])),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.getSize(find.byType(SeasonGarland)).height, SeasonGarland.height);
    SeasonSetting.mode.value = SeasonSetting.off;
    await tester.pump();
    expect(tester.getSize(find.byType(SeasonGarland)).height, 0);
    expect(tester.getSize(find.byType(SantaHat)), Size.zero);
  });

  test('match dans un club OpenStreetMap : ce qui part au serveur', () {
    const club = ZoneClub(osmId: 'way/1055573160', name: 'Padel Viladomat', latitude: 42.5, longitude: 1.53, city: 'Andorra la Vella', phone: '+376800805');
    expect(ZoneMatch.endpoint, '/clubs/from-osm/');
    // Route absente (serveur pas encore à jour) : bouton masqué. 401 / 405 : la route existe.
    expect(ZoneMatch.supportsRoute(404), isFalse);
    expect(ZoneMatch.supportsRoute(401), isTrue);
    expect(ZoneMatch.supportsRoute(405), isTrue);
    expect(ZoneMatch.body(club), {
      'osm_id': 'way/1055573160',
      'name': 'Padel Viladomat',
      'latitude': 42.5,
      'longitude': 1.53,
      'city': 'Andorra la Vella',
    });
  });
}
