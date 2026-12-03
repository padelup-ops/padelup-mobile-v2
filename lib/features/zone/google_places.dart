import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/services/storage_service.dart';
import 'zone_clubs.dart';

/// Photo d'un club chez Google, avec ses auteurs (à afficher sous la photo, conditions de Google).
class GooglePhoto {
  final String name;
  final int width;
  final int height;
  final List<({String name, String uri})> authors;

  const GooglePhoto({required this.name, this.width = 0, this.height = 0, this.authors = const []});
}

/// Un club tel que Google Maps le connaît (lu par le serveur PadelUp, jamais gardé sur le téléphone).
class GooglePlace {
  final String id;
  final String name;
  final String address;
  final String shortAddress;
  final String city;
  final String postcode;
  final String country;
  final double latitude;
  final double longitude;
  final String mapsUrl;
  final String website;
  final String phone;
  final double? rating;
  final int ratingCount;
  final bool? openNow;
  final List<String> hours;
  final List<GooglePhoto> photos;

  /// « playtomic » ou « anybuddy » quand le site du club mène à sa page de réservation.
  final String bookingProvider;
  final String bookingUrl;

  const GooglePlace({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.address = '',
    this.shortAddress = '',
    this.city = '',
    this.postcode = '',
    this.country = '',
    this.mapsUrl = '',
    this.website = '',
    this.phone = '',
    this.rating,
    this.ratingCount = 0,
    this.openNow,
    this.hours = const [],
    this.photos = const [],
    this.bookingProvider = '',
    this.bookingUrl = '',
  });

  static GooglePlace? fromJson(Object? o) {
    if (o is! Map) return null;
    String str(String k) => (o[k] ?? '').toString();
    final lat = o['lat'], lng = o['lng'];
    if (str('id').isEmpty || lat is! num || lng is! num) return null;
    final booking = o['booking'];
    return GooglePlace(
      id: str('id'),
      name: str('name'),
      address: str('address'),
      shortAddress: str('short_address'),
      city: str('city'),
      postcode: str('postcode'),
      country: str('country'),
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      mapsUrl: str('maps_url'),
      website: str('website'),
      phone: str('phone'),
      rating: o['rating'] is num ? (o['rating'] as num).toDouble() : null,
      ratingCount: o['rating_count'] is num ? (o['rating_count'] as num).toInt() : 0,
      openNow: o['open_now'] is bool ? o['open_now'] as bool : null,
      hours: (o['hours'] is List) ? (o['hours'] as List).map((e) => e.toString()).toList() : const [],
      photos: [
        if (o['photos'] is List)
          for (final p in o['photos'] as List)
            if (p is Map && p['name'] is String)
              GooglePhoto(
                name: p['name'] as String,
                width: p['width'] is num ? (p['width'] as num).toInt() : 0,
                height: p['height'] is num ? (p['height'] as num).toInt() : 0,
                authors: [
                  if (p['attributions'] is List)
                    for (final a in p['attributions'] as List)
                      if (a is Map) (name: (a['name'] ?? '').toString(), uri: (a['uri'] ?? '').toString()),
                ],
              ),
      ],
      bookingProvider: booking is Map ? (booking['provider'] ?? '').toString() : '',
      bookingUrl: booking is Map ? (booking['url'] ?? '').toString() : '',
    );
  }

  /// Le club pour la carte et les listes (en mémoire seulement).
  ZoneClub toZoneClub() {
    var street = shortAddress.isNotEmpty ? shortAddress : address;
    // « 1 Rue X, Lille » : la ville est affichée à part.
    if (city.isNotEmpty && street.toLowerCase().endsWith(', ${city.toLowerCase()}')) {
      street = street.substring(0, street.length - city.length - 2);
    }
    return ZoneClub(
      osmId: 'google/$id',
      name: name,
      latitude: latitude,
      longitude: longitude,
      city: city,
      postcode: postcode,
      street: street,
      country: country,
      website: website,
      phone: phone,
    );
  }
}

/// Google Maps (service payant) par le serveur PadelUp, qui garde la clé et limite le nombre d'appels par jour :
///   - les clubs de padel autour d'un lieu, pour ajouter à la carte ceux qu'aucune source ouverte ne connaît ;
///   - la fiche d'un club : photos, note et avis Google, horaires, téléphone, site.
/// Si le serveur n'est pas configuré (ou a atteint sa limite du jour), tout est masqué sans erreur.
class GooglePlaces {
  static const endpoint = '/places/google/';

  static DateTime? _offUntil;
  static bool get enabled => _offUntil == null || DateTime.now().isAfter(_offUntil!);

  static Uri _uri(String path, [Map<String, String>? query]) {
    var base = ApiConfig.baseUrl;
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    final uri = Uri.parse('$base$endpoint$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  static Future<Map<String, String>?> headers() async {
    final token = await StorageService.getToken();
    return token == null ? null : ApiConfig.authHeaders(token);
  }

  /// Réponse JSON (200), ou null (Google indisponible, pas configuré, limite atteinte, pas connecté).
  static Future<Map<String, dynamic>?> _get(String path, Map<String, String> query) async {
    final r = await _fetch(path, query);
    return r != null && r.status == 200 ? r.body : null;
  }

  static Future<({int status, Map<String, dynamic>? body})?> _fetch(String path, Map<String, String> query) async {
    if (!enabled) return null;
    final h = await headers();
    if (h == null) return null;
    try {
      final r = await http.get(_uri(path, query), headers: h).timeout(const Duration(seconds: 12));
      Map<String, dynamic>? body;
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map<String, dynamic>) body = d;
      } catch (_) {}
      if (offFor(r.statusCode, body)) {
        _offUntil = DateTime.now().add(const Duration(minutes: 30));
        return null;
      }
      return (status: r.statusCode, body: body);
    } catch (_) {
      return null;
    }
  }

  /// Le serveur ne sait pas (encore) faire : pas de clé, limite du jour atteinte, ou route absente (serveur pas à
  /// jour : page 404 qui n'est pas une réponse de PadelUp).
  static bool offFor(int status, Map<String, dynamic>? body) {
    if (status == 503) return true;
    if (status == 404 && (body == null || body['error'] == null)) return true;
    return false;
  }

  static final Map<String, ({DateTime at, List<GooglePlace> places})> _areas = {};

  /// Clubs de padel connus de Google autour d'un point (30 km au plus). Une même zone n'est redemandée qu'après
  /// 30 minutes (le temps de la session, en mémoire).
  static Future<List<GooglePlace>> around(double lat, double lng, {double radiusKm = 15, String query = '', int pages = 1}) async {
    final key = '${lat.toStringAsFixed(2)}:${lng.toStringAsFixed(2)}:${radiusKm.round()}:${query.toLowerCase()}:$pages';
    final hit = _areas[key];
    if (hit != null && DateTime.now().difference(hit.at).inMinutes < 30) return hit.places;
    final body = await _get('', {
      'lat': lat.toStringAsFixed(5),
      'lng': lng.toStringAsFixed(5),
      'radius_km': radiusKm.clamp(1, 30).toStringAsFixed(1),
      if (query.isNotEmpty) 'q': query,
      if (pages > 1) 'pages': '2',
    });
    if (body == null) return const [];
    final places = [
      if (body['places'] is List)
        for (final p in body['places'] as List) GooglePlace.fromJson(p),
    ].whereType<GooglePlace>().toList();
    if (_areas.length > 40) _areas.clear();
    _areas[key] = (at: DateTime.now(), places: places);
    return places;
  }

  /// Ajoute aux clubs de la zone ceux que seul Google connaît autour de ce point. Répond le nombre de clubs ajoutés.
  static Future<int> discover(double lat, double lng, {double radiusKm = 15, String query = '', int pages = 1}) async {
    final found = await around(lat, lng, radiusKm: radiusKm, query: query, pages: pages);
    if (found.isEmpty) return 0;
    await ZoneClubService.instance.load();
    return ZoneClubService.instance.addFound(found.map((p) => p.toZoneClub()));
  }

  static final Map<String, ({DateTime at, Future<GooglePlace?> place})> _details = {};

  /// La fiche Google d'un club de la carte (gardée 15 minutes en mémoire ; deux demandes simultanées n'en font
  /// qu'une). L'identifiant du lieu, lui, est gardé sur le téléphone (autorisé par Google).
  static Future<GooglePlace?> forClub(ZoneClub club) {
    final hit = _details[club.id];
    if (hit != null && DateTime.now().difference(hit.at).inMinutes < 15) return hit.place;
    final future = _forClub(club);
    if (_details.length > 60) _details.clear();
    _details[club.id] = (at: DateTime.now(), place: future);
    return future;
  }

  /// La fiche Google déjà demandée pour ce club (par la fiche du club), sans nouvel appel facturé ; sinon null.
  static Future<GooglePlace?>? pendingFor(String clubId) {
    final hit = _details[clubId];
    return hit != null && DateTime.now().difference(hit.at).inMinutes < 15 ? hit.place : null;
  }

  static const _idsKey = 'zone.googlePlaceIds.v1';

  static Future<GooglePlace?> _forClub(ZoneClub club) async {
    if (!enabled) return null;
    var placeId = club.googlePlaceId;
    SharedPreferences? prefs;
    Map<String, dynamic> ids = {};
    if (placeId.isEmpty) {
      try {
        prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_idsKey);
        if (raw != null) ids = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
      final known = ids[club.id];
      if (known is String) placeId = known;
      // Club absent de Google : on ne cherche à nouveau qu'après 30 jours.
      if (known is int && DateTime.now().millisecondsSinceEpoch - known < const Duration(days: 30).inMilliseconds) return null;
    }
    final r = placeId.isNotEmpty
        ? await _fetch(placeId, const {})
        : await _fetch('match/', {
            'name': club.name,
            'lat': club.latitude.toStringAsFixed(6),
            'lng': club.longitude.toStringAsFixed(6),
          });
    final place = r != null && r.status == 200 ? GooglePlace.fromJson(r.body?['place']) : null;
    if (prefs != null) {
      if (place != null) {
        ids[club.id] = place.id;
      } else if (r != null && r.status == 404) {
        ids[club.id] = DateTime.now().millisecondsSinceEpoch; // Google ne connaît pas ce lieu
      } else {
        return null; // panne : rien n'est noté, on réessaiera
      }
      if (ids.length > 2000) ids.clear();
      try {
        await prefs.setString(_idsKey, jsonEncode(ids));
      } catch (_) {}
    }
    return place;
  }

  /// Adresse de la photo (le serveur redirige vers l'image chez Google). À charger avec [headers].
  static String photoUrl(GooglePhoto photo, {int width = 800}) =>
      _uri('photo/', {'name': photo.name, 'w': '$width'}).toString();
}
