import 'dart:convert';

import 'package:http/http.dart' as http;

import 'club_links.dart';

/// Résultat de la lecture du site d'un club : [read] faux si le site n'a pas pu être lu (on réessaiera).
typedef SiteLinkResult = ({ClubLink? link, bool read});

/// Le lien de réservation Playtomic ou Anybuddy affiché sur le site d'un club (bouton « Réserver »), lu depuis le
/// téléphone comme une visite du site : la page d'accueil, puis au plus une page « réservation » du même site. Rien
/// n'est demandé à Playtomic ni à Anybuddy, et rien n'est gardé de la page, seulement le lien trouvé.
class ClubSiteLinks {
  ClubSiteLinks._();

  static const _maxBytes = 3 * 1024 * 1024;

  /// Sites qu'on ne lit pas : la plateforme elle-même (son adresse suffit), réseaux sociaux (page de connexion).
  static const _skipHosts = [
    'playtomic.', 'anybuddyapp.', 'facebook.', 'fb.com', 'instagram.', 'tiktok.', 'twitter.', 'x.com', 'linkedin.',
    'youtube.', 'google.', 'goo.gl',
  ];

  static Future<SiteLinkResult> find(String website) async {
    final direct = ClubLinks.fromWebsite(website);
    if (direct != null) return (link: direct, read: true);
    final home = _uri(website);
    if (home == null) return (link: null, read: false);
    final page = await _get(home);
    if (page == null) return (link: null, read: false); // injoignable : on réessaiera
    if (page.body == null) return (link: null, read: page.answered);
    final link = inPage(page.body!);
    if (link != null) return (link: link, read: true);
    final next = bookingPage(page.body!, page.url);
    if (next == null) return (link: null, read: true);
    final second = await _get(next);
    final body = second?.body;
    return (link: body == null ? null : inPage(body), read: true);
  }

  static Uri? _uri(String website) {
    var w = website.trim();
    if (w.isEmpty) return null;
    if (!w.startsWith('http://') && !w.startsWith('https://')) w = 'https://$w';
    final u = Uri.tryParse(w);
    if (u == null || u.host.isEmpty || !u.host.contains('.')) return null;
    final host = u.host.toLowerCase();
    if (_skipHosts.any(host.contains)) return null;
    return u;
  }

  /// La page, ou body null : [answered] vrai si le site a répondu sans page utile (introuvable, trop lourde), faux
  /// s'il est en panne ou refuse pour l'instant (5xx, 429). null : injoignable.
  static Future<({String? body, bool answered, Uri url})?> _get(Uri url) async {
    try {
      final r = await http.get(url, headers: const {
        'Accept': 'text/html,application/xhtml+xml',
        'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
      }).timeout(const Duration(seconds: 10));
      final at = r.request?.url ?? url;
      if (r.statusCode != 200 || r.bodyBytes.length > _maxBytes) {
        final answered = r.statusCode == 200 || (r.statusCode >= 400 && r.statusCode < 500 && r.statusCode != 429);
        return (body: null, answered: answered, url: at);
      }
      return (body: utf8.decode(r.bodyBytes, allowMalformed: true), answered: true, url: at);
    } catch (_) {
      return null;
    }
  }

  static final _href = RegExp(r'''(?:href|src|data-href|data-url)\s*=\s*["']([^"']{4,600})["']''', caseSensitive: false);
  static final _bare = RegExp(r'''(?:https?:)?//(?:www\.|app\.)?(?:playtomic\.(?:io|com)|anybuddyapp\.com)/[^\s"'<>)]{3,300}''',
      caseSensitive: false);

  /// Le premier lien Playtomic ou Anybuddy d'une page (liens, boutons, widgets intégrés, adresses dans le texte).
  static ClubLink? inPage(String html) {
    final text = html.replaceAll(r'\/', '/').replaceAll('&amp;', '&');
    for (final m in _href.allMatches(text)) {
      final l = ClubLinks.fromWebsite(_safe(m.group(1)!));
      if (l != null) return l;
    }
    for (final m in _bare.allMatches(text)) {
      final l = ClubLinks.fromWebsite(m.group(0)!);
      if (l != null) return l;
    }
    return null;
  }

  static String _safe(String s) {
    try {
      return Uri.decodeFull(s);
    } catch (_) {
      return s;
    }
  }

  static final _anchor = RegExp(r'''<a\s[^>]*href\s*=\s*["']([^"'#]{1,400})["'][^>]*>(.{0,200}?)</a>''',
      caseSensitive: false, dotAll: true);
  static final _bookingWords = RegExp(r'r[ée]serv|booking|book|terrains?\b|planning', caseSensitive: false);

  /// Une page « réservation » du même site (lien dont l'adresse ou le texte parle de réserver), sinon null.
  static Uri? bookingPage(String html, Uri base) {
    for (final m in _anchor.allMatches(html)) {
      final href = m.group(1)!.trim();
      final label = m.group(2)!.replaceAll(RegExp(r'<[^>]*>'), ' ');
      if (!_bookingWords.hasMatch(href) && !_bookingWords.hasMatch(label)) continue;
      final u = Uri.tryParse(href);
      if (u == null) continue;
      final target = base.resolveUri(u);
      if (target.scheme != 'http' && target.scheme != 'https') continue;
      if (_bare.hasMatch(target.toString())) continue; // lien de plateforme : déjà vu par inPage
      if (target.host.replaceFirst('www.', '') != base.host.replaceFirst('www.', '')) continue;
      if (target.path == base.path) continue;
      return target;
    }
    return null;
  }
}
