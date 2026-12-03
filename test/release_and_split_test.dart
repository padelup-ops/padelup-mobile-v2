import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/autobook/auto_engine.dart';
import 'package:padel_up/features/autobook/auto_rule.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/session_keeper.dart';
import 'package:padel_up/features/update/update_checker.dart';

AutoRule rule({Set<int>? days, int? releaseDays, int? releaseMinutes, List<String>? booked}) => AutoRule(
      id: 'r1',
      clubId: 'osm:1',
      clubName: 'Club test',
      provider: BookingProvider.playtomic,
      clubKey: 'tenant',
      pageSlug: 'club-test',
      weekdays: days,
      releaseDays: releaseDays,
      releaseMinutes: releaseMinutes,
      bookedDays: booked,
    );

void main() {
  group('Ouverture des réservations', () {
    test('sans heure d\'ouverture : aucune alarme', () {
      expect(rule().upcomingReleases(), isEmpty);
      expect(rule().hasRelease, isFalse);
    });

    test('J-7 à minuit le mardi : l\'ouverture passée (mardi 1er) est sautée, les suivantes dans l\'ordre', () {
      final now = DateTime(2026, 12, 2, 10);
      final r = rule(days: {2}, releaseDays: 7, releaseMinutes: 0);
      final next = r.upcomingReleases(now: now, limit: 3);
      expect(next.every((n) => n.release.isAfter(now.subtract(const Duration(minutes: 1)))), isTrue);
      expect(next.map((n) => n.day).toList(), [DateTime(2026, 12, 15), DateTime(2026, 12, 22), DateTime(2026, 12, 29)]);
      expect(next.first.release, DateTime(2026, 12, 8));
    });

    test('jour déjà réservé : pas d\'alarme pour lui', () {
      final now = DateTime(2026, 12, 2, 10);
      final r = rule(days: {2}, releaseDays: 7, releaseMinutes: 8 * 60, booked: ['2026-12-15']);
      expect(r.upcomingReleases(now: now, limit: 1).first.day, DateTime(2026, 12, 22));
      expect(r.releaseLabel, 'J-7 à 08:00');
    });

    test('l\'heure d\'ouverture survit à l\'enregistrement', () {
      final r = AutoRule.fromJson(rule(days: {6, 7}, releaseDays: 14, releaseMinutes: 9 * 60 + 30).toJson())!;
      expect(r.releaseDays, 14);
      expect(r.releaseMinutes, 570);
      expect(AutoRule.fromJson(rule().toJson())!.hasRelease, isFalse);
    });
  });

  group('Partage des frais', () {
    test('part arrondie au centime supérieur', () {
      expect(shareOf(36, 4), 9);
      expect(shareOf(50, 3), 16.67);
      expect(shareOf(54, 4), 13.5);
    });

    test('montants saisis', () {
      expect(parseAmount('36'), 36);
      expect(parseAmount('36,50 €'), 36.5);
      expect(parseAmount(''), isNull);
      expect(parseAmount('0'), isNull);
    });

    test('libellé de la partie', () {
      final m = BookedMatch(clubName: 'C', start: DateTime(2026, 12, 3, 19), duration: 90, price: '36 €', provider: 'Anybuddy',
          amount: 36, players: 4);
      expect(m.splitLabel, '9 € chacun · 4 joueurs');
      expect(BookedMatch.fromJson(m.toJson())!.splitLabel, '9 € chacun · 4 joueurs');
    });
  });

  group('Connexion gardée', () {
    test('un jeton de session compte, la mesure d\'audience non', () {
      expect(SessionKeeper.looksLikeSession('access_token', 'abcdefghijklmnopqrstuvwxyz'), isTrue);
      expect(SessionKeeper.looksLikeSession('_ga', 'GA1.2.3456789.123456789'), isFalse);
      expect(SessionKeeper.looksLikeSession('x', 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0In0.c2lnbmF0dXJlLXRlc3Q'), isTrue);
      expect(SessionKeeper.looksLikeSession('csrf_token', 'abcdefghijklmnopqrstuvwxyz'), isFalse);
    });
  });

  group('Mises à jour', () {
    test('comparaison des versions', () {
      expect(UpdateChecker.isNewer('1.10', '1.9'), isTrue);
      expect(UpdateChecker.isNewer('1.0.1', '1.0'), isTrue);
      expect(UpdateChecker.isNewer('1.0', '1.0.0'), isFalse);
      expect(UpdateChecker.isNewer('2.0', '10.0'), isFalse);
    });
  });
}
