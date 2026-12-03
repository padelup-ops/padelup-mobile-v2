import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../zone/zone_clubs.dart';
import 'booking_models.dart';
import 'page_fetcher.dart';

/// Un club sur Playtomic.
class PlaytomicClub {
  final String id; // identifiant (tenant), le même que pour les disponibilités
  final String name;
  final String slug; // page playtomic.com/clubs/<slug>
  final String countryCode;
  final String street;
  final String postalCode;
  final String city;
  final double? lat;
  final double? lng;

  const PlaytomicClub({
    required this.id,
    required this.name,
    required this.slug,
    this.countryCode = '',
    this.street = '',
    this.postalCode = '',
    this.city = '',
    this.lat,
    this.lng,
  });
}

/// Playtomic par son site web (playtomic.com) : leur API mobile est réservée à leur propre app.
/// - disponibilités : playtomic.com/api/clubs/availability (heures en UTC) ;
/// - recherche de clubs : playtomic.com/search (réponse Next.js « RSC ») ;
/// - paiement d'un créneau précis : app.playtomic.com/payments (le joueur valide lui-même).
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

  // ── Recherche d'un club ────────────────────────────────────────────────────

  /// [quick] : une seule forme de la recherche (le nom tel quel), pour vérifier beaucoup de clubs sans insister.
  static Future<List<PlaytomicClub>> search(String query, {bool quick = false}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final found = <PlaytomicClub>[];
    for (final variant in [q, if (!quick) '$q france']) {
      for (final rsc in [true, false]) {
        final uri = Uri.parse('$site/search').replace(queryParameters: {'q': variant, if (rsc) '_rsc': 'padelup'});
        try {
          final r = await http.get(uri, headers: _headers(rsc: rsc)).timeout(const Duration(seconds: 20));
          if (r.statusCode == 403 || r.statusCode == 429) throw const ProviderBlocked(BookingProvider.playtomic);
          if (r.statusCode != 200) continue;
          for (final c in parseClubs(utf8.decode(r.bodyBytes))) {
            if (!found.any((f) => f.id == c.id)) found.add(c);
          }
          if (found.isNotEmpty) break;
        } on ProviderBlocked {
          rethrow;
        } catch (_) {}
      }
      if (found.length >= 3) break;
    }
    return found;
  }

  /// Le club Playtomic d'un club de la carte : nom proche (comparaison stricte), même pays et même endroit s'ils sont
  /// connus. [quick] : une seule recherche (le nom), voir [search].
  static Future<PlaytomicClub?> match(ZoneClub club, {Set<String> rejected = const {}, bool quick = false}) async {
    if (club.name.isEmpty) return null;
    final queries = quick ? [club.name] : [club.name, '${club.name} ${club.city}'.trim()];
    for (final q in queries.toSet()) {
      final r = pick(club, await search(q, quick: quick), rejected: rejected);
      if (r != null) return r;
    }
    return null;
  }

  /// Parmi des clubs Playtomic, celui d'un club de la carte. [sure] : seulement si l'endroit est confirmé (même code
  /// postal ou moins de 1,5 km), pour relier un club avec les résultats de la recherche d'un autre.
  static PlaytomicClub? pick(
    ZoneClub club,
    Iterable<PlaytomicClub> results, {
    Set<String> rejected = const {},
    bool sure = false,
  }) {
    for (final r in results) {
      if (rejected.contains(r.id)) continue;
      if (!ClubNames.similar(r.name, club.name)) continue;
      if (club.country.isNotEmpty && r.countryCode.isNotEmpty && r.countryCode != club.country) continue;
      final place = samePlace(club, r);
      if (place == false || (sure && place != true)) continue;
      return r;
    }
    return null;
  }

  /// Même endroit ? true : même code postal, ou moins de 1,5 km ; false : plus de 5 km, ou autre code postal (sauf
  /// si les noms ont exactement les mêmes mots) ; null : on ne sait pas. « Urban Padel Lille » n'est pas « Urban
  /// Padel Roubaix ».
  static bool? samePlace(ZoneClub club, PlaytomicClub r) {
    if (r.lat != null && r.lng != null && (club.latitude != 0 || club.longitude != 0)) {
      final km = distanceKm(club.latitude, club.longitude, r.lat!, r.lng!);
      if (km <= 1.5) return true;
      if (km > 5) return false;
    }
    final a = club.postcode.replaceAll(' ', ''), b = r.postalCode.replaceAll(' ', '');
    if (a.isEmpty || b.isEmpty) return null;
    if (a == b) return true;
    final wa = ClubNames.words(club.name).toSet(), wb = ClubNames.words(r.name).toSet();
    return wa.isNotEmpty && wa.length == wb.length && wa.containsAll(wb) ? null : false;
  }

  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  /// Les clubs d'une réponse de recherche, quelle que soit sa forme (RSC, HTML échappé, autre clé que « clubs »).
  static List<PlaytomicClub> parseClubs(String payload) {
    var text = payload;
    var clubs = _clubsArrays(text);
    if (clubs.isEmpty && text.contains(r'\"slug\"')) {
      text = text.replaceAll(r'\"', '"');
      clubs = _clubsArrays(text);
    }
    if (clubs.isEmpty) clubs = _objectsAroundSlugs(text);
    return clubs;
  }

  static final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  static PlaytomicClub? _club(Map o) {
    final id = (o['id'] ?? o['tenant_id'] ?? '').toString();
    final name = (o['name'] ?? o['tenant_name'] ?? '').toString().trim();
    final slug = o['slug'];
    if (slug is! String || slug.isEmpty || name.isEmpty || !_uuid.hasMatch(id)) return null;
    final addr = o['address'] is Map ? o['address'] as Map : const {};
    final at = addr['coordinate'] is Map ? addr['coordinate'] as Map : (o['coordinate'] is Map ? o['coordinate'] as Map : const {});
    double? num_(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    final lat = num_(at['lat'] ?? at['latitude']), lng = num_(at['lon'] ?? at['lng'] ?? at['longitude']);
    final located = lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180 && (lat != 0 || lng != 0);
    return PlaytomicClub(
      id: id.toLowerCase(),
      name: name,
      slug: slug,
      countryCode: (o['country_code'] ?? addr['country_code'] ?? '').toString().toUpperCase(),
      street: (addr['street'] ?? '').toString(),
      postalCode: (addr['postal_code'] ?? '').toString(),
      city: (addr['city'] ?? '').toString(),
      lat: located ? lat : null,
      lng: located ? lng : null,
    );
  }

  static List<PlaytomicClub> _clubsArrays(String payload) {
    final found = <PlaytomicClub>[];
    var i = payload.indexOf('"clubs":');
    while (i >= 0) {
      var j = i + 8;
      while (j < payload.length && (payload[j] == ' ' || payload[j] == '\n')) {
        j++;
      }
      if (j < payload.length && payload[j] == '[') {
        final end = _closing(payload, j);
        if (end != null) {
          try {
            final list = jsonDecode(payload.substring(j, end + 1));
            if (list is List) {
              for (final o in list.whereType<Map>()) {
                final c = _club(o);
                if (c != null && !found.any((f) => f.id == c.id)) found.add(c);
              }
            }
          } catch (_) {}
        }
      }
      i = payload.indexOf('"clubs":', i + 8);
    }
    return found;
  }

  static List<PlaytomicClub> _objectsAroundSlugs(String payload) {
    final found = <PlaytomicClub>[];
    var i = payload.indexOf('"slug":"');
    var checked = 0;
    while (i >= 0 && checked < 400) {
      checked++;
      var start = i, tries = 0;
      while (start > 0 && i - start < 1500 && tries < 6) {
        start--;
        if (payload[start] != '{') continue;
        tries++;
        final end = _closing(payload, start);
        if (end != null && end > i) {
          try {
            final o = jsonDecode(payload.substring(start, end + 1));
            if (o is Map) {
              final c = _club(o);
              if (c != null && !found.any((f) => f.id == c.id)) found.add(c);
            }
          } catch (_) {}
          break;
        }
      }
      i = payload.indexOf('"slug":"', i + 8);
    }
    return found;
  }

  static int? _closing(String s, int start) {
    final open = s[start], close = open == '[' ? ']' : '}';
    var depth = 0;
    var inString = false;
    for (var i = start; i < s.length; i++) {
      final ch = s[i];
      if (inString) {
        if (ch == r'\') {
          i++;
        } else if (ch == '"') {
          inString = false;
        }
      } else if (ch == '"') {
        inString = true;
      } else if (ch == open) {
        depth++;
      } else if (ch == close) {
        depth--;
        if (depth == 0) return i;
      }
    }
    return null;
  }

  // ── Pages ──────────────────────────────────────────────────────────────────

  /// La page du club à une date.
  static String clubUrl(String slug, DateTime day) => '$site/clubs/$slug?sport=PADEL&date=${_dayKey(day)}';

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
