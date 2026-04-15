import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/club_model.dart';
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