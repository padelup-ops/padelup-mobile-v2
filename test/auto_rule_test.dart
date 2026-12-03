import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/autobook/auto_rule.dart';
import 'package:padel_up/features/booking/booking_models.dart';

void main() {
  BookingSlot slotAt(DateTime local, {int duration = 90, double price = 36}) => BookingSlot(
        provider: BookingProvider.anybuddy,
        clubKey: 'padelbreak-bondues',
        resourceId: 's1',
        courtName: '2 terrains',
        start: local,
        duration: duration,
        price: price,
      );

  test('une règle garde les créneaux de ses jours, de son moment et de sa durée', () {
    final r = AutoRule(
      id: '1',
      clubId: 'osm:way/1',
      clubName: 'PadelBreak',
      provider: BookingProvider.anybuddy,
      clubKey: 'padelbreak-bondues',
      pageSlug: 'padelbreak-bondues',
      weekdays: {DateTime.now().add(const Duration(days: 3)).weekday},
      timeFrom: 18 * 60,
      timeTo: 21 * 60 + 30,
      durations: [90],
      maxPrice: 50,
    );
    final d = DateTime.now().add(const Duration(days: 3));
    final evening = DateTime(d.year, d.month, d.day, 19, 30);
    expect(r.matches(slotAt(evening)), isTrue);
    expect(r.matches(slotAt(evening, duration: 60)), isFalse);
    expect(r.matches(slotAt(evening, price: 80)), isFalse);
    expect(r.matches(slotAt(DateTime(d.year, d.month, d.day, 10))), isFalse);
    expect(r.matches(slotAt(evening.add(const Duration(days: 1)))), isFalse);
    r.bookedDays.add(AutoRule.dayKey(evening));
    expect(r.matches(slotAt(evening)), isFalse);
  });

  test('enregistrement et relecture', () {
    final r = AutoRule(
      id: '2',
      clubId: 'osm:node/9',
      clubName: 'Club',
      provider: BookingProvider.playtomic,
      clubKey: 'tenant',
      pageSlug: 'club-slug',
      weekdays: {6, 7},
      maxBookings: 0,
    );
    final back = AutoRule.fromJson(r.toJson())!;
    expect(back.weekdays, {6, 7});
    expect(back.provider, BookingProvider.playtomic);
    expect(back.daysLabel, 'le week-end');
    expect(back.isExhausted, isFalse);
    expect(PlayMoment.evening.range, (18 * 60, 21 * 60 + 30));
  });
}
