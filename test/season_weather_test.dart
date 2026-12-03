import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/season/seasons.dart';
import 'package:padel_up/features/weather/play_weather.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/features/zone/zone_match.dart';

WeatherHour hour(int h, {double temp = 20, int rain = 0, double wind = 5, int code = 0}) =>
    WeatherHour(time: DateTime(2026, 6, 1, h), temperature: temp, rainChance: rain, wind: wind, code: code);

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

    test('lecture de la réponse Open-Meteo (heures passées ignorées)', () {
      final body = jsonEncode({
        'hourly': {
          'time': ['2026-06-01T10:00', '2026-06-01T11:00', '2026-06-01T12:00', '2026-06-01T13:00'],
          'temperature_2m': [18.2, 19.5, null, 22.0],
          'precipitation_probability': [0, 10, 20, 30],
          'wind_speed_10m': [4.0, 6.5, 8.0, 25.0],
          'weather_code': [0, 1, 61, 95],
        },
      });
      final hours = PlayWeather.parse(body, now: DateTime.utc(2026, 6, 1, 11, 30));
      expect(hours.length, 3);
      expect(hours.first.time, DateTime.utc(2026, 6, 1, 11).toLocal());
      expect(hours.first.temperature, 19.5);
      expect(hours[1].temperature, 0);
      expect(hours[2].rainChance, 30);
      expect(hours[2].wind, 25.0);
      expect(PlayWeather.parse('{}'), isEmpty);
    });
  });

  test('match dans un club OpenStreetMap : ce qui part au serveur', () {
    const club = ZoneClub(osmId: 'way/1055573160', name: 'Padel Viladomat', latitude: 42.5, longitude: 1.53, city: 'Andorra la Vella', phone: '+376800805');
    expect(ZoneMatch.endpoint, '/clubs/from-osm/');
    expect(ZoneMatch.body(club), {
      'osm_id': 'way/1055573160',
      'name': 'Padel Viladomat',
      'latitude': 42.5,
      'longitude': 1.53,
      'city': 'Andorra la Vella',
    });
  });
}
