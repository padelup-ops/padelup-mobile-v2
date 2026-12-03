import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/theme/app_colors.dart';
import '../models/club_model.dart';
import '../services/location_service.dart';

class CustomMap extends StatefulWidget {
  final List<ClubModel>? clubs;
  final LatLng? center;
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final bool showUserLocation;
  final bool showZoomControls;
  final Function(ClubModel)? onClubTapped;
  final Function(LatLng center, double zoom, LatLngBounds? bounds)? onCameraChanged;
  final double height;
  final bool enableInteraction;
  final LatLng? markerLocation;
  final EdgeInsets? mapPadding;

  const CustomMap({
    super.key,
    this.clubs,
    this.center,
    this.zoom = 13.0,
    this.minZoom = 3.0,
    this.maxZoom = 19.0,
    this.showUserLocation = true,
    this.showZoomControls = true,
    this.onClubTapped,
    this.onCameraChanged,
    this.height = 300,
    this.enableInteraction = true,
    this.markerLocation,
    this.mapPadding,
  });

  @override
  State<CustomMap> createState() => _CustomMapState();
}

class _CustomMapState extends State<CustomMap> {
  GoogleMapController? _controller;
  final LocationService _locationService = LocationService();
  LatLng? _userLocation;
  bool _isLoadingLocation = false;
  LatLng? _currentCenter;
  double _currentZoom = 13.0;
  BitmapDescriptor? _clubMarkerIcon;
  BitmapDescriptor? _singleMarkerIcon;
  /// Clubs de la zone (OpenStreetMap, non partenaires) : même pastille, en blanc.
  BitmapDescriptor? _zoneMarkerIcon;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.zoom;
    _generateCustomMarkers();
    if (widget.showUserLocation) {
      _loadUserLocation();
    }
  }

  Future<void> _generateCustomMarkers() async {
    try {
      final clubIcon = await _buildMarkerBitmap(
        iconData: Icons.sports_tennis,
        color: AppColors.primaryBlue,
      );
      final singleIcon = await _buildMarkerBitmap(
        iconData: Icons.location_on,
        color: AppColors.primaryBlue,
      );
      final zoneIcon = await _buildMarkerBitmap(
        iconData: Icons.sports_tennis,
        color: Colors.white,
        iconColor: AppColors.primaryBlue,
        ringColor: AppColors.primaryBlue,
        radius: 18,
      );
      if (mounted) {
        setState(() {
          _zoneMarkerIcon = zoneIcon;
          _clubMarkerIcon = clubIcon;
          _singleMarkerIcon = singleIcon;
        });
      }
    } catch (_) {
      // Fallback: default Google markers
    }
  }

  static Future<BitmapDescriptor> _buildMarkerBitmap({
    required IconData iconData,
    required Color color,
    Color iconColor = Colors.white,
    Color ringColor = Colors.white,
    double radius = 22,
  }) async {
    const size = 56.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(Offset(size / 2, size / 2 + 2), radius, shadowPaint);

    // Circle background
    final bgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(size / 2, size / 2), radius, bgPaint);

    // Outer white ring
    final borderPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(const Offset(size / 2, size / 2), radius, borderPaint);

    // Inner icon
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = TextSpan(
      text: String.fromCharCode(iconData.codePoint),
      style: TextStyle(
        fontSize: radius * 24 / 22,
        fontFamily: iconData.fontFamily,
        package: iconData.fontPackage,
        color: iconColor,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        size / 2 - textPainter.width / 2,
        size / 2 - textPainter.height / 2,
      ),
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(byteData!.buffer.asUint8List());
  }

  @override
  void didUpdateWidget(CustomMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.center != null && oldWidget.center != widget.center) {
      _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(widget.center!, widget.zoom),
      );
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
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }
    }
  }

  LatLng get _mapCenter {
    if (widget.center != null) return widget.center!;
    if (_userLocation != null) return _userLocation!;
    // Default to Madrid coordinates
    return const LatLng(40.4168, -3.7038);
  }

  void _zoomIn() {
    _controller?.animateCamera(CameraUpdate.zoomIn());
  }

  void _zoomOut() {
    _controller?.animateCamera(CameraUpdate.zoomOut());
  }

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};

    if (widget.clubs != null && widget.clubs!.isNotEmpty) {
      final icon = _clubMarkerIcon ??
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);

      for (final club in widget.clubs!) {
        markers.add(
          Marker(
            markerId: MarkerId(club.id),
            position: LatLng(club.latitude, club.longitude),
            icon: club.id.startsWith('osm:') ? (_zoneMarkerIcon ?? icon) : icon,
            infoWindow: InfoWindow(
              title: club.name,
              snippet: club.address,
              onTap: () => widget.onClubTapped?.call(club),
            ),
            onTap: () => widget.onClubTapped?.call(club),
          ),
        );
      }
    } else if (widget.markerLocation != null) {
      final icon = _singleMarkerIcon ??
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);

      markers.add(
        Marker(
          markerId: const MarkerId('single_location_marker'),
          position: widget.markerLocation!,
          icon: icon,
        ),
      );
    }

    return markers;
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
            GoogleMap(
              // Only pad for widgets that actually cover the map. Google keeps
              // its logo and controls inside the padded area, and the logo must
              // stay visible (Google Maps Platform terms), so never use padding
              // larger than the map to push it out of view.
              padding: widget.mapPadding ?? EdgeInsets.zero,
              initialCameraPosition: CameraPosition(
                target: _mapCenter,
                zoom: widget.zoom,
              ),
              minMaxZoomPreference: MinMaxZoomPreference(
                widget.minZoom,
                widget.maxZoom,
              ),
              myLocationEnabled: widget.showUserLocation,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              // Carte toujours le nord en haut et vue de dessus : ni rotation ni inclinaison au geste (à deux
              // doigts, on la tournait sans le vouloir en zoomant).
              compassEnabled: false,
              scrollGesturesEnabled: widget.enableInteraction,
              zoomGesturesEnabled: widget.enableInteraction,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              markers: _buildMarkers(),
              onMapCreated: (controller) {
                _controller = controller;
              },
              onCameraMove: (position) {
                _currentCenter = position.target;
                _currentZoom = position.zoom;
              },
              onCameraIdle: () async {
                if (_currentCenter != null && widget.onCameraChanged != null) {
                  LatLngBounds? bounds;
                  try {
                    bounds = await _controller?.getVisibleRegion();
                  } catch (_) {}
                  widget.onCameraChanged!(
                    _currentCenter!,
                    _currentZoom,
                    bounds,
                  );
                }
              },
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

            // Map Controls (Zoom In/Out and Locate User), kept above whatever
            // covers the bottom of the map (see mapPadding).
            Positioned(
              bottom: 16 + (widget.mapPadding?.bottom ?? 0),
              right: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.showZoomControls && widget.enableInteraction) ...[
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                              onTap: _zoomIn,
                              child: const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: Icon(Icons.add, color: AppColors.primaryBlue, size: 22),
                              ),
                            ),
                          ),
                          Container(
                            height: 1,
                            width: 28,
                            color: AppColors.border,
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                              onTap: _zoomOut,
                              child: const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: Icon(Icons.remove, color: AppColors.primaryBlue, size: 22),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Locate user button
                  if (widget.showUserLocation)
                    FloatingActionButton(
                      mini: true,
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.primaryBlue,
                      onPressed: _centerOnUserLocation,
                      heroTag: "locate_user_${widget.key ?? DateTime.now().millisecondsSinceEpoch}",
                      elevation: 3,
                      child: Icon(
                        _userLocation != null 
                            ? Icons.my_location 
                            : Icons.location_searching,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _centerOnUserLocation() async {
    if (_userLocation != null) {
      _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(_userLocation!, 15.0),
      );
    } else {
      await _loadUserLocation();
      if (_userLocation != null) {
        _controller?.animateCamera(
          CameraUpdate.newLatLngZoom(_userLocation!, 15.0),
        );
      }
    }
  }
}