import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../zone/google_places.dart';
import '../zone/zone_clubs.dart';
import 'anybuddy_api.dart';
import 'booking_info.dart';
import 'booking_models.dart';
import 'club_site_links.dart';
import 'playtomic_api.dart';

/// Le lien d'un club de la carte vers Playtomic ou Anybuddy, retrouvé une fois puis gardé sur le téléphone.
class ClubLink {
  final BookingProvider provider;
  final String key; // Playtomic : identifiant du club ; Anybuddy : slug
  final String slug; // page du club (Playtomic : playtomic.com/clubs/<slug>)

  const ClubLink(this.provider, this.key, this.slug);

  /// Page Playtomic du club seulement (sans son identifiant) : ses créneaux se voient sur Playtomic, pas dans l'app.
  bool get pageOnly => provider == BookingProvider.playtomic && key.isEmpty;

  Map<String, dynamic> toJson() => {'p': provider.name, 'k': key, 's': slug};

  static ClubLink? fromJson(dynamic o) {
    if (o is! Map) return null;
    final p = BookingProvider.values.where((v) => v.name == o['p']).firstOrNull;
    if (p == null) return null;
    return ClubLink(p, (o['k'] ?? '').toString(), (o['s'] ?? '').toString());
  }
}

class ClubLinks {
  ClubLinks._();
  static final ClubLinks instance = ClubLinks._();

  static const _key = 'zone.clubLinks.v1';
  static const _rejectedKey = 'zone.playtomicRejected.v1';
  // v2 : les clubs notés introuvables avant la lecture des sites (recherche Playtomic sans résultat) sont revus.
  static const _missKey = 'zone.linkMiss.v2';
  static const _siteMissKey = 'zone.siteLinkMiss.v1';

  Map<String, ClubLink>? _links;
  Map<String, List<String>> _rejected = {};
  Map<String, int> _miss = {};
  Map<String, int> _siteMiss = {};

  static Map<String, int> _times(String? raw) =>
      raw == null ? {} : (jsonDecode(raw) as Map).map((k, v) => MapEntry(k.toString(), (v as num).toInt()));

  Future<void> _load() async {
    if (_links != null) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final map = <String, ClubLink>{};
    if (raw != null) {
      (jsonDecode(raw) as Map).forEach((k, v) {
        final l = ClubLink.fromJson(v);
        if (l != null) map[k.toString()] = l;
      });
    }
    _links = map;
    final rej = prefs.getString(_rejectedKey);
    if (rej != null) {
      _rejected = (jsonDecode(rej) as Map).map((k, v) => MapEntry(k.toString(), (v as List).map((e) => e.toString()).toList()));
    }
    _miss = _times(prefs.getString(_missKey));
    _siteMiss = _times(prefs.getString(_siteMissKey));
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_links!.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString(_rejectedKey, jsonEncode(_rejected));
    await prefs.setString(_missKey, jsonEncode(_miss));
    await prefs.setString(_siteMissKey, jsonEncode(_siteMiss));
  }

  /// Tous les liens retrouvés sur ce téléphone (club → lien).
  Future<Map<String, ClubLink>> known() async {
    await _load();
    return Map.unmodifiable(_links!);
  }

  Future<ClubLink?> get(String clubId) async {
    await _load();
    return _links![clubId];
  }

  Future<void> set(String clubId, ClubLink link) async {
    await _load();
    _links![clubId] = link;
    _miss.remove(clubId);
    _siteMiss.remove(clubId);
    await _save();
  }

  // ── Lien « Réserver » lu sur le site du club ─────────────────────────────────────────────────────────────────

  static const _siteRetry = Duration(days: 30);

  /// Le site de ce club est-il à lire ? Pas s'il est déjà relié, ni si son site a été lu sans lien ce mois-ci.
  Future<bool> siteToCheck(String clubId) async {
    await _load();
    if (_links!.containsKey(clubId)) return false;
    final last = _siteMiss[clubId];
    return last == null || DateTime.now().millisecondsSinceEpoch - last >= _siteRetry.inMilliseconds;
  }

  /// Le lien Playtomic ou Anybuddy du site d'un club (bouton « Réserver »), gardé ; un site sans lien n'est relu
  /// qu'après un mois. Un site injoignable n'est pas noté (on réessaiera).
  Future<ClubLink?> fromClubSite(String clubId, Iterable<String> websites) async {
    if (!await siteToCheck(clubId)) return _links![clubId];
    var read = false;
    for (final w in websites.toSet()) {
      final r = await ClubSiteLinks.find(w);
      if (r.read) read = true;
      final l = r.link;
      if (l != null && !(_rejected[clubId] ?? const []).contains(l.key)) {
        await set(clubId, l);
        return l;
      }
    }
    if (read) {
      _siteMiss[clubId] = DateTime.now().millisecondsSinceEpoch;
      await _save();
    }
    return null;
  }

  /// Lien faux (club homonyme à l'étranger, repéré à la monnaie des prix) : retiré et plus jamais proposé.
  Future<void> reject(String clubId, ClubLink link) async {
    await _load();
    _links!.remove(clubId);
    if (link.provider == BookingProvider.playtomic) _rejected.putIfAbsent(clubId, () => []).add(link.key);
    await _save();
  }

  /// Le lien d'un club : déjà connu ; sinon l'adresse du site du club quand elle mène à sa page Playtomic ou Anybuddy
  /// (site d'OpenStreetMap, ou de Google Maps si la fiche Google du club vient d'être lue) ; sinon le lien donné par
  /// les joueurs ; sinon Anybuddy (liste publique) ; sinon le bouton « Réserver » du site du club. Un club sans lien
  /// n'est recherché à nouveau qu'après une semaine. Rien n'est demandé à Playtomic.
  Future<ClubLink?> resolve(ZoneClub club) async {
    await _load();
    final known = _links![club.id];
    if (known != null) return known;
    var fromSite = fromWebsite(club.website);
    if (fromSite == null) {
      final google = await GooglePlaces.pendingFor(club.id);
      if (google != null) fromSite = fromWebsite(google.website);
    }
    if (fromSite != null && !(_rejected[club.id] ?? const []).contains(fromSite.key)) {
      await set(club.id, fromSite);
      return fromSite;
    }
    // Lien donné par un joueur (« Comment réserver ici ? »), le plus confirmé d'abord.
    final shared = await BookingInfoService.forClub(club.osmId);
    final fromPlayers = shared
        ?.map((a) => a.link)
        .whereType<ClubLink>()
        .where((l) => !(_rejected[club.id] ?? const []).contains(l.key))
        .firstOrNull;
    if (fromPlayers != null) {
      await set(club.id, fromPlayers);
      return fromPlayers;
    }
    final last = _miss[club.id];
    if (last != null && DateTime.now().millisecondsSinceEpoch - last < const Duration(days: 7).inMilliseconds) return null;
    final slug = await AnybuddyApi.match(club);
    if (slug != null) {
      final l = ClubLink(BookingProvider.anybuddy, slug, slug);
      await set(club.id, l);
      return l;
    }
    if (club.website.isNotEmpty) {
      final l = await fromClubSite(club.id, [club.website]);
      if (l != null) return l;
    }
    _miss[club.id] = DateTime.now().millisecondsSinceEpoch;
    await _save();
    return null;
  }

  static const _uuid = r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}';
  static final _anybuddyRe = RegExp(r'anybuddyapp\.com/(?:[a-z]{2}/)?club/([a-z0-9][a-z0-9-]{1,120})');
  static final _playtomicFullRe = RegExp('playtomic\\.(?:io|com)/(?:clubs/)?([a-z0-9][a-z0-9-]{1,120})/($_uuid)');
  static final _playtomicIdRe = RegExp('playtomic\\.(?:io|com)/(?:clubs|tenant|tenants|t)/($_uuid)');
  static final _playtomicSlugRe = RegExp(r'playtomic\.com/clubs/([a-z0-9][a-z0-9-]{1,120})');

  /// Lien lu dans une adresse (site d'un club, lien de réservation, lien donné par un joueur) :
  ///   - `anybuddyapp.com/fr/club/<slug>` ;
  ///   - `playtomic.io/<slug>/<identifiant>` (lien de partage de Playtomic : tout ce qu'il faut) ;
  ///   - `playtomic.io/clubs/<identifiant>` (identifiant seul : créneaux lisibles, la page s'ouvre par lui) ;
  ///   - `playtomic.com/clubs/<slug>` (page du club seule : le club est sur Playtomic, ses créneaux s'y voient).
  static ClubLink? fromWebsite(String url) {
    final u = url.trim().toLowerCase().replaceAll(r'\/', '/');
    if (u.isEmpty) return null;
    final any = _anybuddyRe.firstMatch(u);
    if (any != null) return ClubLink(BookingProvider.anybuddy, any.group(1)!, any.group(1)!);
    final id = _playtomicIdRe.firstMatch(u);
    if (id != null) return ClubLink(BookingProvider.playtomic, id.group(1)!, id.group(1)!);
    final pt = _playtomicFullRe.firstMatch(u);
    if (pt != null && !PlaytomicApi.isTenantId(pt.group(1)!)) {
      return ClubLink(BookingProvider.playtomic, pt.group(2)!, pt.group(1)!);
    }
    final slug = _playtomicSlugRe.firstMatch(u);
    if (slug != null && !PlaytomicApi.isTenantId(slug.group(1)!)) {
      return ClubLink(BookingProvider.playtomic, '', slug.group(1)!);
    }
    return null;
  }

  /// Les créneaux d'un jour pour un club relié ; un lien qui mène à un club à l'étranger (autre monnaie) est retiré.
  Future<List<BookingSlot>> slots(ZoneClub club, ClubLink link, DateTime day) async {
    switch (link.provider) {
      case BookingProvider.playtomic:
        if (link.pageOnly) {
          throw const ProviderUnavailable('Ce club réserve sur Playtomic : ses créneaux s\'affichent sur sa page Playtomic.');
        }
        final read = await PlaytomicApi.slots(link.key, day);
        if (read.any((s) => !club.expectedCurrencies.contains(s.currency))) {
          await reject(club.id, link);
          throw const ProviderUnavailable('Ce club était relié par erreur à un club Playtomic à l\'étranger : lien retiré.');
        }
        return read;
      case BookingProvider.anybuddy:
        return AnybuddyApi.slots(link.key, day);
    }
  }
}
