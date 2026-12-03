import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/services/storage_service.dart';
import 'booking_models.dart';
import 'club_links.dart';

/// Comment on réserve un club, d'après les joueurs PadelUp.
enum BookingMethod { playtomic, anybuddy, site, phone, members }

extension BookingMethodInfo on BookingMethod {
  String get label => const {
        BookingMethod.playtomic: 'Playtomic',
        BookingMethod.anybuddy: 'Anybuddy',
        BookingMethod.site: 'Site du club',
        BookingMethod.phone: 'Téléphone',
        BookingMethod.members: 'Adhérents seulement',
      }[this]!;
}

/// « Comment réserver ici ? » : une réponse (regroupée sur le serveur : même lien, même numéro…).
class BookingInfo {
  final BookingMethod method;
  final String url;
  final String phone;
  final String system; // logiciel reconnu à l'adresse : Doinsport, Ten'Up…
  final int? releaseDays;
  final int? releaseMinutes;
  final int votes;
  final bool mine;

  const BookingInfo({
    required this.method,
    this.url = '',
    this.phone = '',
    this.system = '',
    this.releaseDays,
    this.releaseMinutes,
    this.votes = 1,
    this.mine = false,
  });

  static BookingInfo? fromJson(Object? o) {
    if (o is! Map) return null;
    final method = BookingMethod.values.where((m) => m.name == o['method']).firstOrNull;
    if (method == null) return null;
    int? n(Object? v) => v is num ? v.toInt() : null;
    return BookingInfo(
      method: method,
      url: (o['url'] ?? '').toString(),
      phone: (o['phone'] ?? '').toString(),
      system: (o['system'] ?? '').toString(),
      releaseDays: n(o['release_days']),
      releaseMinutes: n(o['release_minutes']),
      votes: n(o['votes']) ?? 1,
      mine: o['mine'] == true,
    );
  }

  /// Lien Playtomic ou Anybuddy utilisable par l'app (créneaux, réservation auto).
  ClubLink? get link => method == BookingMethod.playtomic || method == BookingMethod.anybuddy ? ClubLinks.fromWebsite(url) : null;

  BookingProvider? get provider => link?.provider;

  bool get hasRelease => releaseDays != null && releaseMinutes != null;

  /// « Réservations ouvertes J-7 à 00:00 »
  String? get releaseLabel => hasRelease
      ? 'Réservations ouvertes J-$releaseDays à ${(releaseMinutes! ~/ 60).toString().padLeft(2, '0')}:'
          '${(releaseMinutes! % 60).toString().padLeft(2, '0')}'
      : null;

  /// « Sur Doinsport », « Par téléphone »…
  String get title => switch (method) {
        BookingMethod.playtomic => 'Sur Playtomic',
        BookingMethod.anybuddy => 'Sur Anybuddy',
        BookingMethod.site => system.isNotEmpty ? 'Sur $system' : 'Sur le site du club',
        BookingMethod.phone => 'Par téléphone',
        BookingMethod.members => 'Réservé aux adhérents',
      };

  String get votesLabel => votes > 1 ? 'Indiqué par $votes joueurs' : 'Indiqué par un joueur';
}

/// Les réponses des joueurs, par le serveur PadelUp (identifiant du club : celui de la carte, `way/123`…).
class BookingInfoService {
  BookingInfoService._();

  static const endpoint = '/clubs/booking-info/';

  static Uri _uri(String path, Map<String, String> query) {
    var base = ApiConfig.baseUrl;
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    return Uri.parse('$base$endpoint$path').replace(queryParameters: query.isEmpty ? null : query);
  }

  static Future<Map<String, String>?> _headers() async {
    final token = await StorageService.getToken();
    return token == null ? null : {...ApiConfig.authHeaders(token), 'Content-Type': 'application/json'};
  }

  static final Map<String, ({DateTime at, List<BookingInfo> answers})> _cache = {};

  /// Le serveur ne connaît pas encore cette fonction (404) : l'app ne propose pas de partager une réponse.
  static bool unsupported = false;

  static List<BookingInfo> _parse(Object? body) => [
        if (body is Map && body['answers'] is List)
          for (final a in body['answers'] as List) BookingInfo.fromJson(a),
      ].whereType<BookingInfo>().toList();

  /// Réponses des joueurs pour ce club (gardées 10 minutes), la plus confirmée d'abord ; null si le serveur ne
  /// répond pas (ou ne connaît pas encore cette fonction).
  static Future<List<BookingInfo>?> forClub(String ref, {bool fresh = false}) async {
    final hit = _cache[ref];
    if (!fresh && hit != null && DateTime.now().difference(hit.at).inMinutes < 10) return hit.answers;
    final h = await _headers();
    if (h == null) return null;
    try {
      final r = await http.get(_uri('', {'ref': ref}), headers: h).timeout(const Duration(seconds: 10));
      unsupported = r.statusCode == 404;
      if (r.statusCode != 200) return null;
      final answers = _parse(jsonDecode(utf8.decode(r.bodyBytes)));
      _cache[ref] = (at: DateTime.now(), answers: answers);
      return answers;
    } catch (_) {
      return null;
    }
  }

  /// Envoie ma réponse. Renvoie les réponses à jour, ou un message d'erreur à afficher.
  static Future<({List<BookingInfo>? answers, String? error})> submit(
    String ref,
    BookingMethod method, {
    String url = '',
    String phone = '',
    int? releaseDays,
    int? releaseMinutes,
  }) async {
    final h = await _headers();
    if (h == null) return (answers: null, error: 'Connecte-toi à PadelUp pour partager cette info.');
    try {
      final r = await http
          .post(_uri('', const {}),
              headers: h,
              body: jsonEncode({
                'ref': ref,
                'method': method.name,
                'url': url,
                'phone': phone,
                'release_days': releaseDays,
                'release_minutes': releaseMinutes,
              }))
          .timeout(const Duration(seconds: 12));
      Object? body;
      try {
        body = jsonDecode(utf8.decode(r.bodyBytes));
      } catch (_) {}
      if (r.statusCode == 201 || r.statusCode == 200) {
        final answers = _parse(body);
        _cache[ref] = (at: DateTime.now(), answers: answers);
        _bulk.remove(ref);
        return (answers: answers, error: null);
      }
      final msg = body is Map && body['error'] is String ? body['error'] as String : null;
      if (r.statusCode == 429) return (answers: null, error: 'Trop d\'envois d\'un coup : réessaie dans un moment.');
      if (r.statusCode == 404) {
        unsupported = true;
        return (answers: null, error: 'Le serveur PadelUp ne propose pas encore cette fonction.');
      }
      return (answers: null, error: msg ?? 'Le serveur PadelUp n\'a pas pu enregistrer ta réponse (${r.statusCode}).');
    } catch (_) {
      return (answers: null, error: 'Pas de connexion au serveur PadelUp.');
    }
  }

  /// Retire ma réponse.
  static Future<List<BookingInfo>?> remove(String ref) async {
    final h = await _headers();
    if (h == null) return null;
    try {
      final r = await http.delete(_uri('', {'ref': ref}), headers: h).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final answers = _parse(jsonDecode(utf8.decode(r.bodyBytes)));
      _cache[ref] = (at: DateTime.now(), answers: answers);
      _bulk.remove(ref);
      return answers;
    } catch (_) {
      return null;
    }
  }

  static final Map<String, ({DateTime at, BookingInfo? best})> _bulk = {};

  /// La réponse la plus confirmée de chaque club (200 par appel, gardée 30 minutes) : onglets Playtomic et Anybuddy.
  static Future<Map<String, BookingInfo>> bulk(Iterable<String> refs) async {
    final now = DateTime.now();
    final out = <String, BookingInfo>{};
    final missing = <String>[];
    for (final ref in refs.toSet()) {
      final hit = _bulk[ref];
      if (hit != null && now.difference(hit.at).inMinutes < 30) {
        if (hit.best != null) out[ref] = hit.best!;
      } else {
        missing.add(ref);
      }
    }
    final h = missing.isEmpty ? null : await _headers();
    if (h == null) return out;
    for (var i = 0; i < missing.length; i += 200) {
      final chunk = missing.sublist(i, (i + 200).clamp(0, missing.length));
      try {
        final r = await http.get(_uri('bulk/', {'refs': chunk.join(',')}), headers: h).timeout(const Duration(seconds: 12));
        if (r.statusCode != 200) break;
        final body = jsonDecode(utf8.decode(r.bodyBytes));
        final clubs = body is Map && body['clubs'] is Map ? body['clubs'] as Map : const {};
        for (final ref in chunk) {
          final best = BookingInfo.fromJson(clubs[ref]);
          _bulk[ref] = (at: now, best: best);
          if (best != null) out[ref] = best;
        }
      } catch (_) {
        break;
      }
    }
    if (_bulk.length > 5000) _bulk.clear();
    return out;
  }
}
