import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../../shared/models/club_model.dart';

/// Un club de padel de la zone PadelUp, tiré d'OpenStreetMap (© contributeurs OpenStreetMap, licence ODbL).
///
/// Zone : France, Belgique, Suisse, pays frontaliers de la France, Maroc, Algérie et Tunisie. Ces clubs ne sont pas
/// des clubs partenaires PadelUp : ils s'affichent sur la carte, et leurs créneaux se réservent sur Playtomic ou
/// Anybuddy quand le club y est.
class ZoneClub {
  final String osmId;
  final String name;
  final double latitude;
  final double longitude;
  final int courts;
  final int indoor;
  final int outdoor;
  final String city;
  final String postcode;
  final String street;
  final String country;
  final String website;
  final String phone;
  final String email;
  final String openingHours;

  const ZoneClub({
    required this.osmId,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.courts = 0,
    this.indoor = 0,
    this.outdoor = 0,
    this.city = '',
    this.postcode = '',
    this.street = '',
    this.country = '',
    this.website = '',
    this.phone = '',
    this.email = '',
    this.openingHours = '',
  });

  /// Identifiant dans l'app : « osm:node/123 », pour ne jamais le confondre avec un club du serveur.
  String get id => '$idPrefix$osmId';
  static const idPrefix = 'osm:';
  static bool isZoneId(String id) => id.startsWith(idPrefix);

  String get displayName => name.isEmpty ? 'Terrains de padel' : name;

  /// Installation du Recensement des équipements sportifs (« res/I595080012 », ministère des Sports, Licence
  /// Ouverte 2.0), ajoutée au fichier embarqué quand OpenStreetMap ne la connaît pas. Les autres viennent d'OSM.
  bool get fromRecensement => osmId.startsWith('res/');

  /// Centre de padel du répertoire Sirene (`sirene/<siret>`, INSEE, Licence Ouverte 2.0) : établissement d'une
  /// société de padel, à l'adresse déclarée par l'exploitant, absent d'OpenStreetMap et du recensement.
  bool get fromSirene => osmId.startsWith('sirene/');

  /// Club d'une source ouverte française, remplacé par le club OpenStreetMap du même lieu dès qu'OSM le connaît.
  bool get fromOpenDataFr => fromRecensement || fromSirene;

  /// Club trouvé par Google Maps (`google/<identifiant du lieu>`) : gardé en mémoire le temps de la session
  /// seulement (les conditions de Google interdisent de garder ses données), jamais dans le fichier embarqué.
  bool get fromGoogle => osmId.startsWith('google/');

  /// Club trouvé sur Playtomic (`playtomic/<identifiant>`), onglet Playtomic de la carte : gardé 3 jours sur le
  /// téléphone, jamais dans le fichier embarqué. Son site est sa page Playtomic (créneaux, réservation).
  bool get fromPlaytomic => osmId.startsWith('playtomic/');

  /// Club que seuls Google Maps ou Playtomic connaissent : pas encore dans PadelUp (pas de match possible).
  bool get foundElsewhere => fromGoogle || fromPlaytomic;

  /// Identifiant Google du lieu, pour un club trouvé par Google Maps.
  String get googlePlaceId => fromGoogle ? osmId.substring('google/'.length) : '';

  /// Club remplacé par le club OpenStreetMap du même lieu dès qu'OSM le connaît.
  bool get replaceableByOsm => fromOpenDataFr || fromGoogle || fromPlaytomic;

  /// Le nom parle de padel (« Padel Station », « Tennis Padel Club »…).
  static bool namesPadel(String name) => RegExp(r'p[aá]d+e?l|paddle', caseSensitive: false).hasMatch(name);

  /// Club trouvé par Google dont le nom ne parle pas de padel (souvent un club de tennis) : Google le relie au padel,
  /// mais rien ne garantit qu'il y ait des terrains.
  bool get padelUnconfirmed => fromGoogle && !namesPadel(name);

  /// Mention de la source, sur la fiche du club.
  String get sourceNotice => fromRecensement
      ? 'Club repéré dans le Recensement des équipements sportifs (ministère des Sports, Licence Ouverte 2.0).'
      : fromSirene
          ? 'Club repéré dans le répertoire Sirene (INSEE, Licence Ouverte 2.0), à l\'adresse déclarée par l\'exploitant.'
          : fromPlaytomic
              ? 'Club trouvé sur Playtomic.'
              : fromGoogle
              ? (padelUnconfirmed
                  ? 'Le padel n\'y est pas confirmé : renseigne-toi auprès du club. Infos : Google Maps.'
                  : 'Infos : Google Maps.')
              : 'Club repéré sur OpenStreetMap (© contributeurs OpenStreetMap, ODbL).';

  /// Les infos lues en direct sur OpenStreetMap complètent celles du fichier embarqué, sans effacer ce qui manque.
  /// [takeId] : le club lu en direct remplace celui-ci (club du recensement ou de Sirene que OSM connaît maintenant).
  ZoneClub mergedWith(ZoneClub fresh, {bool takeId = false}) => ZoneClub(
        osmId: takeId ? fresh.osmId : osmId,
        name: fresh.name.isNotEmpty ? fresh.name : name,
        latitude: fresh.latitude,
        longitude: fresh.longitude,
        courts: math.max(courts, fresh.courts),
        indoor: math.max(indoor, fresh.indoor),
        outdoor: math.max(outdoor, fresh.outdoor),
        city: fresh.city.isNotEmpty ? fresh.city : city,
        postcode: fresh.postcode.isNotEmpty ? fresh.postcode : postcode,
        street: fresh.street.isNotEmpty ? fresh.street : street,
        country: fresh.country.isNotEmpty ? fresh.country : country,
        website: fresh.website.isNotEmpty ? fresh.website : website,
        phone: fresh.phone.isNotEmpty ? fresh.phone : phone,
        email: fresh.email.isNotEmpty ? fresh.email : email,
        openingHours: fresh.openingHours.isNotEmpty ? fresh.openingHours : openingHours,
      );

  String get address {
    final town = [postcode, city].where((s) => s.isNotEmpty).join(' ');
    return [street, town].where((s) => s.isNotEmpty).join(', ');
  }

  /// Monnaies possibles des prix d'un club de la zone (l'euro partout, sauf Suisse, Maroc, Algérie, Tunisie).
  Set<String> get expectedCurrencies {
    switch (country.toUpperCase()) {
      case 'CH':
        return {'CHF', 'EUR'};
      case 'MA':
        return {'MAD', 'EUR'};
      case 'DZ':
        return {'DZD', 'EUR'};
      case 'TN':
        return {'TND', 'EUR'};
      case '':
        return {'EUR', 'CHF', 'MAD', 'DZD', 'TND'};
      default:
        return {'EUR'};
    }
  }

  /// Le même club, sous la forme qu'utilisent la carte et les listes de l'app.
  ClubModel toClubModel({double distanceKm = 0}) {
    return ClubModel(
      id: id,
      name: displayName,
      address: address,
      latitude: latitude,
      longitude: longitude,
      images: const [],
      rating: 0,
      reviewCount: 0,
      courts: const [],
      openingHours: const {},
      amenities: [
        if (indoor > 0) 'Intérieur',
        if (outdoor > 0) 'Extérieur',
      ],
      contact: ContactInfo(
        phone: phone,
        email: email,
        website: website.isEmpty ? null : website,
        reservationLink: null,
      ),
      priceRange: PriceRange(min: 0, max: 0, currency: 'EUR'),
      isPartner: false,
      distance: distanceKm,
      knownCourts: courts,
    );
  }
}

/// Les clubs de la zone, embarqués dans l'app (assets/data/clubs-zone.json, format compact : une liste de champs
/// puis une ligne par club). Ils s'affichent tout de suite, même hors ligne.
class ZoneClubService {
  ZoneClubService._();
  static final ZoneClubService instance = ZoneClubService._();

  static const asset = 'assets/data/clubs-zone.json';

  List<ZoneClub> _clubs = const [];
  final Map<String, ZoneClub> _byId = {};
  Future<void>? _loading;

  List<ZoneClub> get all => _clubs;
  bool get isLoaded => _clubs.isNotEmpty;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString(asset);
      final clubs = await compute(parseCompact, raw);
      _clubs = clubs;
      _byId
        ..clear()
        ..addEntries(clubs.map((c) => MapEntry(c.id, c)));
    } catch (e) {
      debugPrint('Clubs de la zone illisibles : $e');
    }
  }

  ZoneClub? byId(String id) => _byId[id];

  /// Ajoute des clubs trouvés ailleurs (Google Maps), en mémoire seulement : ceux qu'on connaît déjà (moins de 200 m,
  /// ou même nom à moins d'1 km) sont ignorés. Répond le nombre de clubs ajoutés.
  int addFound(Iterable<ZoneClub> found) {
    var added = 0;
    final list = List<ZoneClub>.of(_clubs);
    for (final c in found) {
      if (_byId.containsKey(c.id)) continue;
      final name = _nameKey(c.name);
      final known = list.any((x) {
        final d = distanceKm(x.latitude, x.longitude, c.latitude, c.longitude);
        return d < 0.2 || (d < 1 && name.isNotEmpty && _nameKey(x.name) == name);
      });
      if (known) continue;
      list.add(c);
      _byId[c.id] = c;
      added++;
    }
    if (added > 0) _clubs = list;
    return added;
  }

  static String _nameKey(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Zones déjà actualisées en direct (clé : carré d'environ 5 km), avec l'heure : au plus une fois toutes les 10 min.
  final Map<String, DateTime> _liveRefreshed = {};
  final Set<String> _refreshing = {};

  /// Mise à jour en direct de la zone affichée sur la carte, par l'API publique d'OpenStreetMap (Overpass) : les
  /// clubs ajoutés à OpenStreetMap depuis la construction de l'app apparaissent, et les infos des autres sont
  /// complétées. Seulement quand la carte montre une zone assez petite (une ville, un département). Répond le nombre
  /// de nouveaux clubs (0 en cas d'échec : l'app garde les clubs embarqués).
  Future<int> refreshArea({required double south, required double west, required double north, required double east}) async {
    await load();
    if (north - south > 1.2 || east - west > 1.6 || north <= south || east <= west) return 0;
    final key = '${((south + north) / 2 * 20).floor()}:${((west + east) / 2 * 20).floor()}';
    final last = _liveRefreshed[key];
    if (_refreshing.contains(key) || (last != null && DateTime.now().difference(last).inMinutes < 10)) return 0;
    _refreshing.add(key);
    try {
      final fresh = await Overpass.clubs(south: south, west: west, north: north, east: east);
      var added = 0;
      final list = List<ZoneClub>.of(_clubs);
      for (final c in fresh) {
        final old = _byId[c.id];
        if (old == null) {
          // Lieu que seuls le recensement ou Sirene connaissaient : le club OpenStreetMap le remplace, complété de ce
          // qui lui manque (même règle que pour le fichier embarqué).
          final twin = list.indexWhere(
              (x) => x.replaceableByOsm && distanceKm(x.latitude, x.longitude, c.latitude, c.longitude) < 0.3);
          if (twin >= 0) {
            final merged = list[twin].mergedWith(c, takeId: true);
            _byId.remove(list[twin].id);
            list[twin] = merged;
            _byId[merged.id] = merged;
            continue;
          }
          list.add(c);
          _byId[c.id] = c;
          added++;
        } else {
          final merged = old.mergedWith(c);
          _byId[c.id] = merged;
          final i = list.indexWhere((x) => x.id == c.id);
          if (i >= 0) list[i] = merged;
        }
      }
      _clubs = list;
      _liveRefreshed[key] = DateTime.now();
      return added;
    } catch (e) {
      debugPrint('OpenStreetMap indisponible, clubs embarqués gardés : $e');
      return 0;
    } finally {
      _refreshing.remove(key);
    }
  }

  /// Les clubs les plus proches d'un point, dans un rayon (km).
  List<(ZoneClub, double)> near(double lat, double lon, {double radiusKm = 60, int limit = 300}) {
    final out = <(ZoneClub, double)>[];
    // Pré-filtre rapide sur un carré, puis distance exacte.
    final dLat = radiusKm / 111.0;
    final dLon = radiusKm / (111.0 * math.max(0.2, math.cos(lat * math.pi / 180)));
    for (final c in _clubs) {
      if ((c.latitude - lat).abs() > dLat || (c.longitude - lon).abs() > dLon) continue;
      final d = distanceKm(lat, lon, c.latitude, c.longitude);
      if (d <= radiusKm) out.add((c, d));
    }
    out.sort((a, b) => a.$2.compareTo(b.$2));
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Lit le fichier compact : {"fields": ["id","name","lat",...], "clubs": [[...], ...]}.
  static List<ZoneClub> parseCompact(String raw) {
    final root = jsonDecode(raw);
    if (root is! Map<String, dynamic>) return const [];
    final fields = (root['fields'] as List?)?.cast<String>() ?? const <String>[];
    final rows = root['clubs'] as List? ?? const [];
    int? idx(String name) {
      final i = fields.indexOf(name);
      return i < 0 ? null : i;
    }

    final iId = idx('id'), iName = idx('name'), iLat = idx('lat'), iLon = idx('lon'), iCourts = idx('courts');
    final iIn = idx('indoor'), iOut = idx('outdoor'), iCity = idx('city'), iPost = idx('postcode');
    final iStreet = idx('street'), iCountry = idx('country'), iWeb = idx('website'), iPhone = idx('phone');
    final iMail = idx('email'), iHours = idx('opening_hours');

    String str(List row, int? i) => (i != null && i < row.length && row[i] is String) ? row[i] as String : '';
    double? number(List row, int? i) => (i != null && i < row.length && row[i] is num) ? (row[i] as num).toDouble() : null;

    final out = <ZoneClub>[];
    for (final r in rows) {
      if (r is! List) continue;
      final lat = number(r, iLat), lon = number(r, iLon);
      if (lat == null || lon == null) continue;
      out.add(ZoneClub(
        osmId: str(r, iId),
        name: str(r, iName),
        latitude: lat,
        longitude: lon,
        courts: number(r, iCourts)?.round() ?? 0,
        indoor: number(r, iIn)?.round() ?? 0,
        outdoor: number(r, iOut)?.round() ?? 0,
        city: str(r, iCity),
        postcode: str(r, iPost),
        street: str(r, iStreet),
        country: str(r, iCountry),
        website: str(r, iWeb),
        phone: str(r, iPhone),
        email: str(r, iMail),
        openingHours: str(r, iHours),
      ));
    }
    return out;
  }

  /// Distance à vol d'oiseau (km).
  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180, dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) * math.cos(lat2 * math.pi / 180) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }

  /// Un club de la zone fait doublon avec un club du serveur s'il est à moins de 200 m.
  static bool duplicates(ZoneClub z, ClubModel c) => distanceKm(z.latitude, z.longitude, c.latitude, c.longitude) < 0.2;
}

/// L'API publique d'OpenStreetMap (Overpass), avec deux serveurs de secours. Même requête et même regroupement que
/// le fichier embarqué (padelup/tools/zone_clubs.py) et que PadelUp Neo : tout ce qui porte l'étiquette sport=padel.
class Overpass {
  static const mirrors = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  static String query(double south, double west, double north, double east) {
    String f(double v) => v.toStringAsFixed(5);
    return '[out:json][timeout:25];nwr["sport"~"(^|;)padel(;|\$)"](${f(south)},${f(west)},${f(north)},${f(east)});out center tags;';
  }

  static Future<List<ZoneClub>> clubs({required double south, required double west, required double north, required double east}) async {
    Object lastError = 'aucun serveur';
    for (final mirror in mirrors) {
      try {
        final r = await http
            .post(Uri.parse(mirror), body: {'data': query(south, west, north, east)})
            .timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) {
          lastError = 'HTTP ${r.statusCode}';
          continue;
        }
        final root = jsonDecode(utf8.decode(r.bodyBytes));
        final elements = (root is Map ? root['elements'] : null) as List? ?? const [];
        return group(elements.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Overpass : $lastError');
  }

  /// Les terrains (leisure=pitch) rejoignent le lieu nommé le plus proche (300 m) ; sans lieu, ils forment un club.
  static List<ZoneClub> group(List<Map<String, dynamic>> elements) {
    final venues = <_Venue>[];
    final pitches = <(double, double, Map<String, String>, String)>[];
    for (final el in elements) {
      final type = el['type']?.toString(), id = el['id'];
      if (type == null || id == null) continue;
      final tags = <String, String>{
        for (final e in ((el['tags'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString(),
      };
      final center = el['center'] as Map?;
      final lat = (el['lat'] ?? center?['lat']) as num?, lon = (el['lon'] ?? center?['lon']) as num?;
      if (lat == null || lon == null || tags['access'] == 'private' || tags['access'] == 'no') continue;
      final osm = '$type/$id';
      if (tags['leisure'] == 'pitch') {
        pitches.add((lat.toDouble(), lon.toDouble(), tags, osm));
      } else {
        venues.add(_Venue(_club(osm, lat.toDouble(), lon.toDouble(), tags)));
      }
    }
    for (final (lat, lon, tags, osm) in pitches) {
      int? best;
      var bestKm = 0.3;
      for (var i = 0; i < venues.length; i++) {
        final d = ZoneClubService.distanceKm(lat, lon, venues[i].club.latitude, venues[i].club.longitude);
        if (d < bestKm) {
          best = i;
          bestKm = d;
        }
      }
      final index = best ?? (venues..add(_Venue(_club(osm, lat, lon, tags)))).length - 1;
      final v = venues[index];
      if (v.name.isEmpty) v.name = tags['name'] ?? '';
      if (v.city.isEmpty) v.city = tags['addr:city'] ?? '';
      v.courts += int.tryParse(tags['courts'] ?? '') ?? 1;
      if (tags['indoor'] == 'yes' || tags['covered'] == 'yes') {
        v.indoor++;
      } else if (tags['indoor'] == 'no' || tags['covered'] == 'no') {
        v.outdoor++;
      }
    }
    return [
      for (final v in venues)
        if (v.courts > 0 || v.name.isNotEmpty) v.build(),
    ];
  }

  static ZoneClub _club(String osm, double lat, double lon, Map<String, String> tags) {
    var website = (tags['website'] ?? tags['contact:website'] ?? tags['url'] ?? '').split(';').first.trim();
    if (website.isNotEmpty && !website.startsWith('http')) website = 'https://$website';
    final street = [tags['addr:housenumber'], tags['addr:street']].whereType<String>().join(' ');
    return ZoneClub(
      osmId: osm,
      name: tags['name'] ?? tags['operator'] ?? '',
      latitude: lat,
      longitude: lon,
      city: tags['addr:city'] ?? tags['addr:town'] ?? tags['addr:village'] ?? '',
      postcode: tags['addr:postcode'] ?? '',
      street: street,
      country: (tags['addr:country'] ?? '').toUpperCase(),
      website: website,
      phone: (tags['phone'] ?? tags['contact:phone'] ?? '').split(';').first.trim(),
      email: tags['email'] ?? tags['contact:email'] ?? '',
      openingHours: tags['opening_hours'] ?? '',
    );
  }
}

class _Venue {
  _Venue(this.club)
      : name = club.name,
        city = club.city;
  final ZoneClub club;
  String name;
  String city;
  int courts = 0, indoor = 0, outdoor = 0;

  ZoneClub build() => ZoneClub(
        osmId: club.osmId,
        name: name,
        latitude: club.latitude,
        longitude: club.longitude,
        courts: courts,
        indoor: indoor,
        outdoor: outdoor,
        city: city,
        postcode: club.postcode,
        street: club.street,
        country: club.country,
        website: club.website,
        phone: club.phone,
        email: club.email,
        openingHours: club.openingHours,
      );
}
