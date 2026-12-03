import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/season/seasons.dart';
import 'package:padel_up/features/weather/play_weather.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/features/zone/zone_match.dart';

WeatherHour hour(int h, {double temp = 20, int rain = 0, double wind = 5}) =>
    WeatherHour(time: DateTime(2026, 6, 1, h), temperature: temp, rainChance: rain, wind: wind);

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
      expect(SeasonPainter(season: Season.christmas, t: t, density: 0.6, reduceMotion: false).count, 16);
      expect(SeasonPainter(season: Season.christmas, t: t, density: 0.6, reduceMotion: true).count, 8);
    });
  });

  group('Météo de jeu', () {
    test('indice padel sur 100', () {
      expect(hour(18).playScore, 100);
      expect(hour(18, rain: 50).playScore, 55);
      expect(hour(18, wind: 30).playScore, 78);
      expect(hour(18, temp: 5).playScore, 80);
      expect(hour(18, temp: 35).playScore, 80);
      expect(hour(18, rain: 100, wind: 60).playScore, 0);
    });

    test('meilleure fenêtre : la plus longue suite à 70 ou plus', () {
      final hours = [
        hour(14, rain: 80),
        hour(15),
        hour(16, rain: 60),
        hour(17),
        hour(18),
        hour(19),
        hour(20, rain: 90),
      ];
      expect(PlayWeather.bestWindow(hours), 'Bon pour jouer dehors de 17h à 20h.');
      expect(PlayWeather.bestWindow([hour(9, rain: 90), hour(10)]), 'Bon pour jouer dehors vers 10h.');
      expect(PlayWeather.bestWindow([hour(9, rain: 90)]), isNull);
    });

    test('lecture de la réponse du serveur (MET Norway, heures passées ignorées)', () {
      final body = jsonDecode(jsonEncode({
        'source': {'name': 'MET Norway', 'license': 'CC BY 4.0'},
        'hours': [
          {'time': '2026-06-01T10:00:00Z', 'temperature': 18.2, 'wind': 14.4, 'rain_chance': 0, 'symbol': 'clearsky_day'},
          {'time': '2026-06-01T11:00:00Z', 'temperature': 19.5, 'wind': 18.0, 'rain_chance': 10, 'symbol': 'fair_day'},
          {'time': '2026-06-01T12:00:00Z', 'temperature': null, 'wind': 8, 'rain_chance': 62, 'symbol': 'lightrain'},
          {'time': '2026-06-01T13:00:00Z', 'temperature': 22, 'wind': 25.2, 'rain_chance': 130, 'symbol': 'rainandthunder'},
          'inattendu',
        ],
      })) as Map<String, dynamic>;
      final hours = PlayWeather.parse(body, now: DateTime.utc(2026, 6, 1, 11, 30));
      expect(hours.length, 3);
      expect(hours.first.time, DateTime.utc(2026, 6, 1, 11).toLocal());
      expect(hours.first.temperature, 19.5);
      expect(hours.first.wind, 18.0);
      expect(hours[1].temperature, 0);
      expect(hours[1].rainChance, 62);
      expect(hours[2].rainChance, 100);
      expect(PlayWeather.parse({}), isEmpty);
    });

    test('icônes selon le code de MET Norway', () {
      WeatherHour w(String s) => WeatherHour(time: DateTime(2026), temperature: 20, rainChance: 0, wind: 0, symbol: s);
      expect(w('clearsky_day').icon, Icons.wb_sunny_outlined);
      expect(w('partlycloudy_night').icon, Icons.wb_cloudy_outlined);
      expect(w('cloudy').icon, Icons.cloud_outlined);
      expect(w('lightrainshowers_day').icon, Icons.water_drop_outlined);
      expect(w('heavysleet').icon, Icons.ac_unit);
      expect(w('rainandthunder').icon, Icons.thunderstorm_outlined);
      expect(w('fog').icon, Icons.foggy);
    });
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
