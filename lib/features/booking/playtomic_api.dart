import 'dart:convert';

import 'package:http/http.dart' as http;

import 'booking_models.dart';
import 'page_fetcher.dart';

/// Playtomic par son site web (playtomic.com) : leur API mobile est réservée à leur propre app.
/// - disponibilités : playtomic.com/api/clubs/availability (heures en UTC) ;
/// - paiement d'un créneau précis : app.playtomic.com/payments (le joueur valide lui-même).
/// Recherche des clubs d'une zone : page de recherche du site lue dans un navigateur invisible, voir PlaytomicZone.
/// Un club est aussi relié par son site, par les joueurs ou par l'équipe PadelUp (voir ClubLinks).
class PlaytomicApi {
  static const site = 'https://playtomic.com';

  static Map<String, String> _headers({bool rsc = false}) => {
        'Accept': rsc ? 'text/x-component' : 'application/json',
        'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
        if (rsc) 'RSC': '1',
      };

  // ── Disponibilités ─────────────────────────────────────────────────────────

  static Future<List<BookingSlot>> slots(String tenantId, DateTime day) async {
    final date = _dayKey(day);
    final path = '/api/clubs/availability?tenant_id=$tenantId&date=$date&sport_id=PADEL';
    var code = 0;
    // 1) Appel direct depuis le téléphone.
    try {
      final r = await http.get(Uri.parse('$site$path'), headers: _headers()).timeout(const Duration(seconds: 20));
      code = r.statusCode;
      if (code == 200) return parseAvailability(jsonDecode(utf8.decode(r.bodyBytes)), tenantId, date);
    } catch (_) {}
    // 2) Sinon, depuis une page du site, comme le site lui-même (navigateur invisible).
    final page = await PageFetcher.instance.fetch(origin: site, path: path);
    if (page != null) {
      if (page.status == 200) return parseAvailability(jsonDecode(page.body), tenantId, date);
      code = page.status;
    }
    if (code == 403 || code == 429) throw const ProviderBlocked(BookingProvider.playtomic);
    throw ProviderUnavailable('Disponibilités Playtomic indisponibles ($code).');
  }

  /// [{resource_id, start_date, slots: [{start_time, duration, price}]}] → créneaux (heures en UTC).
  static List<BookingSlot> parseAvailability(dynamic json, String tenantId, String dayKey) {
    if (json is! List) return const [];
    final blocks = json.whereType<Map>().toList();
    final resources = blocks.map((b) => b['resource_id']).whereType<String>().toSet().toList()..sort();
    final out = <BookingSlot>[];
    for (final b in blocks) {
      final rid = b['resource_id'], startDate = b['start_date'];
      if (rid is! String || startDate is! String) continue;
      final court = 'Terrain ${resources.indexOf(rid) + 1}';
      for (final s in (b['slots'] as List? ?? const []).whereType<Map>()) {
        final time = s['start_time'];
        if (time is! String) continue;
        final start = DateTime.tryParse('${startDate}T${time}Z');
        if (start == null) continue;
        final (price, currency) = parsePrice(s['price']);
        out.add(BookingSlot(
          provider: BookingProvider.playtomic,
          clubKey: tenantId,
          resourceId: rid,
          courtName: court,
          start: start,
          duration: (s['duration'] as num?)?.toInt() ?? 60,
          price: price,
          currency: currency,
        ));
      }
    }
    out.sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : a.duration.compareTo(b.duration);
    });
    // Le jour demandé, en heure locale.
    return out.where((s) => _dayKey(s.start.toLocal()) == dayKey).toList();
  }

  /// « 36 EUR », « 36,00 € » ou un nombre.
  static (double?, String) parsePrice(dynamic v) {
    if (v is num) return (v.toDouble(), 'EUR');
    if (v is! String) return (null, 'EUR');
    double? amount;
    var currency = 'EUR';
    for (final part in v.replaceAll('€', ' EUR').replaceAll(',', '.').split(' ')) {
      final d = double.tryParse(part);
      if (d != null) {
        amount = d;
      } else if (part.length == 3 && RegExp(r'^[A-Za-z]{3}$').hasMatch(part)) {
        currency = part.toUpperCase();
      }
    }
    return (amount, currency);
  }

  // ── Pages ──────────────────────────────────────────────────────────────────

  /// La page du club à une date. Club connu seulement par son identifiant : `playtomic.io/clubs/<identifiant>` mène à
  /// sa page.
  static String clubUrl(String slug, DateTime day) => isTenantId(slug)
      ? 'https://playtomic.io/clubs/$slug?sport=PADEL&date=${_dayKey(day)}'
      : '$site/clubs/$slug?sport=PADEL&date=${_dayKey(day)}';

  static final _tenantId = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
  static bool isTenantId(String s) => _tenantId.hasMatch(s.toLowerCase());

  /// La page de paiement d'un créneau précis, comme le bouton « Réserver » du site : rien à cliquer.
  static String paymentUrl(BookingSlot s) {
    final start = s.start.toUtc().toIso8601String().substring(0, 19);
    return Uri.https('app.playtomic.com', '/payments', {
      'type': 'CUSTOMER_MATCH',
      'tenant_id': s.clubKey,
      'resource_id': s.resourceId,
      'start': '$start.000Z',
      'duration': '${s.duration}',
      'sport_id': 'PADEL',
    }).toString();
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
