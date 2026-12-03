import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/booking/anybuddy_api.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/playtomic_api.dart';

void main() {
  group('Playtomic', () {
    test('disponibilités : heures UTC, terrains numérotés, prix', () {
      final day = DateTime(2026, 12, 4);
      final json = [
        {
          'resource_id': 'b-court',
          'start_date': '2026-12-04',
          'slots': [
            {'start_time': '18:30:00', 'duration': 90, 'price': '45 EUR'},
            {'start_time': '18:30:00', 'duration': 60, 'price': '30 EUR'},
          ],
        },
        {
          'resource_id': 'a-court',
          'start_date': '2026-12-04',
          'slots': [
            {'start_time': '08:00:00', 'duration': 60, 'price': '24,50 €'},
          ],
        },
      ];
      final slots = PlaytomicApi.parseAvailability(json, 'tenant-1', '2026-12-04');
      expect(slots.length, 3);
      expect(slots.first.start.isUtc, isTrue);
      expect(slots.first.courtName, 'Terrain 1'); // a-court, ordre stable
      expect(slots.first.price, 24.5);
      expect(slots.first.priceLabel, '24,50 €');
      final evening = slots.where((s) => s.duration == 90).single;
      expect(evening.start, DateTime.utc(2026, 12, 4, 18, 30));
      expect(evening.courtName, 'Terrain 2');
      expect(day.day, 4);
    });

    test('lien de paiement direct (créneau exact)', () {
      final s = BookingSlot(
        provider: BookingProvider.playtomic,
        clubKey: 'tenant-1',
        resourceId: 'court-9',
        courtName: 'Terrain 1',
        start: DateTime.utc(2026, 12, 4, 18, 30),
        duration: 90,
      );
      final url = Uri.parse(PlaytomicApi.paymentUrl(s));
      expect(url.host, 'app.playtomic.com');
      expect(url.path, '/payments');
      expect(url.queryParameters['start'], '2026-12-04T18:30:00.000Z');
      expect(url.queryParameters['duration'], '90');
      expect(url.queryParameters['resource_id'], 'court-9');
    });

    test('recherche : clubs dans une réponse RSC échappée', () {
      const payload = r'1:["$","div",null,{"data":"{\"clubs\":[{\"id\":\"2ea46d91-f7ed-4e4a-aa5c-392ee5995ad9\",\"name\":\"PadelBreak Bondues\",\"slug\":\"padelbreak-bondues\",\"address\":{\"country_code\":\"fr\",\"street\":\"1 rue\",\"postal_code\":\"59910\"}}]}"}]';
      final clubs = PlaytomicApi.parseClubs(payload);
      expect(clubs.length, 1);
      expect(clubs.first.slug, 'padelbreak-bondues');
      expect(clubs.first.countryCode, 'FR');
    });
  });

  group('Anybuddy', () {
    test('disponibilités : une ligne par heure et par durée, meilleur prix, service le moins cher', () {
      const body = '{"data":[{"startDateTime":"2026-12-01T19:30","services":['
          '{"id":"s1","duration":90,"price":5400},{"id":"s2","duration":90,"price":5000,"discountPrice":4800},'
          '{"id":"s3","duration":60,"price":3600}]}]}';
      final slots = AnybuddyApi.parse(body, 'padelbreak-bondues');
      expect(slots.length, 2);
      final ninety = slots.firstWhere((s) => s.duration == 90);
      expect(ninety.price, 48);
      expect(ninety.resourceId, 's2');
      expect(ninety.courtName, '2 terrains');
      expect(ninety.localTime, '19:30');
      final link = Uri.parse(AnybuddyApi.bookingUrl(ninety));
      expect(link.path, '/fr/club/padelbreak-bondues');
      expect(link.queryParameters['serviceId'], 's2');
      expect(link.queryParameters['time'], '19:30');
      expect(link.queryParameters['duration'], '90');
    });

    test('club reconnu par son nom (et pas un voisin)', () {
      const slugs = ['padelshot-lille', 'padelbreak-bondues', 'urban-padel-lille', 'padel-club-bondues'];
      expect(AnybuddyApi.matchIn(slugs, 'PadelBreak', 'Bondues'), 'padelbreak-bondues');
      expect(AnybuddyApi.matchIn(slugs, 'Inconnu Total', 'Lille'), isNull);
    });
  });

  test('noms de clubs : comparaison stricte', () {
    expect(ClubNames.similar('PadelBreak Lille Bondues', 'PadelBreak'), isTrue);
    expect(ClubNames.similar('PadelBreak Lille Bondues', 'PadelShot Lille'), isFalse);
    expect(ClubNames.similar('Padel Shot', 'PadelShot Lille'), isTrue);
    expect(formatMoney(36, 'EUR'), '36 €');
    expect(formatMoney(40, 'CHF'), '40 CHF');
  });
}
