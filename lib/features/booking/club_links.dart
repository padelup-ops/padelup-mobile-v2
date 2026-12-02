import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../zone/zone_clubs.dart';
import 'anybuddy_api.dart';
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

  Map<String, ClubLink>? _links;
  Map<String, List<String>> _rejected = {};
  Map<String, int> _miss = {};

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
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_links!.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString(_rejectedKey, jsonEncode(_rejected));
    await prefs.setString(_missKey, jsonEncode(_miss));
  }

  Future<ClubLink?> get(String clubId) async {
    await _load();
    return _links![clubId];
  }

  Future<void> set(String clubId, ClubLink link) async {
    await _load();
    _links![clubId] = link;
    _miss.remove(clubId);
    await _save();
  }

  /// Lien faux (club homonyme à l'étranger, repéré à la monnaie des prix) : retiré et plus jamais proposé.
  Future<void> reject(String clubId, ClubLink link) async {
    await _load();
    _links!.remove(clubId);
    if (link.provider == BookingProvider.playtomic) _rejected.putIfAbsent(clubId, () => []).add(link.key);
    await _save();
  }

  /// Le lien d'un club : déjà connu, sinon Anybuddy (liste publique), sinon une recherche sur Playtomic.
  /// Un club introuvable n'est recherché à nouveau qu'après une semaine.
  Future<ClubLink?> resolve(ZoneClub club) async {
    await _load();
    final known = _links![club.id];
    if (known != null) return known;
    final last = _miss[club.id];
    if (last != null && DateTime.now().millisecondsSinceEpoch - last < const Duration(days: 7).inMilliseconds) return null;
    final slug = await AnybuddyApi.match(club);
    if (slug != null) {
      final l = ClubLink(BookingProvider.anybuddy, slug, slug);
      await set(club.id, l);
      return l;
    }
    try {
      final p = await PlaytomicApi.match(club, rejected: (_rejected[club.id] ?? const []).toSet());
      if (p != null) {
        final l = ClubLink(BookingProvider.playtomic, p.id, p.slug);
        await set(club.id, l);
        return l;
      }
    } on ProviderBlocked {
      return null; // pas de conclusion : on réessaiera
    }
    _miss[club.id] = DateTime.now().millisecondsSinceEpoch;
    await _save();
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
