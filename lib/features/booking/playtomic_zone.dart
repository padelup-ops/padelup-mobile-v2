import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../zone/zone_clubs.dart';
import 'booking_models.dart';

/// Un club lu sur Playtomic (page de recherche du site).
class PlaytomicClub {
  final String id; // identifiant Playtomic (tenant), vide si seule la page du club est connue
  final String name;
  final String slug;
  final String city;
  final String postalCode;
  final String street;
  final String countryCode;
  final double? lat;
  final double? lng;
  final String image; // photo du club donnée par Playtomic dans ses résultats, vide sinon

  const PlaytomicClub({
    required this.id,
    required this.name,
    required this.slug,
    this.city = '',
    this.postalCode = '',
    this.street = '',
    this.countryCode = '',
    this.lat,
    this.lng,
    this.image = '',
  });

  bool get located => lat != null && lng != null;

  /// Lien du club, lu ensuite par ClubLinks.fromWebsite : lien de partage complet (créneaux et réservation auto
  /// dans l'app) quand l'identifiant est connu, sinon la page du club.
  String get url => id.isEmpty
      ? 'https://playtomic.com/clubs/$slug'
      : (slug.isNotEmpty && slug != id ? 'https://playtomic.io/$slug/$id' : 'https://playtomic.io/clubs/$id');

  /// Le club sur la carte, quand Playtomic donne sa position (identifiant « playtomic/… »).
  ZoneClub toZoneClub() => ZoneClub(
        osmId: 'playtomic/${id.isNotEmpty ? id : slug}',
        name: name,
        latitude: lat ?? 0,
        longitude: lng ?? 0,
        city: city,
        postcode: postalCode,
        street: street,
        country: countryCode,
        website: url,
      );

  Map<String, dynamic> toJson() => {
        'i': id, 'n': name, 's': slug, 'c': city, 'p': postalCode, 'r': street, 'k': countryCode,
        if (lat != null) 'a': lat, if (lng != null) 'o': lng,
        if (image.isNotEmpty) 'g': image,
      };

  static PlaytomicClub? fromJson(dynamic o) {
    if (o is! Map) return null;
    final name = (o['n'] ?? '').toString();
    final slug = (o['s'] ?? '').toString();
    if (name.isEmpty || slug.isEmpty) return null;
    double? d(dynamic v) => v is num ? v.toDouble() : null;
    return PlaytomicClub(
      id: (o['i'] ?? '').toString(),
      name: name,
      slug: slug,
      city: (o['c'] ?? '').toString(),
      postalCode: (o['p'] ?? '').toString(),
      street: (o['r'] ?? '').toString(),
      countryCode: (o['k'] ?? '').toString(),
      lat: d(o['a']),
      lng: d(o['o']),
      image: (o['g'] ?? '').toString(),
    );
  }
}

/// Lecture des clubs dans ce que la page de recherche de Playtomic a chargé, quelle que soit la forme : réponses de
/// son API (JSON), données de la page (Next.js, HTML échappé), liens vers les pages des clubs.
class PlaytomicParse {
  PlaytomicParse._();

  static final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  static const _anchors = ['"tenant_id":"', '"tenant_name":"', '"slug":"'];

  /// Les clubs d'un texte (sans doublon, par identifiant ou par page).
  static List<PlaytomicClub> clubs(String payload) {
    final found = <PlaytomicClub>[];
    void scan(String text) {
      for (final anchor in _anchors) {
        var i = text.indexOf(anchor);
        var checked = 0;
        while (i >= 0 && checked < 600) {
          checked++;
          final c = _objectAround(text, i);
          if (c != null) _add(found, c);
          i = text.indexOf(anchor, i + anchor.length);
        }
      }
    }

    scan(payload);
    if (payload.contains(r'\"')) scan(payload.replaceAll(r'\\\"', '"').replaceAll(r'\"', '"'));
    return found;
  }

  static void _add(List<PlaytomicClub> found, PlaytomicClub c) {
    final i = found.indexWhere((f) => (c.id.isNotEmpty && f.id == c.id) || f.slug == c.slug);
    if (i < 0) {
      found.add(c);
    } else if (!found[i].located && c.located || found[i].id.isEmpty && c.id.isNotEmpty) {
      found[i] = c; // la version la plus complète
    }
  }

  /// Le plus petit objet JSON autour de la position [at] qui décrit un club.
  static PlaytomicClub? _objectAround(String text, int at) {
    var start = at, tries = 0;
    while (start > 0 && at - start < 3000 && tries < 8) {
      start--;
      if (text[start] != '{') continue;
      tries++;
      final end = _closing(text, start);
      if (end == null || end <= at) continue;
      if (end - start > 60000) return null;
      try {
        final o = jsonDecode(text.substring(start, end + 1));
        if (o is Map) {
          final c = club(o);
          if (c != null) return c;
        }
      } catch (_) {}
    }
    return null;
  }

  /// Un objet de Playtomic qui décrit un club : nom, et identifiant ou page.
  static PlaytomicClub? club(Map o) {
    var id = (o['tenant_id'] ?? o['id'] ?? '').toString();
    if (!_uuid.hasMatch(id)) id = '';
    final name = (o['tenant_name'] ?? o['name'] ?? '').toString().trim();
    var slug = (o['slug'] ?? o['tenant_uid'] ?? '').toString().trim();
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{1,120}$').hasMatch(slug)) slug = '';
    if (name.isEmpty || (id.isEmpty && slug.isEmpty)) return null;
    // Un objet avec un nom et un identifiant n'est pas forcément un club (terrain, sport…) : il faut une adresse,
    // des coordonnées, un nom de club explicite ou une page.
    final addr = o['address'] is Map ? o['address'] as Map : const {};
    final at = addr['coordinate'] is Map
        ? addr['coordinate'] as Map
        : (o['coordinate'] is Map ? o['coordinate'] as Map : (o['location'] is Map ? o['location'] as Map : const {}));
    double? n(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    final lat = n(at['lat'] ?? at['latitude']), lng = n(at['lon'] ?? at['lng'] ?? at['longitude']);
    final located = lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180 && (lat != 0 || lng != 0);
    final clubLike = o.containsKey('tenant_name') || o.containsKey('tenant_id') || addr.isNotEmpty || located;
    if (!clubLike || (slug.isEmpty && !o.containsKey('tenant_name') && !o.containsKey('tenant_id'))) return null;
    return PlaytomicClub(
      id: id.toLowerCase(),
      name: name,
      slug: slug.isNotEmpty ? slug : id.toLowerCase(),
      city: (addr['city'] ?? '').toString(),
      postalCode: (addr['postal_code'] ?? '').toString(),
      street: (addr['street'] ?? '').toString(),
      countryCode: (addr['country_code'] ?? o['country_code'] ?? '').toString().toUpperCase(),
      lat: located ? lat : null,
      lng: located ? lng : null,
      image: image(o),
    );
  }

  /// La photo du club dans un résultat Playtomic (« images », « image », « cover »…), en https seulement.
  static String image(Map o) {
    String pick(dynamic v) {
      if (v is String) return v;
      if (v is Map) return (v['url'] ?? v['src'] ?? v['image_url'] ?? '').toString();
      if (v is List) {
        for (final x in v) {
          final u = pick(x);
          if (u.isNotEmpty) return u;
        }
      }
      return '';
    }

    for (final k in const ['images', 'image', 'cover', 'cover_image', 'main_image', 'picture', 'photo', 'tenant_image']) {
      final u = pick(o[k]).trim();
      if (u.startsWith('https://') && u.length < 600 && !u.toLowerCase().contains('logo')) return u;
    }
    return '';
  }

  /// Les liens de la page vers des pages de clubs (`/clubs/<page>`), avec leur texte : clubs sans coordonnées.
  static List<PlaytomicClub> links(List<dynamic> anchors) {
    final out = <PlaytomicClub>[];
    final re = RegExp(r'playtomic\.(?:com|io)/clubs/([a-z0-9][a-z0-9-]{1,120})(?:[/?#]|$)');
    for (final a in anchors.whereType<Map>()) {
      final m = re.firstMatch((a['h'] ?? '').toString().toLowerCase());
      final name = (a['t'] ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (m == null || name.isEmpty || name.length > 120) continue;
      final slug = m.group(1)!;
      if (out.any((c) => c.slug == slug)) continue;
      out.add(PlaytomicClub(id: '', name: name, slug: slug));
    }
    return out;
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
}

/// Le club de la carte qui correspond à un club Playtomic : même nom (mots distinctifs) et même endroit.
class PlaytomicMatch {
  PlaytomicMatch._();

  static double km(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  /// Parmi [candidates] (identifiant, nom, latitude, longitude, code postal), celui du club Playtomic [p] :
  /// - avec coordonnées : nom proche à moins de 1,5 km, ou n'importe quel nom à moins de 80 m ;
  /// - sans coordonnées (lien de la page) : nom proche, et le seul club de ce nom dans la zone.
  static String? find(PlaytomicClub p, Iterable<({String id, String name, double lat, double lng, String postcode})> candidates) {
    if (p.located) {
      String? best;
      var bestKm = double.infinity;
      for (final c in candidates) {
        final d = km(p.lat!, p.lng!, c.lat, c.lng);
        final ok = d < 0.08 || (d < 1.5 && ClubNames.similar(p.name, c.name));
        if (ok && d < bestKm) {
          best = c.id;
          bestKm = d;
        }
      }
      return best;
    }
    final same = candidates.where((c) =>
        ClubNames.similar(p.name, c.name) &&
        (p.postalCode.isEmpty || c.postcode.isEmpty || p.postalCode.replaceAll(' ', '') == c.postcode.replaceAll(' ', '')));
    return same.length == 1 ? same.first.id : null;
  }
}

/// Les clubs Playtomic d'une zone, lus sur la page de recherche du site Playtomic, depuis le téléphone, dans un
/// navigateur invisible (comme une visite dans Safari, avec la session Playtomic du joueur s'il s'y est connecté).
/// Une recherche par ville, quelques villes au plus par zone, résultat gardé 3 jours ; si Playtomic refuse (page de
/// contrôle, 403, 429), plus aucune recherche pendant 24 h.
class PlaytomicZone {
  PlaytomicZone._();
  static final PlaytomicZone instance = PlaytomicZone._();

  static const _cacheKey = 'playtomic.zone.v1';
  static const _blockedKey = 'playtomic.zone.blockedUntil';
  static const _keep = Duration(days: 3);
  static const maxPlaces = 3;

  bool _busy = false;
  bool get busy => _busy;

  /// Clé d'une ville : son nom simplifié.
  static String placeKey(String place) => ClubNames.fold(place).replaceAll(RegExp(r'[^a-z0-9]'), '');

  Future<Map<String, dynamic>> _cache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return {};
    try {
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final now = DateTime.now().millisecondsSinceEpoch;
      m.removeWhere((k, v) => v is! Map || now - ((v['t'] as num?)?.toInt() ?? 0) > _keep.inMilliseconds);
      return m;
    } catch (_) {
      return {};
    }
  }

  /// Tous les clubs gardés (recherches de moins de 3 jours), pour les remettre sur la carte au démarrage.
  Future<List<PlaytomicClub>> cached() async {
    final out = <PlaytomicClub>[];
    for (final v in (await _cache()).values) {
      for (final o in (v['c'] as List? ?? const [])) {
        final c = PlaytomicClub.fromJson(o);
        if (c != null && !out.any((x) => x.slug == c.slug)) out.add(c);
      }
    }
    return out;
  }

  Future<bool> _blocked() async {
    final prefs = await SharedPreferences.getInstance();
    final until = prefs.getInt(_blockedKey) ?? 0;
    return DateTime.now().millisecondsSinceEpoch < until;
  }

  Future<void> _block() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_blockedKey, DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch);
  }

  /// Les clubs Playtomic des villes [places] (la ville du centre de la carte d'abord). Les villes cherchées depuis
  /// moins de 3 jours ne sont pas recherchées à nouveau. [onPlace] : après chaque ville, les clubs trouvés jusque-là.
  Future<List<PlaytomicClub>> search(
    List<String> places, {
    bool Function()? stop,
    void Function(List<PlaytomicClub> found)? onPlace,
  }) async {
    final cache = await _cache();
    final found = <PlaytomicClub>[];
    void addAll(Iterable<PlaytomicClub> list) {
      for (final c in list) {
        PlaytomicParse._add(found, c);
      }
    }

    final todo = <String>[];
    for (final p in places) {
      final k = placeKey(p);
      if (k.isEmpty || todo.any((t) => placeKey(t) == k)) continue;
      final hit = cache[k];
      if (hit is Map) {
        addAll((hit['c'] as List? ?? const []).map(PlaytomicClub.fromJson).whereType<PlaytomicClub>());
      } else if (todo.length < maxPlaces) {
        todo.add(p);
      }
    }
    if (todo.isEmpty || _busy || await _blocked()) return found;
    _busy = true;
    try {
      for (final place in todo) {
        if (stop?.call() == true) break;
        final r = await PlaytomicSearchPage.read(place);
        if (r.refused) {
          await _block();
          break;
        }
        if (!r.loaded) break; // pas de réseau ou page injoignable : on réessaiera à la prochaine ouverture
        cache[placeKey(place)] = {'t': DateTime.now().millisecondsSinceEpoch, 'c': r.clubs.map((c) => c.toJson()).toList()};
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(cache));
        addAll(r.clubs);
        onPlace?.call(List.of(found));
        if (r.clubs.isEmpty) break; // page sans résultat lisible : inutile d'insister avec d'autres villes
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    } finally {
      _busy = false;
    }
    return found;
  }
}

/// La page de recherche de Playtomic pour une ville, ouverte dans un navigateur invisible et lue une fois affichée.
class PlaytomicSearchPage {
  PlaytomicSearchPage._();

  static String url(String place) => Uri.https('playtomic.com', '/search', {'q': place}).toString();

  /// Garde les réponses que la page reçoit de Playtomic (les résultats de la recherche y arrivent).
  static const _hook = r'''
(function () {
  if (window.__padelup) return;
  window.__padelup = [];
  var keep = function (t) {
    try {
      if (typeof t === 'string' && t.length < 4000000 && /tenant|club/i.test(t)) {
        window.__padelup.push(t);
        if (window.__padelup.length > 60) window.__padelup.shift();
      }
    } catch (e) {}
  };
  var f = window.fetch;
  if (f) {
    window.fetch = function () {
      return f.apply(this, arguments).then(function (r) {
        try { r.clone().text().then(keep).catch(function () {}); } catch (e) {}
        return r;
      });
    };
  }
  var send = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send = function () {
    var x = this;
    x.addEventListener('load', function () { try { keep(x.responseText); } catch (e) {} });
    return send.apply(this, arguments);
  };
})();
''';

  /// État de la page : nombre de réponses gardées, liens vers des clubs, page de contrôle anti-robot ?
  static const _state = r'''
var links = [];
document.querySelectorAll('a[href*="/clubs/"]').forEach(function (a) {
  if (links.length < 200) links.push({h: a.href, t: (a.innerText || a.textContent || '').trim().split('\n')[0]});
});
var title = (document.title || '').toLowerCase();
var body = document.body ? (document.body.innerText || '').slice(0, 3000).toLowerCase() : '';
return JSON.stringify({
  n: (window.__padelup || []).length,
  l: links,
  c: /just a moment|attention required|captcha|verify you are human|access denied/.test(title + ' ' + body)
});
''';

  /// Tout ce que la page a chargé : réponses gardées, données de la page et HTML affiché.
  static const _dump = r'''
var parts = (window.__padelup || []).slice();
try { if (self.__next_f) parts.push(JSON.stringify(self.__next_f)); } catch (e) {}
try { var nd = document.getElementById('__NEXT_DATA__'); if (nd) parts.push(nd.textContent); } catch (e) {}
parts.push(document.documentElement.outerHTML);
return parts.join('\n');
''';

  static Future<({bool loaded, bool refused, List<PlaytomicClub> clubs})> read(String place) async {
    final loaded = Completer<void>();
    var status = 0;
    InAppWebViewController? controller;
    final view = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(url(place)), headers: {'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8'}),
      initialSettings: InAppWebViewSettings(javaScriptEnabled: true, incognito: false, sharedCookiesEnabled: true),
      initialUserScripts: UnmodifiableListView([
        UserScript(source: _hook, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
      ]),
      onWebViewCreated: (c) => controller = c,
      onLoadStop: (c, u) {
        if (!loaded.isCompleted) loaded.complete();
      },
      onReceivedHttpError: (c, req, res) {
        if (req.isForMainFrame ?? true) status = res.statusCode ?? 0;
      },
      onReceivedError: (c, req, err) {
        if ((req.isForMainFrame ?? true) && !loaded.isCompleted) loaded.completeError(err.description);
      },
    );
    try {
      await view.run();
      await loaded.future.timeout(const Duration(seconds: 25));
      final c = controller;
      if (c == null) return (loaded: false, refused: false, clubs: const <PlaytomicClub>[]);
      if (status == 403 || status == 429) return (loaded: true, refused: true, clubs: const <PlaytomicClub>[]);
      // Les résultats arrivent après l'affichage : on attend qu'ils soient là et ne bougent plus (12 s au plus).
      var lastLinks = -1, lastN = -1, stable = 0;
      List<dynamic> anchors = const [];
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        final raw = (await c.callAsyncJavaScript(functionBody: _state))?.value;
        if (raw is! String) continue;
        final s = jsonDecode(raw) as Map;
        if (s['c'] == true) return (loaded: true, refused: true, clubs: const <PlaytomicClub>[]);
        anchors = (s['l'] as List?) ?? const [];
        final n = (s['n'] as num?)?.toInt() ?? 0;
        final has = anchors.isNotEmpty || n > 0;
        stable = (has && anchors.length == lastLinks && n == lastN) ? stable + 1 : 0;
        lastLinks = anchors.length;
        lastN = n;
        if (stable >= 2) break;
      }
      final dump = (await c.callAsyncJavaScript(functionBody: _dump))?.value;
      final clubs = dump is String ? PlaytomicParse.clubs(dump) : <PlaytomicClub>[];
      for (final l in PlaytomicParse.links(anchors)) {
        if (!clubs.any((x) => x.slug == l.slug)) clubs.add(l);
      }
      debugPrint('Playtomic « $place » : ${clubs.length} clubs');
      return (loaded: true, refused: false, clubs: clubs);
    } catch (e) {
      debugPrint('Playtomic « $place » : $e');
      return (loaded: false, refused: false, clubs: const <PlaytomicClub>[]);
    } finally {
      await view.dispose();
    }
  }
}
