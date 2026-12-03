import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_up/features/autobook/assisted_booking_screen.dart';
import 'package:padel_up/features/autobook/auto_rule.dart';
import 'package:padel_up/features/booking/anybuddy_api.dart';
import 'package:padel_up/features/booking/booking_info.dart';
import 'package:padel_up/features/booking/booking_models.dart';
import 'package:padel_up/features/booking/club_links.dart';
import 'package:padel_up/features/booking/club_platforms.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('règle de réservation assistée : gardée telle quelle, rappels et message pour le club', () {
    final r = AutoRule(
      id: '1',
      clubId: 'osm:way/1',
      clubName: 'Tennis Club de Gex',
      provider: null,
      clubKey: '',
      pageSlug: '',
      contactUrl: 'https://tc-gex.doinsport.club',
      contactPhone: '04 50 00 00 00',
      weekdays: {4},
      timeFrom: 18 * 60,
      timeTo: 21 * 60 + 30,
      releaseDays: 2,
      releaseMinutes: 10 * 60,
    );
    expect(r.assisted, isTrue);
    final back = AutoRule.fromJson(r.toJson())!;
    expect((back.assisted, back.contactUrl, back.contactPhone), (true, 'https://tc-gex.doinsport.club', '04 50 00 00 00'));
    // Une règle Playtomic reste une règle Playtomic ; un nom de plateforme inconnu est refusé.
    final pt = AutoRule(id: '2', clubId: 'c', clubName: 'X', provider: BookingProvider.playtomic, clubKey: 'k', pageSlug: 's');
    expect(AutoRule.fromJson(pt.toJson())!.provider, BookingProvider.playtomic);
    expect(AutoRule.fromJson({...pt.toJson(), 'provider': 'autre'}), isNull);
    // Rappel J-2 à 10:00 pour le prochain jeudi.
    final next = r.upcomingReleases(now: DateTime(2026, 12, 7, 12), limit: 1).first; // lundi 7 décembre
    expect((next.day, next.release), (DateTime(2026, 12, 10), DateTime(2026, 12, 8, 10)));
    expect(
      r.requestMessage(DateTime(2026, 12, 10)),
      'Bonjour, je souhaiterais réserver un terrain de padel le jeudi 10 décembre, entre 18h00 et 21h30 (90 min), '
      'pour 4 joueurs. Est-ce possible ? Merci !',
    );
  });

  test('messages préparés : WhatsApp, SMS, e-mail', () {
    expect(AssistedBookingScreen.whatsappNumber('04 50 12 34 56'), '33450123456');
    expect(AssistedBookingScreen.whatsappNumber('+41 22 123 45 67'), '41221234567');
    expect(AssistedBookingScreen.whatsappNumber('0041 22 123 45 67'), '41221234567');
    expect(AssistedBookingScreen.smsUri('04 50 12 34 56', 'Bonjour & merci').toString(), 'sms:0450123456?body=Bonjour%20%26%20merci');
    expect(AssistedBookingScreen.mailUri('club@example.com', 'Padel', 'a b').toString(), 'mailto:club@example.com?subject=Padel&body=a%20b');
  });

  test('« Comment réserver ici ? » : réponses du serveur', () {
    final pt = BookingInfo.fromJson({
      'method': 'playtomic',
      'url': 'https://playtomic.io/padel-gex/0b7d8c5e-1234-4abc-9def-0123456789ab',
      'votes': 3,
      'release_days': 7,
      'release_minutes': 0,
    })!;
    expect((pt.provider, pt.link!.key), (BookingProvider.playtomic, '0b7d8c5e-1234-4abc-9def-0123456789ab'));
    expect((pt.title, pt.votesLabel, pt.releaseLabel), ('Sur Playtomic', 'Indiqué par 3 joueurs', 'Réservations ouvertes J-7 à 00:00'));
    final site = BookingInfo.fromJson({'method': 'site', 'url': 'https://x.doinsport.club', 'system': 'Doinsport'})!;
    expect((site.title, site.link, site.votesLabel), ('Sur Doinsport', null, 'Indiqué par un joueur'));
    expect(BookingInfo.fromJson({'method': 'fax'}), isNull);
  });

  test('onglets Playtomic / Anybuddy : plateforme d\'un club sans appel réseau', () {
    const link = ClubLink(BookingProvider.playtomic, 'id', 'slug');
    expect(ClubPlatforms.providerOf(known: link), BookingProvider.playtomic);
    expect(ClubPlatforms.providerOf(websites: ['', 'https://www.anybuddyapp.com/fr/club/padel-gex']), BookingProvider.anybuddy);
    expect(ClubPlatforms.providerOf(websites: ['https://padel-gex.fr'], anybuddySlug: () => 'padel-gex'), BookingProvider.anybuddy);
    expect(ClubPlatforms.providerOf(websites: ['https://padel-gex.fr'], anybuddySlug: () => null), isNull);
    // L'index des slugs donne le même résultat que la recherche simple.
    final slugs = ['tennis-club-lyon', 'padel-horizon-lomme', 'urban-padel-lille-lesquin', 'padel-horizon-marseille'];
    final index = SlugIndex(slugs);
    for (final (name, city) in [('Padel Horizon', 'Lomme'), ('UrbanPadel Lesquin', 'Lesquin'), ('Inconnu', 'Paris')]) {
      expect(AnybuddyApi.matchIndexed(index, name, city), AnybuddyApi.matchIn(slugs, name, city), reason: name);
    }
    expect(AnybuddyApi.matchIndexed(index, 'Padel Horizon', 'Lomme'), 'padel-horizon-lomme');
  });
}
