import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/club_model.dart';

class MapUtils {
  static const LatLng madridCenter = LatLng(40.4168, -3.7038);
  static const LatLng barcelonaCenter = LatLng(41.3851, 2.1734);
  static const LatLng valenciiaCenter = LatLng(39.4699, -0.3763);
  
  /// Calculate the center point for a list of coordinates
  static LatLng calculateCenterPoint(List<LatLng> coordinates) {
    if (coordinates.isEmpty) return madridCenter;
    if (coordinates.length == 1) return coordinates.first;
    
    double totalLat = 0;
    double totalLng = 0;
    
    for (final coord in coordinates) {
      totalLat += coord.latitude;
      totalLng += coord.longitude;
    }
    
    return LatLng(
      totalLat / coordinates.length,
      totalLng / coordinates.length,
    );
  }
  
  /// Calculate bounds for a list of coordinates
  static ({LatLng southwest, LatLng northeast}) calculateBounds(List<LatLng> coordinates) {
    if (coordinates.isEmpty) {
      return (
        southwest: LatLng(madridCenter.latitude - 0.1, madridCenter.longitude - 0.1),
        northeast: LatLng(madridCenter.latitude + 0.1, madridCenter.longitude + 0.1),
      );
    }
    
    double minLat = coordinates.first.latitude;
    double maxLat = coordinates.first.latitude;
    double minLng = coordinates.first.longitude;
    double maxLng = coordinates.first.longitude;
    
    for (final coord in coordinates) {
      if (coord.latitude < minLat) minLat = coord.latitude;
      if (coord.latitude > maxLat) maxLat = coord.latitude;
      if (coord.longitude < minLng) minLng = coord.longitude;
      if (coord.longitude > maxLng) maxLng = coord.longitude;
    }
    
    // Add padding
    const padding = 0.01;
    
    return (
      southwest: LatLng(minLat - padding, minLng - padding),
      northeast: LatLng(maxLat + padding, maxLng + padding),
    );
  }
  
  /// Get coordinates from clubs
  static List<LatLng> getClubCoordinates(List<ClubModel> clubs) {
    return clubs.map((club) => LatLng(club.latitude, club.longitude)).toList();
  }
  
  /// Calculate zoom level based on distance
  static double calculateZoomLevel(double distanceKm) {
    if (distanceKm > 50) return 10.0;
    if (distanceKm > 20) return 12.0;
    if (distanceKm > 10) return 13.0;
    if (distanceKm > 5) return 14.0;
    if (distanceKm > 2) return 15.0;
    if (distanceKm > 1) return 16.0;
    return 17.0;
  }
  
  /// Format coordinates for display
  static String formatCoordinates(LatLng coordinates) {
    return '${coordinates.latitude.toStringAsFixed(4)}, ${coordinates.longitude.toStringAsFixed(4)}';
  }
  
  /// Check if coordinates are within Spain bounds (approximately)
  static bool isInSpain(LatLng coordinates) {
    const double minLat = 35.0;
    const double maxLat = 44.0;
    const double minLng = -10.0;
    const double maxLng = 5.0;
    
    return coordinates.latitude >= minLat &&
           coordinates.latitude <= maxLat &&
           coordinates.longitude >= minLng &&
           coordinates.longitude <= maxLng;
  }
  
  /// Get default location based on region
  static LatLng getDefaultLocation(String? region) {
    switch (region?.toLowerCase()) {
      case 'barcelona':
      case 'catalonia':
        return barcelonaCenter;
      case 'valencia':
        return valenciiaCenter;
      case 'madrid':
      default:
        return madridCenter;
    }
  }
}