import 'dart:async';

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

  /// Position du joueur, au plus vite : celle trouvée il y a moins de 3 minutes, sinon la dernière connue du
  /// téléphone (moins de 10 minutes), sinon une nouvelle mesure à environ 100 m près (bien plus rapide que la haute
  /// précision, et assez pour les distances aux clubs). Les appels simultanés (carte, liste, écran) partagent la même
  /// mesure. L'adresse est cherchée ensuite, sans faire attendre.
  Future<Position?> getCurrentLocation() {
    final p = _currentPosition;
    if (p != null && DateTime.now().difference(p.timestamp).inMinutes < 3) return Future.value(p);
    return _pending ??= _locate().whenComplete(() => _pending = null);
  }

  Future<Position?>? _pending;

  Future<Position?> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      Position? position;
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && DateTime.now().difference(last.timestamp).inMinutes < 10) position = last;
      } catch (_) {}
      try {
        position ??= await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 8),
        );
      } catch (_) {
        // Pas de mesure à temps : la dernière position connue, même ancienne, vaut mieux que rien.
        position = await Geolocator.getLastKnownPosition();
      }
      if (position == null) return _currentPosition;
      _currentPosition = position;
      if (_currentCity == null) unawaited(_getAddressFromLatLng(position.latitude, position.longitude));
      return position;
    } catch (e) {
      return _currentPosition;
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