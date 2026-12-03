import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/club_model.dart';
import '../shared/models/club_real_data.dart';
import 'location_service.dart';

class ClubService {
  static ClubService? _instance;

  ClubService._();

  static ClubService get instance {
    _instance ??= ClubService._();
    return _instance!;
  }

  // Cache for clubs data
  List<ClubModel>? _cachedClubs;
  DateTime? _lastFetchTime;
  static const Duration _cacheValidDuration = Duration(minutes: 5);

  // Get all clubs
  Future<List<ClubModel>> getAllClubs({
    bool forceRefresh = false,
    String? city,
    String? search,
    bool? isPartner,
  }) async {
    try {
      // Check cache if not forcing refresh and no filters applied
      if (!forceRefresh &&
          city == null &&
          search == null &&
          isPartner == null &&
          _cachedClubs != null &&
          _lastFetchTime != null &&
          DateTime.now().difference(_lastFetchTime!) < _cacheValidDuration) {
        return _cachedClubs!;
      }

      // Build query parameters
      final queryParams = <String, String>{};
      if (city != null && city.isNotEmpty) queryParams['city'] = city;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (isPartner != null) queryParams['is_partner'] = isPartner.toString();

      // Fetch from API
      final response = await HttpService.getList(
        ApiConfig.clubs,
        queryParams: queryParams,
        requireAuth: false, // Clubs can be viewed without authentication
      );

      final clubs = response.map((json) => ClubModel.fromJson(json)).toList();

      // Update cache if no filters
      if (city == null && search == null && isPartner == null) {
        _cachedClubs = clubs;
        _lastFetchTime = DateTime.now();
      }

      return clubs;
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Get nearby clubs based on user location
  Future<List<ClubModel>> getNearbyClubs({
    double maxDistanceKm = 50,  // Increased default to 50km
    int limit = 10,
  }) async {
    try {
      // Get user's current location
      final position = await LocationService.instance.getCurrentLocation();
      if (position == null) {
        // If location not available, return all clubs
        // No location available, returning all clubs
        return getAllClubs();
      }

      // Getting clubs near: ${position.latitude}, ${position.longitude} within ${maxDistanceKm}km

      // Build query parameters with location
      final queryParams = <String, String>{
        'lat': position.latitude.toString(),
        'lng': position.longitude.toString(),
        'max_distance': maxDistanceKm.toString(),
      };

      // Fetch from API with location parameters for server-side filtering
      final response = await HttpService.getList(
        ApiConfig.clubs,
        queryParams: queryParams,
        requireAuth: false,
      );

      // API returned ${response.length} clubs

      final clubs = response.map((json) => ClubModel.fromJson(json)).toList();

      // Limit results if needed
      if (clubs.length > limit) {
        return clubs.take(limit).toList();
      }

      return clubs;
    } catch (e) {
      // Error getting nearby clubs: $e
      // Fallback to all clubs if error
      return getAllClubs();
    }
  }

  // Get clubs for a specific area / bounding box or coordinate radius (for lazy map explorer)
  Future<List<ClubModel>> getClubsInArea({
    double? lat,
    double? lng,
    double? maxDistanceKm,
    double? minLat,
    double? maxLat,
    double? minLng,
    double? maxLng,
    int pageSize = 50,
    String? search,
    String? city,
    bool? isPartner,
  }) async {
    try {
      final queryParams = <String, String>{
        'page_size': pageSize.toString(),
      };
      if (lat != null) queryParams['lat'] = lat.toString();
      if (lng != null) queryParams['lng'] = lng.toString();
      if (maxDistanceKm != null) queryParams['max_distance'] = maxDistanceKm.toString();
      if (minLat != null) queryParams['min_lat'] = minLat.toString();
      if (maxLat != null) queryParams['max_lat'] = maxLat.toString();
      if (minLng != null) queryParams['min_lng'] = minLng.toString();
      if (maxLng != null) queryParams['max_lng'] = maxLng.toString();
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (city != null && city.isNotEmpty) queryParams['city'] = city;
      if (isPartner != null) queryParams['is_partner'] = isPartner.toString();

      final response = await HttpService.getList(
        ApiConfig.clubs,
        queryParams: queryParams,
        requireAuth: false,
      );

      return response.map((json) => ClubModel.fromJson(json)).toList();
    } catch (e) {
      return [];
    }
  }

  // Get paginated clubs with filters
  Future<Map<String, dynamic>> getClubsPaginated({
    int page = 1,
    int pageSize = 10,
    String? search,
    String? city,
    bool? isPartner,
    double? minRating,
    double? lat,
    double? lng,
    double? maxDistanceKm,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'page_size': pageSize.toString(),
      };
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (city != null && city.trim().isNotEmpty) {
        queryParams['city'] = city.trim();
      }
      if (isPartner != null) {
        queryParams['is_partner'] = isPartner.toString();
      }
      if (minRating != null) {
        queryParams['min_rating'] = minRating.toString();
      }
      if (lat != null) {
        queryParams['lat'] = lat.toString();
      }
      if (lng != null) {
        queryParams['lng'] = lng.toString();
      }
      if (maxDistanceKm != null) {
        queryParams['max_distance'] = maxDistanceKm.toString();
      }

      final response = await HttpService.get(
        ApiConfig.clubs,
        queryParams: queryParams,
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'clubs': <ClubModel>[], 'hasMore': false, 'total': 0};
      }

      final dynamic resultsRaw = response['results'] ?? response['data'] ?? (response is List ? response : []);
      final List<dynamic> results = resultsRaw is List ? resultsRaw : [];
      final total = response['count'] is int ? response['count'] as int : results.length;
      final hasMore = response['next'] != null;
      var clubs = results.map((json) => ClubModel.fromJson(json as Map<String, dynamic>)).toList();
      // « Les mieux notés » : seulement des notes venues d'avis de joueurs (pas de note saisie sans avis).
      if (minRating != null) {
        clubs = clubs.where((c) => (c.realRating ?? 0) >= minRating).toList();
      }

      return {
        'clubs': clubs,
        'hasMore': hasMore,
        'total': total,
      };
    } catch (e) {
      return {'clubs': <ClubModel>[], 'hasMore': false, 'total': 0};
    }
  }

  // Get club details by ID
  Future<ClubModel?> getClubById(int clubId) async {
    try {
      final response = await HttpService.get(
        '${ApiConfig.clubs}$clubId/',
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return null;
      }

      return ClubModel.fromJson(response);
    } catch (e) {
      // Log error silently in production
      return null;
    }
  }

  // Get courts for a club
  Future<List<Map<String, dynamic>>> getClubCourts(int clubId) async {
    try {
      final response = await HttpService.getList(
        '${ApiConfig.clubs}$clubId/courts/',
        requireAuth: false,
      );

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Search clubs by name or city
  Future<List<ClubModel>> searchClubs(String query) async {
    if (query.isEmpty) return [];

    try {
      return getAllClubs(search: query);
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Get featured/partner clubs
  Future<List<ClubModel>> getFeaturedClubs() async {
    try {
      return getAllClubs(isPartner: true);
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Clear cache
  void clearCache() {
    _cachedClubs = null;
    _lastFetchTime = null;
  }

  // Get clubs by city
  Future<List<ClubModel>> getClubsByCity(String city) async {
    try {
      return getAllClubs(city: city);
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }
}