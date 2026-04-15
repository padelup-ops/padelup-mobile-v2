import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  static LocationService? _instance;

  LocationService._();

  static LocationService get instance {
    _instance ??= LocationService._();
    return _instance!;
  }

  Position? _currentPosition;
  String? _currentAddress;
  String? _currentCity;

  Position? get currentPosition => _currentPosition;
  String? get currentAddress => _currentAddress;
  String? get currentCity => _currentCity;

  // Check if location services are enabled and permissions are granted
  Future<bool> checkLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled
      return false;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever
      return false;
    }

    // Permissions are granted
    return true;
  }

  // Get current location
  Future<Position?> getCurrentLocation() async {
    try {
      // First check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Location services are disabled
        return null;
      }

      // Check permission
      LocationPermission permission = await Geolocator.checkPermission();
      // Current permission status: $permission

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        // Requested permission, new status: $permission

        if (permission == LocationPermission.denied) {
          // Location permission denied
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        // Location permission denied forever - need to open settings
        return null;
      }

      // Getting current position...
      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      // Got position: ${_currentPosition?.latitude}, ${_currentPosition?.longitude}

      // Get address from coordinates
      if (_currentPosition != null) {
        await _getAddressFromLatLng(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
        );
      }

      return _currentPosition;
    } catch (e) {
      // Error getting location: $e
      return null;
    }
  }

  // Get address from latitude and longitude
  Future<void> _getAddressFromLatLng(double latitude, double longitude) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        _currentAddress = '${place.street}, ${place.locality}, ${place.country}';
        _currentCity = place.locality ?? place.administrativeArea;
      }
    } catch (e) {
      // Log error silently in production
    }
  }

  // Calculate distance between two points in kilometers
  double calculateDistance(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    return Geolocator.distanceBetween(
          startLatitude,
          startLongitude,
          endLatitude,
          endLongitude,
        ) /
        1000; // Convert to kilometers
  }

  // Get nearby clubs by calculating distance
  List<Map<String, dynamic>> filterNearbyClubs(
    List<Map<String, dynamic>> clubs,
    double maxDistanceKm, {
    Position? userPosition,
  }) {
    final position = userPosition ?? _currentPosition;
    if (position == null) return clubs;

    final nearbyClubs = <Map<String, dynamic>>[];

    for (final club in clubs) {
      if (club['latitude'] != null && club['longitude'] != null) {
        final distance = calculateDistance(
          position.latitude,
          position.longitude,
          double.parse(club['latitude'].toString()),
          double.parse(club['longitude'].toString()),
        );

        if (distance <= maxDistanceKm) {
          // Add distance to club data
          nearbyClubs.add({
            ...club,
            'distance': distance,
          });
        }
      }
    }

    // Sort by distance
    nearbyClubs.sort((a, b) => a['distance'].compareTo(b['distance']));

    return nearbyClubs;
  }

  // Request to open location settings
  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }

  // Request to open app settings for permissions
  Future<bool> openAppSettings() async {
    return await Geolocator.openAppSettings();
  }

  // Stream location updates
  Stream<Position> getLocationStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int distanceFilter = 10,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      ),
    );
  }

  // Clear cached location data
  void clearLocationData() {
    _currentPosition = null;
    _currentAddress = null;
    _currentCity = null;
  }
}