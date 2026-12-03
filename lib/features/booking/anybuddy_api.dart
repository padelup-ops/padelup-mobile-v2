import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../zone/zone_clubs.dart';
import 'booking_models.dart';
import 'page_fetcher.dart';

/// Anybuddy : la liste publique de leurs clubs (plan du site, embarquée à la compilation) et l'appel de
/// disponibilités que fait la page d'un club elle-même :
/// GET /api/v1/availabilities?clubSlug=…&dateFrom=AAAA-MM-JJ&dateTo=AAAA-MM-JJT23:59&activity=padel
/// Réponse : {"data": [{"startDateTime": "2026-12-01T19:30", "services": [{"id", "duration": 90, "price": 3600}]}]}
/// (prix en centimes, heure du club).
class AnybuddyApi {
  static const site = 'https://www.anybuddyapp.com';
  static const asset = 'assets/data/anybuddy-clubs.txt';

  static List<String>? _slugs;

  static Future<List<String>> slugs() async {
    if (_slugs != null) return _slugs!;
    try {
      final text = await rootBundle.loadString(asset);
      _slugs = text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    } catch (_) {
      _slugs = const [];
    }
    return _slugs!;
  }

  /// Le slug Anybuddy d'un club de la carte : tous ses mots distinctifs dans le slug, la ville aide.
  static Future<String?> match(ZoneClub club) async => matchIndexed(await index(), club.name, club.city);

  static String? matchIn(List<String> slugs, String name, String city) => matchIndexed(SlugIndex(slugs), name, city);

  static SlugIndex? _index;

  /// Index des slugs (pour relier d'un coup tous les clubs d'une carte).
  static Future<SlugIndex> index() async => _index ??= SlugIndex(await slugs());

  static String? matchIndexed(SlugIndex index, String name, String city) {
    final n = ClubNames.tokens(name).where((w) => !ClubNames.generic.contains(w)).toSet();
    if (n.isEmpty || index.slugs.isEmpty) return null;
    final c = ClubNames.tokens(city).where((w) => !ClubNames.generic.contains(w)).toSet();
    String? best;
    var bestScore = 0;
    // Seuls les slugs qui partagent un mot du nom peuvent convenir (il en faut au moins un en commun).
    final candidates = <int>{for (final w in n) ...?index.byWord[w]}.toList()..sort();
    for (final i in candidates) {
      final slug = index.slugs[i];
      final parts = index.parts[i];
      final common = n.intersection(parts);
      if (!(common.length == n.length || common.length >= 2)) continue;
      var score = common.length * 3 + c.intersection(parts).length * 2;
      if (parts.contains('padel')) score += 1;
      if (common.length == n.length) score += 2;
      if (score > bestScore) {
        best = slug;
        bestScore = score;
      }
    }
    return bestScore >= 5 ? best : null;
  }

  /// Une semaine de créneaux (gardée 2 minutes) : la page et la réservation auto lisent jour par jour.
  static final Map<String, ({DateTime at, DateTime from, List<BookingSlot> slots})> _cache = {};

  /// [fresh] : lecture sans le cache (ouverture des réservations, à la seconde près).
  static Future<List<BookingSlot>> slots(String slug, DateTime day, {bool fresh = false}) async {
    final from = DateTime(day.year, day.month, day.day);
    final cached = _cache[slug];
    List<BookingSlot> week;
    if (!fresh &&
        cached != null &&
        DateTime.now().difference(cached.at).inSeconds < 120 &&
        !from.isBefore(cached.from) &&
        from.isBefore(cached.from.add(const Duration(days: 7)))) {
      week = cached.slots;
    } else {
      week = await availability(slug, from, from.add(const Duration(days: 6)));
      _cache[slug] = (at: DateTime.now(), from: from, slots: week);
    }
    final end = from.add(const Duration(days: 1));
    return week.where((s) => !s.start.isBefore(from) && s.start.isBefore(end)).toList();
  }

  static Future<List<BookingSlot>> availability(String slug, DateTime from, DateTime to) async {
    final path = Uri(path: '/api/v1/availabilities', queryParameters: {
      'clubSlug': slug,
      'dateFrom': _dayKey(from),
      'dateTo': '${_dayKey(to)}T23:59',
      'activity': 'padel',
    }).toString();
    var direct = 0;
    try {
      final r = await http.get(Uri.parse('$site$path'), headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
      direct = r.statusCode;
      if (direct == 200) return parse(utf8.decode(r.bodyBytes), slug);
    } catch (_) {}
    // Depuis la page du club (même site, même session) : la requête que la page ferait elle-même.
    final page = await PageFetcher.instance.fetch(origin: '$site/fr/club/$slug', path: path);
    final status = page?.status ?? 0;
    if (status == 200) return parse(page!.body, slug);
    if ([401, 403, 429].contains(status) || [403, 429].contains(direct)) throw const ProviderBlocked(BookingProvider.anybuddy);
    throw ProviderUnavailable('Créneaux Anybuddy illisibles ($direct / $status).');
  }

  /// Une ligne par heure et par durée : le meilleur prix, le nombre de terrains, le service le moins cher.
  static List<BookingSlot> parse(String body, String slug) {
    final json = jsonDecode(body);
    final items = json is Map ? json['data'] : json;
    if (items is! List) throw const ProviderUnavailable('Réponse Anybuddy d\'une forme inconnue.');
    final out = <BookingSlot>[];
    for (final item in items.whereType<Map>()) {
      final raw = (item['startDateTime'] ?? item['start'] ?? item['dateTime'])?.toString();
      final start = raw == null ? null : _date(raw);
      if (start == null) continue;
      final byDuration = <int, ({double? price, int count, String service})>{};
      for (final s in (item['services'] as List? ?? const []).whereType<Map>()) {
        final duration = (s['duration'] as num?)?.toInt() ?? 0;
        final cents = (s['discountPrice'] as num?) ?? (s['price'] as num?);
        final price = cents == null ? null : cents / 100;
        final service = (s['id'] ?? '').toString();
        final cur = byDuration[duration];
        if (cur == null) {
          byDuration[duration] = (price: price, count: 1, service: service);
        } else {
          final cheaper = price != null && (cur.price == null || price < cur.price!);
          byDuration[duration] = (price: cheaper ? price : cur.price, count: cur.count + 1, service: cheaper ? service : cur.service);
        }
      }
      if (byDuration.isEmpty) byDuration[0] = (price: null, count: 1, service: '');
      byDuration.forEach((duration, v) {
        out.add(BookingSlot(
          provider: BookingProvider.anybuddy,
          clubKey: slug,
          resourceId: v.service,
          courtName: v.count > 1 ? '${v.count} terrains' : '1 terrain',
          start: start,
          duration: duration,
          price: v.price,
        ));
      });
    }
    out.sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : a.duration.compareTo(b.duration);
    });
    return out;
  }

  /// « 2026-12-01T19:30 » (heure du club, sans fuseau : heure du téléphone) ou avec fuseau.
  static DateTime? _date(String raw) => DateTime.tryParse(raw.length == 16 ? '$raw:00' : raw);

  /// La page du club sur un créneau précis : le site garde dans l'adresse le service, l'heure et la durée choisis.
  static String bookingUrl(BookingSlot s) {
    final l = s.start.toLocal();
    final time = '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
    return Uri.https('www.anybuddyapp.com', '/fr/club/${s.clubKey}', {
      'date': _dayKey(l),
      if (s.resourceId.isNotEmpty) 'serviceId': s.resourceId,
      'time': time,
      if (s.duration > 0) 'duration': '${s.duration}',
      'activity': 'padel',
    }).toString();
  }

  static String clubUrl(String slug, DateTime day) => '$site/fr/club/$slug?date=${_dayKey(day)}&activity=padel';

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Les slugs Anybuddy découpés en mots, et les slugs de chaque mot.
class SlugIndex {
  final List<String> slugs;
  final List<Set<String>> parts;
  final Map<String, List<int>> byWord = {};

  SlugIndex(this.slugs) : parts = [for (final s in slugs) s.split('-').toSet()] {
    for (var i = 0; i < parts.length; i++) {
      for (final w in parts[i]) {
        (byWord[w] ??= []).add(i);
      }
    }
  }
}
