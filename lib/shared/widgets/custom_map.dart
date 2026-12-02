import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme/app_colors.dart';
import '../models/club_model.dart';
import '../services/location_service.dart';

class CustomMap extends StatefulWidget {
  final List<ClubModel>? clubs;
  final LatLng? center;
  final double zoom;
  final bool showUserLocation;
  final Function(ClubModel)? onClubTapped;
  final double height;
  final bool enableInteraction;

  const CustomMap({
    super.key,
    this.clubs,
    this.center,
    this.zoom = 13.0,
    this.showUserLocation = true,
    this.onClubTapped,
    this.height = 300,
    this.enableInteraction = true,
  });

  @override
  State<CustomMap> createState() => _CustomMapState();
}

class _CustomMapState extends State<CustomMap> {
  final MapController _mapController = MapController();
  final LocationService _locationService = LocationService();
  LatLng? _userLocation;
  bool _isLoadingLocation = false;

  @override
  void initState() {
    super.initState();
    if (widget.showUserLocation) {
      _loadUserLocation();
    }
  }

  @override
  void didUpdateWidget(CustomMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the center changed, move the map to the new center
    if (widget.center != null && oldWidget.center != widget.center) {
      // Use a small delay to ensure the map is ready
      Future.microtask(() {
        _mapController.move(widget.center!, widget.zoom);
      });
    }
  }

  Future<void> _loadUserLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    final location = await _locationService.getCurrentLocation();
    if (mounted && location != null) {
      setState(() {
        _userLocation = location;
        _isLoadingLocation = false;
      });
    } else {
      setState(() {
        _isLoadingLocation = false;
      });
    }
  }

  LatLng get _mapCenter {
    if (widget.center != null) return widget.center!;
    if (_userLocation != null) return _userLocation!;
    // Default to Madrid coordinates
    return LatLng(40.4168, -3.7038);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _mapCenter,
                initialZoom: widget.zoom,
                minZoom: 10.0,
                maxZoom: 18.0,
                interactionOptions: InteractionOptions(
                  flags: widget.enableInteraction 
                    ? InteractiveFlag.all 
                    : InteractiveFlag.none,
                ),
                onTap: (tapPosition, point) {
                  // Handle map tap if needed
                },
              ),
              children: [
                // Base map layer with custom styling
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.padelup.app',
                  maxZoom: 18,
                  tileBuilder: (context, child, tile) {
                    return ColorFiltered(
                      colorFilter: ColorFilter.matrix([
                        0.8, 0.1, 0.1, 0, 20,  // Reduce red, add blue tint
                        0.1, 0.9, 0.1, 0, 10,  // Slightly reduce green
                        0.2, 0.2, 1.0, 0, 0,   // Enhance blue
                        0, 0, 0, 1, 0,         // Alpha
                      ]),
                      child: child,
                    );
                  },
                ),
                
                // Club markers layer
                if (widget.clubs != null && widget.clubs!.isNotEmpty)
                  MarkerLayer(
                    markers: widget.clubs!.map((club) {
                      // Clubs de la zone (OpenStreetMap, non partenaires) : même pastille, en blanc.
                      final zone = club.id.startsWith('osm:');
                      final size = zone ? 34.0 : 40.0;
                      return Marker(
                        width: size,
                        height: size,
                        point: LatLng(club.latitude, club.longitude),
                        child: GestureDetector(
                          onTap: () => widget.onClubTapped?.call(club),
                          child: Container(
                            decoration: BoxDecoration(
                              color: zone ? AppColors.surface : AppColors.primaryBlue,
                              shape: BoxShape.circle,
                              border: zone ? Border.all(color: AppColors.primaryBlue, width: 2) : null,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryBlue.withValues(alpha: zone ? 0.25 : 0.4),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.sports_tennis,
                              color: zone ? AppColors.primaryBlue : AppColors.textOnPrimary,
                              size: zone ? 17 : 20,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                // User location marker
                if (_userLocation != null && widget.showUserLocation)
                  MarkerLayer(
                    markers: [
                      Marker(
                        width: 20.0,
                        height: 20.0,
                        point: _userLocation!,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.secondary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.textOnPrimary,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondary.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),

            // Loading overlay
            if (_isLoadingLocation)
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  ),
                ),
              ),

            // Locate user button
            if (widget.showUserLocation)
              Positioned(
                bottom: 16,
                right: 16,
                child: FloatingActionButton(
                  mini: true,
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.primaryBlue,
                  onPressed: _centerOnUserLocation,
                  heroTag: "locate_user",
                  child: Icon(
                    _userLocation != null 
                        ? Icons.my_location 
                        : Icons.location_searching,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _centerOnUserLocation() async {
    if (_userLocation != null) {
      _mapController.move(_userLocation!, 15.0);
    } else {
      await _loadUserLocation();
      if (_userLocation != null) {
        _mapController.move(_userLocation!, 15.0);
      }
    }
  }
}