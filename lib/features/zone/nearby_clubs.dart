import 'dart:async';

import 'package:geocoding/geocoding.dart' as geo;

import '../../services/club_service.dart';
import '../../shared/models/club_model.dart';
import 'google_places.dart';
import 'zone_clubs.dart';
import 'zone_match.dart';

typedef LatLng2 = ({double lat, double lng});

/// Listes de clubs « autour de moi » (onglet Clubs, choix du club d'un match) : les clubs du serveur, plus les clubs
/// de padel d'OpenStreetMap de la zone (embarqués dans l'app, relus en direct), sans doublon (moins de 200 m), triés
/// par distance.
///
/// Recherche : par nom, ville, rue ou code postal ; et quand le texte est un lieu (« Lille », « 59000 »), tous les
/// clubs à moins de [placeRadiusKm] de ce lieu, même si leur adresse dit « Lomme » ou « Bondues ».
class NearbyClubs {
  static const placeRadiusKm = 20.0;

  /// Liste complète, triée : par distance au lieu cherché, sinon au joueur, sinon par nom.
  static Future<List<ClubModel>> list({
    required String search,
    LatLng2? me,
    double? maxDistanceKm,
    bool? isPartner,
    double? minRating,
    bool withZone = true,
    bool withGoogle = false,
  }) async {
    final q = search.trim();
    // La recherche par nom part tout de suite au serveur, pendant que le téléphone cherche le lieu (ville, code postal).
    final byName = ClubService.instance.getClubsPaginated(
      page: 1,
      pageSize: 100,
      search: q.isNotEmpty ? q : null,
      isPartner: isPartner,
      minRating: minRating,
      lat: me?.lat,
      lng: me?.lng,
      maxDistanceKm: maxDistanceKm,
    );
    unawaited(byName.then((_) {}, onError: (_) {})); // une erreur arrive à Future.wait, jamais « non traitée »
    final place = q.isEmpty ? null : await NearbyClubs.place(q);
    // Clubs que seul Google Maps connaît (service payant, par le serveur) : autour du lieu cherché, ou du joueur
    // (avec le nom cherché). Pendant les requêtes au serveur PadelUp.
    final google = withZone && withGoogle ? _google(q, place, me) : Future.value(0);
    final responses = await Future.wait([
      byName,
      if (place != null)
        ClubService.instance.getClubsPaginated(
          page: 1,
          pageSize: 100,
          isPartner: isPartner,
          minRating: minRating,
          lat: place.lat,
          lng: place.lng,
          maxDistanceKm: placeRadiusKm,
        ),
    ]);
    final server = <ClubModel>[];
    void addServer(ClubModel c) {
      if (!server.any((s) => s.id == c.id)) server.add(c);
    }

    (responses.first['clubs'] as List<ClubModel>? ?? const []).forEach(addServer);
    if (place != null) {
      // Clubs autour du lieu cherché : le rayon est revérifié ici, au cas où le serveur ignorerait max_distance.
      for (final c in (responses.last['clubs'] as List<ClubModel>? ?? const [])) {
        if (ZoneClubService.distanceKm(place.lat, place.lng, c.latitude, c.longitude) <= placeRadiusKm) addServer(c);
      }
    }

    await google;
    final zone = withZone
        ? await zoneClubs(
            search: q, server: server, me: me, place: place, maxDistanceKm: maxDistanceKm, withGoogle: withGoogle)
        : const <ClubModel>[];
    return sortByDistance([...server, ...zone], me: me, from: place);
  }

  static Future<int> _google(String q, LatLng2? place, LatLng2? me) async {
    try {
      if (place != null) return await GooglePlaces.discover(place.lat, place.lng, radiusKm: placeRadiusKm);
      if (me == null) return 0;
      if (q.isEmpty) return await GooglePlaces.discover(me.lat, me.lng, radiusKm: 15);
      return q.length >= 3 ? await GooglePlaces.discover(me.lat, me.lng, radiusKm: 30, query: q) : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Clubs OpenStreetMap à ajouter aux clubs du serveur : ceux qui correspondent à la recherche (partout), ceux à moins
  /// de [placeRadiusKm] du lieu cherché, ou sans recherche ceux à moins de [maxDistanceKm] (150 km par défaut) du
  /// joueur ; jamais ceux déjà dans [server].
  static Future<List<ClubModel>> zoneClubs({
    required String search,
    required List<ClubModel> server,
    LatLng2? me,
    LatLng2? place,
    double? maxDistanceKm,
    int max = 300,
    bool withGoogle = false,
  }) async {
    try {
      await ZoneClubService.instance.load();
      final q = fold(search);
      final out = <ClubModel>[];
      final seen = <String>{};
      void add(ZoneClub z) {
        if (z.foundElsewhere && !withGoogle) return; // pas dans le choix du club d'un match (pas encore dans PadelUp)
        if (out.length >= max || !seen.add(z.id)) return;
        if (server.any((c) => ZoneClubService.duplicates(z, c))) return;
        final km = me == null ? 0.0 : ZoneClubService.distanceKm(me.lat, me.lng, z.latitude, z.longitude);
        out.add(z.toClubModel(distanceKm: km));
      }

      if (place != null) {
        for (final (z, _) in ZoneClubService.instance.near(place.lat, place.lng, radiusKm: placeRadiusKm, limit: max)) {
          add(z);
        }
      }
      if (q.isNotEmpty) {
        for (final z in ZoneClubService.instance.all) {
          if (fold('${z.displayName} ${z.city} ${z.street} ${z.postcode}').contains(q)) add(z);
        }
      } else if (me != null) {
        for (final (z, _) in ZoneClubService.instance.near(me.lat, me.lng, radiusKm: maxDistanceKm ?? 150, limit: max)) {
          add(z);
        }
      } else {
        ZoneClubService.instance.all.take(max).forEach(add);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static final Map<String, LatLng2?> _places = {};
  static final Map<String, DateTime> _misses = {};

  /// Le lieu que désigne le texte cherché (ville, code postal). Un code postal est d'abord cherché dans les adresses
  /// des clubs connus (sans réseau), puis par le géocodeur du téléphone (Apple ou Google, gratuit, sans clé) ; une
  /// ville, d'abord par le géocodeur, puis dans les adresses des clubs. Le lieu trouvé doit porter ce nom ou ce code
  /// postal : un nom de club ne doit pas déplacer la recherche n'importe où. Gardé pour la session.
  static Future<LatLng2?> place(String query) async {
    final q = fold(query);
    if (q.length < 3) return null;
    if (_places.containsKey(q)) return _places[q];
    final miss = _misses[q];
    if (miss != null && DateTime.now().difference(miss).inMinutes < 2) return null;
    final postcode = isPostcode(q);
    LatLng2? found = postcode ? await _placeFromClubs(q) : null;
    found ??= await _geocode(query, q);
    // Un code postal seul est ambigu pour le géocodeur (France, Allemagne, Espagne…) : on précise la France.
    if (found == null && RegExp(r'^\d{5}$').hasMatch(q)) found = await _geocode('$q, France', q);
    if (found == null && !postcode) found = await _placeFromClubs(q);
    if (_places.length > 50) _places.clear();
    if (_misses.length > 100) _misses.clear();
    // Un lieu trouvé est gardé pour la session ; un échec (pas un lieu, réseau, géocodeur saturé) deux minutes.
    if (found != null) {
      _places[q] = found;
    } else {
      _misses[q] = DateTime.now();
    }
    return found;
  }

  static bool isPostcode(String q) => RegExp(r'^\d{4,5}$').hasMatch(q.trim());

  static Future<LatLng2?> _geocode(String address, String q) async {
    try {
      final locations = await geo.locationFromAddress(address).timeout(const Duration(seconds: 6));
      for (final l in locations.take(3)) {
        final marks = await geo.placemarkFromCoordinates(l.latitude, l.longitude).timeout(const Duration(seconds: 6));
        if (marks.any((m) => placeMatches(q, [m.locality, m.subLocality, m.subAdministrativeArea, m.postalCode]))) {
          return (lat: l.latitude, lng: l.longitude);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<LatLng2?> _placeFromClubs(String q) async {
    try {
      await ZoneClubService.instance.load();
      return placeFromClubs(q, ZoneClubService.instance.all);
    } catch (_) {
      return null;
    }
  }

  /// Le lieu déduit des adresses des clubs : ceux qui ont ce code postal (« 59000 ») ou cette ville (« Lille »). Si
  /// des villes homonymes sont loin l'une de l'autre, on garde le groupe le plus fourni (clubs à moins de 30 km).
  static LatLng2? placeFromClubs(String query, Iterable<ZoneClub> clubs) {
    String bare(String s) => fold(s).replaceAll(RegExp(r"[\s\-'’]+"), '');
    final q = fold(query);
    final postcode = isPostcode(q);
    final b = bare(q);
    if (b.length < 3) return null;
    final hits = [
      for (final z in clubs)
        if (postcode ? z.postcode.replaceAll(' ', '') == q : (z.city.isNotEmpty && bare(z.city) == b)) z,
    ];
    if (hits.isEmpty) return null;
    List<ZoneClub> around(ZoneClub a) =>
        [for (final h in hits) if (ZoneClubService.distanceKm(a.latitude, a.longitude, h.latitude, h.longitude) <= 30) h];
    var group = around(hits.first);
    for (final a in hits.skip(1)) {
      final g = around(a);
      if (g.length > group.length) group = g;
    }
    return (
      lat: group.map((z) => z.latitude).reduce((a, c) => a + c) / group.length,
      lng: group.map((z) => z.longitude).reduce((a, c) => a + c) / group.length,
    );
  }

  /// Le texte (déjà simplifié par [fold]) désigne-t-il ce lieu ? « lille » pour Lille, « 59000 » pour son code postal,
  /// « villeneuve d'ascq » pour Villeneuve-d'Ascq.
  static bool placeMatches(String q, List<String?> names) {
    String bare(String s) => fold(s).replaceAll(RegExp(r"[\s\-'’]+"), '');
    final b = bare(q);
    if (b.isEmpty) return false;
    for (final n in names) {
      if (n == null || n.trim().isEmpty) continue;
      final nb = bare(n);
      if (nb == b || (b.length >= 4 && nb.startsWith(b))) return true;
    }
    return false;
  }

  /// Par distance à [from] (le lieu cherché) ou au joueur ; la distance affichée reste celle du joueur. Sans position,
  /// par nom.
  static List<ClubModel> sortByDistance(List<ClubModel> clubs, {LatLng2? me, LatLng2? from}) {
    final withKm = [
      for (final c in clubs)
        me != null && c.distance <= 0 ? c.withDistance(ZoneClubService.distanceKm(me.lat, me.lng, c.latitude, c.longitude)) : c,
    ];
    final origin = from ?? me;
    if (origin == null) {
      return withKm..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    double key(ClubModel c) =>
        from == null ? c.distance : ZoneClubService.distanceKm(origin.lat, origin.lng, c.latitude, c.longitude);
    return withKm..sort((a, b) => key(a).compareTo(key(b)));
  }

  /// Clubs ajoutés à OpenStreetMap depuis la construction de l'app : la zone autour du joueur (environ 110 × 110 km)
  /// est relue en direct. Répond le nombre de nouveaux clubs.
  static Future<int> refreshAround(double lat, double lng) async {
    try {
      return await ZoneClubService.instance.refreshArea(south: lat - 0.5, west: lng - 0.7, north: lat + 0.5, east: lng + 0.7);
    } catch (_) {
      return 0;
    }
  }

  /// Le club à utiliser pour un match : un club du serveur tel quel ; un club OpenStreetMap est d'abord ajouté au
  /// serveur (`POST /clubs/from-osm/`), qui renvoie le club PadelUp correspondant. Lève [ZoneMatchException].
  static Future<ClubModel> forMatch(ClubModel club) async {
    if (!ZoneClub.isZoneId(club.id)) return club;
    final zone = ZoneClubService.instance.byId(club.id);
    if (zone == null) throw const ZoneMatchException('Club introuvable. Réessaie dans un instant.');
    if (zone.foundElsewhere) throw const ZoneMatchException(ZoneMatch.googleOnly);
    return ZoneMatch.register(zone);
  }

  /// Minuscules sans accents, pour la recherche.
  static String fold(String s) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : (ch == 'œ' ? 'oe' : (ch == 'æ' ? 'ae' : ch)));
    }
    return b.toString().trim();
  }
}
