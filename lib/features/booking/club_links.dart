import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../zone/google_places.dart';
import '../zone/zone_clubs.dart';
import 'anybuddy_api.dart';
import 'booking_info.dart';
import 'booking_models.dart';
import 'playtomic_api.dart';

/// Le lien d'un club de la carte vers Playtomic ou Anybuddy, retrouvé une fois puis gardé sur le téléphone.
class ClubLink {
  final BookingProvider provider;
  final String key; // Playtomic : identifiant du club ; Anybuddy : slug
  final String slug; // page du club (Playtomic : playtomic.com/clubs/<slug>)

  const ClubLink(this.provider, this.key, this.slug);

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
  static const _missKey = 'zone.linkMiss.v1';
  static const _ptMissKey = 'zone.playtomicMiss.v1';
  static const _ptBlockedKey = 'zone.playtomicBlocked.v1';

  Map<String, ClubLink>? _links;
  Map<String, List<String>> _rejected = {};
  Map<String, int> _miss = {};
  Map<String, int> _ptMiss = {};
  int _ptBlocked = 0;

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
    final miss = prefs.getString(_missKey);
    if (miss != null) _miss = (jsonDecode(miss) as Map).map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    final ptMiss = prefs.getString(_ptMissKey);
    if (ptMiss != null) _ptMiss = (jsonDecode(ptMiss) as Map).map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    _ptBlocked = prefs.getInt(_ptBlockedKey) ?? 0;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_links!.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString(_rejectedKey, jsonEncode(_rejected));
    await prefs.setString(_missKey, jsonEncode(_miss));
    await prefs.setString(_ptMissKey, jsonEncode(_ptMiss));
    await prefs.setInt(_ptBlockedKey, _ptBlocked);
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
    _ptMiss.remove(clubId);
    await _save();
  }

  // ── Recherche des clubs de la carte sur Playtomic (onglet Playtomic) ───────────────────────────────────────────

  static const _ptRetry = Duration(days: 7);
  static const _ptPause = Duration(hours: 24);

  /// Playtomic a refusé une recherche (403/429) il y a moins de 24 h : on ne lui demande plus rien d'ici là.
  Future<bool> playtomicPaused() async {
    await _load();
    return DateTime.now().millisecondsSinceEpoch - _ptBlocked < _ptPause.inMilliseconds;
  }

  Future<void> playtomicBlocked() async {
    await _load();
    _ptBlocked = DateTime.now().millisecondsSinceEpoch;
    await _save();
  }

  /// Ce club peut-il être cherché sur Playtomic ? Pas s'il est déjà relié, ni s'il n'y a pas été trouvé cette semaine.
  Future<bool> playtomicToSearch(String clubId) async {
    await _load();
    if (_links!.containsKey(clubId)) return false;
    final last = _ptMiss[clubId];
    return last == null || DateTime.now().millisecondsSinceEpoch - last >= _ptRetry.inMilliseconds;
  }

  Future<void> playtomicMiss(String clubId) async {
    await _load();
    _ptMiss[clubId] = DateTime.now().millisecondsSinceEpoch;
    await _save();
  }

  /// Les clubs Playtomic écartés pour ce club (homonymes à l'étranger).
  Future<Set<String>> rejectedFor(String clubId) async {
    await _load();
    return (_rejected[clubId] ?? const []).toSet();
  }

  /// Lien faux (club homonyme à l'étranger, repéré à la monnaie des prix) : retiré et plus jamais proposé.
  Future<void> reject(String clubId, ClubLink link) async {
    await _load();
    _links!.remove(clubId);
    if (link.provider == BookingProvider.playtomic) _rejected.putIfAbsent(clubId, () => []).add(link.key);
    await _save();
  }

  /// Le lien d'un club : déjà connu ; sinon le site du club quand il mène à sa page Playtomic ou Anybuddy (site
  /// d'OpenStreetMap, ou de Google Maps si la fiche Google du club vient d'être lue) ; sinon le lien donné par les
  /// joueurs ; sinon Anybuddy (liste publique), sinon une recherche sur Playtomic. Un club introuvable n'est recherché à nouveau qu'après une semaine.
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
    if (await playtomicPaused()) return null; // Playtomic a refusé récemment : pas de conclusion, on réessaiera
    try {
      final p = await PlaytomicApi.match(club, rejected: (_rejected[club.id] ?? const []).toSet());
      if (p != null) {
        final l = ClubLink(BookingProvider.playtomic, p.id, p.slug);
        await set(club.id, l);
        return l;
      }
    } on ProviderBlocked {
      await playtomicBlocked();
      return null; // pas de conclusion : on réessaiera
    }
    _miss[club.id] = DateTime.now().millisecondsSinceEpoch;
    await _save();
    return null;
  }

  /// Lien lu dans l'adresse du site d'un club : `anybuddyapp.com/fr/club/<slug>`, ou
  /// `playtomic.io/<slug>/<identifiant>` (Playtomic a besoin des deux).
  static ClubLink? fromWebsite(String url) {
    final u = url.trim().toLowerCase();
    if (u.isEmpty) return null;
    final any = RegExp(r'anybuddyapp\.com/(?:[a-z]{2}/)?club/([a-z0-9][a-z0-9-]{1,120})').firstMatch(u);
    if (any != null) return ClubLink(BookingProvider.anybuddy, any.group(1)!, any.group(1)!);
    final pt = RegExp(r'playtomic\.(?:io|com)/(?:clubs/)?([a-z0-9][a-z0-9-]{1,120})/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})')
        .firstMatch(u);
    if (pt != null) return ClubLink(BookingProvider.playtomic, pt.group(2)!, pt.group(1)!);
    return null;
  }

  /// Les créneaux d'un jour pour un club relié ; un lien qui mène à un club à l'étranger (autre monnaie) est retiré.
  Future<List<BookingSlot>> slots(ZoneClub club, ClubLink link, DateTime day) async {
    switch (link.provider) {
      case BookingProvider.playtomic:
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
