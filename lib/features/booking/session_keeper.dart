import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'booking_models.dart';

/// Garder la connexion Playtomic / Anybuddy d'une ouverture de l'app à l'autre (comme PadelUp Neo).
///
/// Certains sites gardent la connexion dans des cookies « de session » ou dans le stockage d'un onglet : iOS les efface
/// quand l'app se ferme, et chaque réservation repartait déconnectée. Après une connexion réussie (ou une page de
/// paiement atteinte), l'app garde une copie de CETTE session (cookies et stockage posés par le site) dans le trousseau
/// de l'iPhone, chiffrée, jamais envoyée ailleurs. Jamais de mot de passe : seulement ce que le site a lui-même posé.
/// Elle la remet en place avant d'ouvrir une page de la plateforme, sans écraser une session plus récente.
class SessionKeeper {
  SessionKeeper._();

  static const _storage = FlutterSecureStorage(
    // Lisible après le premier déverrouillage (l'app peut être réveillée en arrière-plan, téléphone verrouillé).
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const providers = [BookingProvider.playtomic, BookingProvider.anybuddy];

  static String domain(BookingProvider p) => p == BookingProvider.playtomic ? 'playtomic.com' : 'anybuddyapp.com';
  static String _key(BookingProvider p) => 'session.web.${p.name}';

  /// Copie en mémoire (lue au démarrage) : le script de remise en place se construit sans attendre.
  static final Map<BookingProvider, Map<String, dynamic>> _cache = {};
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    for (final p in providers) {
      try {
        final raw = await _storage.read(key: _key(p));
        if (raw != null) _cache[p] = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (e) {
        debugPrint('SessionKeeper : $e');
      }
    }
  }

  static bool has(BookingProvider p) => _cache.containsKey(p);

  static Future<void> forget(BookingProvider p) async {
    _cache.remove(p);
    try {
      await _storage.delete(key: _key(p));
    } catch (_) {}
  }

  /// Le nom ou la valeur ressemble-t-il à une connexion (jeton, session) plutôt qu'à de la mesure d'audience ?
  static bool looksLikeSession(String name, String value) {
    final n = name.toLowerCase();
    const noise = [
      '_ga', '_gid', '_fbp', 'ajs_', 'amplitude', 'mp_', 'intercom', 'didomi', 'axeptio', 'optanon', 'consent', //
      'cookie', 'hubspot', '__hs', '_hj', 'crisp', 'segment', 'datadog', '_dd', 'sentry', 'lang', 'locale', 'theme', //
      'csrf', 'xsrf', 'callback', 'state', 'nonce', 'pkce', 'cf_', '__cf', 'aws', 'visitor', 'device',
    ];
    if (noise.any(n.contains)) return false;
    if (isJwt(value)) return true;
    const words = ['token', 'session', 'auth', 'jwt', 'access', 'refresh', 'logged', 'sid'];
    return words.any(n.contains) && value.length >= 16;
  }

  static bool isJwt(String value) {
    var v = value;
    try {
      v = Uri.decodeComponent(value);
    } catch (_) {}
    return RegExp(r'eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}').hasMatch(v);
  }

  static const _grabJs = r'''
var noise = /(^_ga|^_gid|^_fbp|amplitude|^mp_|intercom|didomi|axeptio|optanon|consent|hubspot|^__hs|^_hj|crisp|segment|datadog|sentry|^ajs_)/i;
function grab(st) {
  var o = {};
  try { for (var i = 0; i < st.length; i++) { var k = st.key(i), v = st.getItem(k); if (!noise.test(k) && v !== null && v.length < 20000) o[k] = v; } } catch (e) {}
  return o;
}
return { local: grab(window.localStorage), session: grab(window.sessionStorage) };
''';

  static Future<List<Cookie>> _cookies(BookingProvider p) async {
    try {
      final all = await CookieManager.instance().getAllCookies();
      return all.where((c) => (c.domain ?? '').toLowerCase().contains(domain(p))).toList();
    } catch (_) {
      return const [];
    }
  }

  /// La page montre-t-elle une connexion (cookie de session ou jeton dans le stockage du site) ?
  static Future<bool> detect(BookingProvider p, InAppWebViewController? web) async {
    final cookies = await _cookies(p);
    if (cookies.any((c) => looksLikeSession(c.name, '${c.value}'))) return true;
    final storage = await _grab(p, web);
    for (final kind in storage.$2.values) {
      for (final e in kind.entries) {
        if (looksLikeSession(e.key, e.value)) return true;
        if (e.value.contains('ccess') && e.value.contains('oken') && e.value.length > 40) return true;
      }
    }
    return false;
  }

  static Future<(String?, Map<String, Map<String, String>>)> _grab(BookingProvider p, InAppWebViewController? web) async {
    if (web == null) return (null, <String, Map<String, String>>{});
    try {
      final host = (await web.getUrl())?.host.toLowerCase();
      if (host == null || !host.contains(domain(p))) return (null, <String, Map<String, String>>{});
      final r = await web.callAsyncJavaScript(functionBody: _grabJs);
      final value = r?.value;
      if (value is! Map) return (host, <String, Map<String, String>>{});
      Map<String, String> strings(dynamic m) =>
          m is Map ? m.map((k, v) => MapEntry(k.toString(), v.toString())) : <String, String>{};
      return (host, {'local': strings(value['local']), 'session': strings(value['session'])});
    } catch (_) {
      return (null, <String, Map<String, String>>{});
    }
  }

  /// Après une connexion réussie (ou une page de paiement atteinte) : la session telle que le site l'a posée.
  static Future<void> save(BookingProvider p, InAppWebViewController? web) async {
    final snap = Map<String, dynamic>.from(_cache[p] ?? {'cookies': [], 'storage': {}});
    final cookies = await _cookies(p);
    if (cookies.isNotEmpty) {
      snap['cookies'] = [
        for (final c in cookies)
          {
            'name': c.name,
            'value': '${c.value}',
            'domain': c.domain,
            'path': c.path ?? '/',
            'expires': c.expiresDate,
            'secure': c.isSecure ?? false,
            'httpOnly': c.isHttpOnly ?? false,
            'sameSite': c.sameSite?.toNativeValue(),
          },
      ];
    }
    final (host, storage) = await _grab(p, web);
    if (host != null && storage.values.any((m) => m.isNotEmpty)) {
      final all = Map<String, dynamic>.from(snap['storage'] as Map? ?? {});
      all[host] = storage;
      snap['storage'] = all;
    }
    if ((snap['cookies'] as List).isEmpty && (snap['storage'] as Map).isEmpty) return;
    snap['date'] = DateTime.now().toIso8601String();
    _cache[p] = snap;
    try {
      await _storage.write(key: _key(p), value: jsonEncode(snap));
    } catch (e) {
      debugPrint('SessionKeeper : $e');
    }
  }

  /// À l'ouverture de l'app et avant une réservation : les cookies manquants sont remis (jamais par-dessus un plus récent).
  static Future<void> restoreCookies() async {
    await load();
    if (_cache.isEmpty) return;
    final manager = CookieManager.instance();
    List<Cookie> existing;
    try {
      existing = await manager.getAllCookies();
    } catch (_) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final p in providers) {
      final cookies = (_cache[p]?['cookies'] as List?) ?? const [];
      for (final raw in cookies.whereType<Map>()) {
        final name = raw['name']?.toString() ?? '', cookieDomain = raw['domain']?.toString() ?? '';
        final path = raw['path']?.toString() ?? '/';
        final expires = (raw['expires'] as num?)?.toInt();
        if (name.isEmpty || cookieDomain.isEmpty || (expires != null && expires < now)) continue;
        if (existing.any((c) => c.name == name && c.domain == cookieDomain && (c.path ?? '/') == path)) continue;
        try {
          await manager.setCookie(
            url: WebUri('https://${cookieDomain.replaceFirst(RegExp(r'^\.'), '')}$path'),
            name: name,
            value: raw['value']?.toString() ?? '',
            path: path,
            domain: cookieDomain,
            expiresDate: expires,
            isSecure: raw['secure'] == true,
            isHttpOnly: raw['httpOnly'] == true,
            sameSite: HTTPCookieSameSitePolicy.fromNativeValue(raw['sameSite']?.toString()),
          );
        } catch (_) {}
      }
    }
  }

  /// Le stockage du site est remis dès le début de chaque page de la plateforme, seulement s'il manque.
  static UserScript? storageScript() {
    final map = <String, dynamic>{};
    for (final p in providers) {
      final storage = _cache[p]?['storage'];
      if (storage is Map) {
        for (final e in storage.entries) {
          map.putIfAbsent(e.key.toString(), () => e.value);
        }
      }
    }
    if (map.isEmpty) return null;
    final js = '(function(){var m=${jsonEncode(map)};var e=m[location.host.toLowerCase()];if(!e)return;'
        'function put(st,o){if(!o)return;try{for(var k in o){if(st.getItem(k)===null)st.setItem(k,o[k]);}}catch(x){}}'
        'put(window.localStorage,e.local);put(window.sessionStorage,e.session);})();';
    return UserScript(source: js, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START, forMainFrameOnly: true);
  }
}
