import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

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
