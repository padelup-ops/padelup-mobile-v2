import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/widgets/club_card.dart';
import '../../../services/club_service.dart';
import '../../../services/saved_clubs_service.dart';
import '../../../services/location_service.dart';
import '../../../shared/utils/fuzzy_search_utils.dart';
import '../../clubs/presentation/club_detail_screen.dart';
import '../../booking/booking_models.dart';
import '../../booking/club_links.dart';
import '../../booking/club_platforms.dart';
import '../../booking/playtomic_zone.dart';
import '../../clubs/club_photos.dart';
import '../../zone/google_places.dart';
import '../../zone/nearby_clubs.dart';
import '../../zone/zone_clubs.dart';
import '../../../shared/models/club_real_data.dart';
import '../../zone/zone_club_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  // Deduplicated map of loaded clubs (key: club.id)
  final Map<String, ClubModel> _loadedClubsMap = {};
  ClubModel? _selectedClub;
  bool _isLoading = true;
  bool _isFetchingArea = false;
  String _currentFilter = 'all';

  // Map camera state
  LatLng _mapCenter = LatLng(36.1911, 5.4137); // Default to Setif / Algeria
  LatLng? _lastFetchedCenter;
  double _mapZoom = 11.0;
  bool _showSearchThisAreaButton = false;

  /// Zone affichée sur la carte (pour lire les clubs OpenStreetMap en direct).
  LatLngBounds? _visibleBounds;

  /// Position du joueur (distances et tri de la recherche de clubs).
  LatLng2? _myPosition;

  /// Plateforme de réservation de chaque club chargé (onglets Playtomic et Anybuddy) ; null : ni l'une ni l'autre.
  final Map<String, BookingProvider?> _platforms = {};
  bool _platformsBusy = false;

  static BookingProvider? _platformFilter(String key) =>
      BookingProvider.values.where((p) => p.name == key).firstOrNull;

  /// Relie les clubs chargés qui ne le sont pas encore (sans appel à Playtomic ni à Anybuddy).
  void _ensurePlatforms() {
    if (_platformsBusy || !mounted) return;
    final missing = _allClubsList.where((c) => !_platforms.containsKey(c.id)).toList();
    if (missing.isEmpty) return;
    _platformsBusy = true;
    ClubPlatforms.forClubs(missing).then((found) {
      if (!mounted) return;
      setState(() {
        for (final c in missing) {
          _platforms[c.id] = found[c.id];
        }
        _platformsBusy = false;
      });
    }, onError: (_) {
      _platformsBusy = false;
    });
  }

  /// Onglets Playtomic / Anybuddy : clubs de la carte dont le site a déjà été lu pendant cette visite.
  final Set<String> _sitesChecked = {};
  bool _sitesScanning = false;
  int _sitesDone = 0, _sitesTotal = 0;

  /// Clubs de la carte encore inconnus dont le site peut mener à Playtomic ou Anybuddy.
  List<ClubModel> get _sitesToRead => _allClubsList
      .where((c) =>
          _platforms.containsKey(c.id) &&
          _platforms[c.id] == null &&
          !_sitesChecked.contains(c.id) &&
          ClubSiteScan.websitesOf(c).isNotEmpty)
      .toList();

  /// Lit le site des clubs encore inconnus (bouton « Réserver » vers Playtomic ou Anybuddy, voir ClubSiteScan).
  void _scanSites() {
    if (_sitesScanning || _platformsBusy || !mounted || _platformFilter(_currentFilter) == null) return;
    final todo = _sitesToRead;
    if (todo.isEmpty) return;
    setState(() {
      _sitesScanning = true;
      _sitesDone = 0;
      _sitesTotal = todo.length;
    });
    ClubSiteScan.run(
      todo,
      nearLat: _mapCenter.latitude,
      nearLng: _mapCenter.longitude,
      stop: () => !mounted || _platformFilter(_currentFilter) == null,
      onFound: (id, provider) {
        if (mounted) setState(() => _platforms[id] = provider);
      },
      onChecked: (id) {
        _sitesChecked.add(id);
        if (mounted) setState(() => _sitesDone++);
      },
    ).then((end) {
      if (!mounted) return;
      setState(() {
        _sitesScanning = false;
        // Passage terminé : les clubs restants (au-delà du maximum) attendront la prochaine visite.
        if (end == SiteScanEnd.done) _sitesChecked.addAll(todo.map((c) => c.id));
      });
    }, onError: (_) {
      if (mounted) setState(() => _sitesScanning = false);
    });
  }

  /// Onglet Playtomic : zones de la carte déjà cherchées sur Playtomic pendant cette visite (carré d'environ 10 km).
  final Set<String> _playtomicAreas = {};
  bool _playtomicSearching = false;

  /// Cherche sur Playtomic (page de recherche du site, depuis le téléphone) les clubs des villes de la carte :
  /// les clubs de la carte trouvés sur Playtomic sont reliés, les autres sont ajoutés à la carte.
  Future<void> _searchPlaytomic() async {
    if (_playtomicSearching || !mounted || _platformFilter(_currentFilter) != BookingProvider.playtomic) return;
    final center = _mapCenter;
    final area = '${(center.latitude * 10).round()}:${(center.longitude * 10).round()}';
    if (!_playtomicAreas.add(area)) return;
    setState(() => _playtomicSearching = true);
    try {
      final places = await _placesOnMap(center);
      final found = await PlaytomicZone.instance.search(
        places,
        stop: () => !mounted || _platformFilter(_currentFilter) != BookingProvider.playtomic,
        onPlace: (clubs) => _applyPlaytomic(clubs, center),
      );
      await _applyPlaytomic(found, center);
    } catch (e) {
      debugPrint('Recherche Playtomic : $e');
    } finally {
      if (mounted) setState(() => _playtomicSearching = false);
    }
  }

  /// Les villes de la carte à chercher sur Playtomic : celle du centre (géocodeur du téléphone), puis celles des
  /// clubs les plus proches du centre.
  Future<List<String>> _placesOnMap(LatLng center) async {
    final places = <String>[];
    try {
      final marks = await geo
          .placemarkFromCoordinates(center.latitude, center.longitude)
          .timeout(const Duration(seconds: 6));
      final town = marks.map((m) => (m.locality ?? '').trim()).firstWhere((t) => t.isNotEmpty, orElse: () => '');
      if (town.isNotEmpty) places.add(town);
    } catch (_) {}
    final clubs = _allClubsList.where((c) => c.city.trim().isNotEmpty).toList()
      ..sort((a, b) => _kmFrom(center, a).compareTo(_kmFrom(center, b)));
    for (final c in clubs) {
      if (places.length >= PlaytomicZone.maxPlaces) break;
      final town = c.city.trim();
      if (!places.any((p) => PlaytomicZone.placeKey(p) == PlaytomicZone.placeKey(town))) places.add(town);
    }
    return places;
  }

  static double _kmFrom(LatLng center, ClubModel c) =>
      PlaytomicMatch.km(center.latitude, center.longitude, c.latitude, c.longitude);

  /// Clubs trouvés sur Playtomic : ceux de la carte sont reliés (s'ils ne l'étaient pas déjà), les autres, s'ils
  /// sont situés dans la zone, sont ajoutés à la carte (club « trouvé sur Playtomic »).
  Future<void> _applyPlaytomic(List<PlaytomicClub> found, LatLng center) async {
    if (!mounted || found.isEmpty) return;
    final candidates = _allClubsList
        .map((c) => (
              id: c.id,
              name: c.name,
              lat: c.latitude,
              lng: c.longitude,
              postcode: ZoneClubService.instance.byId(c.id)?.postcode ?? '',
            ))
        .toList();
    final linked = <String>[];
    final add = <ZoneClub>[];
    for (final p in found) {
      final link = ClubLinks.fromWebsite(p.url);
      if (link == null) continue;
      final id = PlaytomicMatch.find(p, candidates);
      if (p.image.isNotEmpty) ClubWebPhotos.instance.remember(id ?? p.toZoneClub().id, p.image);
      if (id != null) {
        if (_platforms[id] == null && await ClubLinks.instance.get(id) == null) {
          await ClubLinks.instance.set(id, link);
          linked.add(id);
        }
        continue;
      }
      if (p.located && PlaytomicMatch.km(center.latitude, center.longitude, p.lat!, p.lng!) <= 60) {
        add.add(p.toZoneClub());
      }
    }
    final added = add.isEmpty ? 0 : ZoneClubService.instance.addFound(add);
    final zone = added > 0
        ? await _zoneClubsAround(center, _loadedClubsMap.values.where((c) => !ZoneClub.isZoneId(c.id)).toList(), 80)
        : const <ClubModel>[];
    if (!mounted || (linked.isEmpty && zone.isEmpty)) return;
    setState(() {
      for (final id in linked) {
        _platforms[id] = BookingProvider.playtomic;
      }
      for (final club in zone) {
        _loadedClubsMap.putIfAbsent(club.id, () => club);
      }
    });
  }

  String _platformBanner(BookingProvider platform, int shown) {
    if (_playtomicSearching && platform == BookingProvider.playtomic) {
      return 'Je cherche les clubs de la carte sur Playtomic…';
    }
    if (_platformsBusy) return 'Je cherche les clubs ${platform.label} de la carte…';
    if (_sitesScanning) return 'Je regarde le site des clubs de la carte… ($_sitesDone/$_sitesTotal)';
    final how = platform == BookingProvider.playtomic
        ? 'Clubs dont le site, un joueur ou l\'équipe PadelUp indique Playtomic.'
        : 'Clubs de la liste publique Anybuddy, et ceux reliés par leur site ou les joueurs.';
    if (shown > 0) return how;
    return '$how Aucun ici pour l\'instant : sur la fiche d\'un club, « Comment réserver ici ? » permet de l\'ajouter.';
  }

  // Debounce timer for camera movements
  Timer? _cameraDebounceTimer;

  @override
  void initState() {
    super.initState();
    _initializeLocationAndClubs();
  }

  @override
  void dispose() {
    _cameraDebounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeLocationAndClubs() async {
    setState(() {
      _isLoading = true;
    });
    // Le fichier des clubs de la zone se lit pendant la recherche de la position.
    unawaited(ZoneClubService.instance.load());

    try {
      final position = await LocationService.instance.getCurrentLocation();
      if (position != null) {
        _mapCenter = LatLng(position.latitude, position.longitude);
        _myPosition = (lat: position.latitude, lng: position.longitude);
      }
    } catch (_) {
      // Keep default center
    }

    await _fetchClubsForCenter(_mapCenter, maxDistanceKm: 100);

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Clubs autour d'un point. Ceux de la zone (embarqués dans l'app, sans réseau) s'affichent tout de suite, et la
  /// carte avec eux ; ceux du serveur les rejoignent à leur arrivée (un club présent des deux côtés reste unique).
  Future<void> _fetchClubsForCenter(LatLng center, {double maxDistanceKm = 80}) async {
    if (_isFetchingArea && !_isLoading) return;

    setState(() {
      _isFetchingArea = true;
      _showSearchThisAreaButton = false;
    });

    final server = ClubService.instance.getClubsInArea(
      lat: center.latitude,
      lng: center.longitude,
      maxDistanceKm: maxDistanceKm,
      pageSize: 40,
    );
    final quick = await _zoneClubsAround(center, const [], maxDistanceKm);
    if (mounted && quick.isNotEmpty) {
      setState(() {
        for (final club in quick) {
          _loadedClubsMap.putIfAbsent(club.id, () => club);
        }
        _isLoading = false;
      });
    }

    try {
      final clubs = await server;
      if (mounted) {
        setState(() {
          for (final club in clubs) {
            _loadedClubsMap[club.id] = club;
          }
          _loadedClubsMap.removeWhere((id, _) {
            final z = ZoneClub.isZoneId(id) ? ZoneClubService.instance.byId(id) : null;
            return z != null && clubs.any((c) => ZoneClubService.duplicates(z, c));
          });
          _lastFetchedCenter = center;
          _isFetchingArea = false;
        });
      }
      unawaited(_refreshLiveClubs(center, maxDistanceKm));
      unawaited(_discoverGoogleClubs(center, maxDistanceKm));
    } catch (e) {
      if (mounted) {
        setState(() {
          _lastFetchedCenter = center;
          _isFetchingArea = false;
        });
      }
    }
  }

  /// Clubs de padel de la zone (OpenStreetMap, embarqués dans l'app) autour du centre, sans doublon avec les clubs du
  /// serveur (moins de 200 m).
  Future<List<ClubModel>> _zoneClubsAround(LatLng center, List<ClubModel> serverClubs, double maxDistanceKm) async {
    try {
      await ZoneClubService.instance.load();
      final known = [...serverClubs, ..._loadedClubsMap.values.where((c) => !ZoneClub.isZoneId(c.id))];
      return ZoneClubService.instance
          .near(center.latitude, center.longitude, radiusKm: maxDistanceKm.clamp(10, 150).toDouble(), limit: 300)
          .where((z) => !known.any((c) => ZoneClubService.duplicates(z.$1, c)))
          .map((z) => z.$1.toClubModel(distanceKm: z.$2))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Clubs ajoutés à OpenStreetMap depuis la construction de l'app : la zone affichée est relue en direct (API
  /// publique Overpass), puis les nouveaux clubs rejoignent la carte. En cas d'échec, les clubs embarqués restent.
  Future<void> _refreshLiveClubs(LatLng center, double maxDistanceKm) async {
    final b = _visibleBounds;
    double south, west, north, east;
    if (b != null &&
        b.northeast.latitude - b.southwest.latitude <= 1.2 &&
        b.northeast.longitude - b.southwest.longitude <= 1.6 &&
        b.northeast.longitude > b.southwest.longitude) {
      south = b.southwest.latitude;
      west = b.southwest.longitude;
      north = b.northeast.latitude;
      east = b.northeast.longitude;
    } else {
      final km = math.min(maxDistanceKm, 40.0);
      final dLat = km / 111.0;
      final dLon = km / (111.0 * math.max(0.2, math.cos(center.latitude * math.pi / 180)));
      south = center.latitude - dLat;
      north = center.latitude + dLat;
      west = center.longitude - dLon;
      east = center.longitude + dLon;
    }
    final added = await ZoneClubService.instance.refreshArea(south: south, west: west, north: north, east: east);
    if (!mounted || added == 0) return;
    final serverClubs = _loadedClubsMap.values.where((c) => !ZoneClub.isZoneId(c.id)).toList();
    final zone = await _zoneClubsAround(center, serverClubs, maxDistanceKm);
    if (!mounted) return;
    setState(() {
      for (final club in zone) {
        _loadedClubsMap[club.id] = club;
      }
    });
  }

  /// Clubs que seul Google Maps connaît (service payant, par le serveur PadelUp) : ajoutés à la carte avec les autres.
  /// Rien ne s'affiche de plus si Google n'est pas configuré sur le serveur.
  Future<void> _discoverGoogleClubs(LatLng center, double maxDistanceKm) async {
    final added = await GooglePlaces.discover(
      center.latitude,
      center.longitude,
      radiusKm: math.min(maxDistanceKm, 25.0),
    );
    if (!mounted || added == 0) return;
    final serverClubs = _loadedClubsMap.values.where((c) => !ZoneClub.isZoneId(c.id)).toList();
    final zone = await _zoneClubsAround(center, serverClubs, maxDistanceKm);
    if (!mounted) return;
    setState(() {
      for (final club in zone) {
        _loadedClubsMap.putIfAbsent(club.id, () => club);
      }
    });
  }

  /// Fiche du club : celle de l'app pour un club du serveur, la fiche « zone » (créneaux, réservation) pour un club
  /// OpenStreetMap.
  void _openClub(ClubModel club) {
    final zone = ZoneClub.isZoneId(club.id) ? ZoneClubService.instance.byId(club.id) : null;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => zone != null
            ? ZoneClubScreen(club: zone, distanceKm: club.distance > 0 ? club.distance : null)
            : ClubDetailScreen(club: club),
      ),
    );
  }

  void _onCameraChanged(LatLng center, double zoom, LatLngBounds? bounds) {
    _visibleBounds = bounds;
    _mapCenter = center;
    _mapZoom = zoom;

    // Check if camera moved significantly (> 15km) from last fetched center
    if (_lastFetchedCenter != null) {
      final distanceKm = Geolocator.distanceBetween(
        _lastFetchedCenter!.latitude,
        _lastFetchedCenter!.longitude,
        center.latitude,
        center.longitude,
      ) / 1000.0;

      if (distanceKm > 15 && !_showSearchThisAreaButton) {
        setState(() {
          _showSearchThisAreaButton = true;
        });
      }
    } else {
      setState(() {
        _showSearchThisAreaButton = true;
      });
    }
  }

  void _searchThisArea() {
    double radius = 50;
    if (_mapZoom <= 6) {
      radius = 400;
    } else if (_mapZoom <= 9) {
      radius = 150;
    } else if (_mapZoom <= 12) {
      radius = 60;
    } else {
      radius = 30;
    }

    _fetchClubsForCenter(_mapCenter, maxDistanceKm: radius);
  }

  List<ClubModel> get _allClubsList => _loadedClubsMap.values.toList();

  List<ClubModel> get _filteredClubs {
    final clubs = _allClubsList;
    final platform = _platformFilter(_currentFilter);
    if (platform != null) return clubs.where((club) => _platforms[club.id] == platform).toList();
    switch (_currentFilter) {
      case 'partner':
        return clubs.where((club) => club.isPartner).toList();
      case 'indoor':
        return clubs
            .where((club) => club.courts.any((court) => court.isIndoor) || club.amenities.contains('Intérieur'))
            .toList();
      case 'outdoor':
        return clubs
            .where((club) => club.courts.any((court) => !court.isIndoor) || club.amenities.contains('Extérieur'))
            .toList();
      case 'available':
        return clubs
            .where((club) => club.courts.any((court) => court.isAvailable))
            .toList();
      case 'all':
      default:
        return clubs;
    }
  }

  @override
  Widget build(BuildContext context) {
    final platform = _platformFilter(_currentFilter);
    if (platform != null && !_platformsBusy && _allClubsList.any((c) => !_platforms.containsKey(c.id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePlatforms());
    } else if (platform != null && !_platformsBusy && !_sitesScanning && _sitesToRead.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scanSites());
    }
    if (platform == BookingProvider.playtomic && !_platformsBusy && !_playtomicSearching && !_isLoading) {
      final area = '${(_mapCenter.latitude * 10).round()}:${(_mapCenter.longitude * 10).round()}';
      if (!_playtomicAreas.contains(area)) WidgetsBinding.instance.addPostFrameCallback((_) => _searchPlaytomic());
    }
    final filteredClubs = _filteredClubs;
    // Height covered at the bottom: the dashboard's floating nav bar (reported
    // as bottom padding via extendBody), or the system safe area when this
    // screen is opened on its own. Bottom overlays sit above it.
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Explorer les Clubs', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: AppColors.primaryBlue),
            tooltip: 'Rechercher un club ou une ville',
            onPressed: _showSearchDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryBlue),
            tooltip: 'Rafraîchir les clubs',
            onPressed: () => _fetchClubsForCenter(_mapCenter),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.primaryBlue),
                  SizedBox(height: 16),
                  Text('Chargement de la carte et des clubs...'),
                ],
              ),
            )
          : Stack(
              children: [
                // Main map
                CustomMap(
                  clubs: filteredClubs,
                  center: _mapCenter,
                  zoom: _mapZoom,
                  minZoom: 3.0,
                  maxZoom: 19.0,
                  height: double.infinity,
                  // Keep Google's logo, the map controls and the camera focus
                  // clear of the filter chips (top) and the nav bar (bottom).
                  mapPadding: EdgeInsets.only(top: 56, bottom: bottomInset),
                  onCameraChanged: _onCameraChanged,
                  onClubTapped: (club) {
                    setState(() {
                      _selectedClub = club;
                    });
                  },
                ),

                // Top Controls: Filter Chips
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: _buildFilterChips(),
                ),

                // Onglets Playtomic / Anybuddy : d'où vient la liste.
                if (platform != null)
                  Positioned(
                    top: 56,
                    left: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          if (_platformsBusy || _sitesScanning || (_playtomicSearching && platform == BookingProvider.playtomic)) ...[
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              _platformBanner(platform, filteredClubs.length),
                              style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // "Search this area" floating pill button
                if (_showSearchThisAreaButton)
                  Positioned(
                    top: 66,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: _searchThisArea,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryBlue.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.refresh,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Rechercher dans cette zone',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Area fetching loader indicator
                if (_isFetchingArea)
                  Positioned(
                    top: 66,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Chargement des clubs...',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Clubs count badge
                Positioned(
                  bottom: (_selectedClub != null ? 220 : 16) + bottomInset,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.sports_tennis,
                          size: 15,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${filteredClubs.length} club${filteredClubs.length > 1 ? "s" : ""} affiché${filteredClubs.length > 1 ? "s" : ""}',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Selected club bottom sheet card
                if (_selectedClub != null)
                  Positioned(
                    bottom: bottomInset,
                    left: 0,
                    right: 0,
                    child: _buildClubBottomSheet(),
                  ),
              ],
            ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'all', 'label': 'Tous les clubs', 'icon': Icons.sports_tennis},
      {'key': 'playtomic', 'label': 'Playtomic', 'icon': Icons.event_available},
      {'key': 'anybuddy', 'label': 'Anybuddy', 'icon': Icons.event_available},
      {'key': 'partner', 'label': 'Partenaires', 'icon': Icons.verified},
      {'key': 'indoor', 'label': 'Intérieur', 'icon': Icons.home},
      {'key': 'outdoor', 'label': 'Extérieur', 'icon': Icons.wb_sunny},
      {'key': 'available', 'label': 'Disponibles', 'icon': Icons.check_circle},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final isSelected = _currentFilter == filter['key'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _currentFilter = filter['key'] as String;
                  _selectedClub = null;
                });
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.black : AppColors.inputFill,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isSelected ? AppShadows.buttonShadow : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      filter['icon'] as IconData,
                      size: 14,
                      color: isSelected ? Colors.white : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      filter['label'] as String,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildClubBottomSheet() {
    final club = _selectedClub!;

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  club.name,
                                  style: AppTextStyles.h6.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (club.isPartner) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'PARTENAIRE',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 8,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            club.address.isNotEmpty ? club.address : (club.city.isNotEmpty ? club.city : 'Adresse non spécifiée'),
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() {
                          _selectedClub = null;
                        });
                      },
                      icon: Icon(Icons.close, color: AppColors.textSecondary),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Badges row
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    if (club.realRating != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, size: 12, color: AppColors.textOnPrimary),
                          const SizedBox(width: 3),
                          Text(
                            club.realRating!.toStringAsFixed(1),
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textOnPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (club.distance > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.inputFill,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${club.distance.toStringAsFixed(1)} km',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (club.courtCountLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.inputFill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        club.courtCountLabel!,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        text: 'Voir le Club',
                        type: ButtonType.secondary,
                        height: 44,
                        onPressed: () => _openClub(club),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CustomButton(
                        text: 'Réserver',
                        type: ButtonType.primary,
                        height: 44,
                        onPressed: () async {
                          if (ZoneClub.isZoneId(club.id)) {
                            _openClub(club);
                            return;
                          }
                          if (club.contact.reservationLink != null &&
                              club.contact.reservationLink!.isNotEmpty) {
                            final url = Uri.parse(club.contact.reservationLink!);
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                              return;
                            }
                          }
                          if (!context.mounted) return;
                          _openClub(club);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSearchDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ExploreClubSearchSheet(
        allClubs: _allClubsList,
        me: _myPosition,
        onClubSelected: (club) {
          setState(() {
            _selectedClub = club;
            _loadedClubsMap[club.id] = club;
            _mapCenter = LatLng(
              club.latitude,
              club.longitude,
            );
            _mapZoom = 14.0;
          });
        },
      ),
    );
  }
}

class _ExploreClubSearchSheet extends StatefulWidget {
  final List<ClubModel> allClubs;
  final LatLng2? me;
  final ValueChanged<ClubModel> onClubSelected;

  const _ExploreClubSearchSheet({
    required this.allClubs,
    required this.onClubSelected,
    this.me,
  });

  @override
  State<_ExploreClubSearchSheet> createState() => _ExploreClubSearchSheetState();
}

class _ExploreClubSearchSheetState extends State<_ExploreClubSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ClubModel> _clubs = [];
  List<ClubModel> _savedClubs = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _currentPage = 1;
  bool _hasMore = false;
  int _totalCount = 0;
  String _selectedFilter = 'all'; // 'all', 'playtomic', 'anybuddy', 'favorites', 'partners', 'top_rated'

  /// Recherche à laquelle correspond [_clubs] (pendant la frappe, les clubs affichés sont filtrés sur place).
  String? _loadedQuery;

  /// Onglets Playtomic / Anybuddy : lecture en cours du site des clubs encore inconnus (voir ClubSiteScan).
  bool _sitesScanning = false;
  int _sitesDone = 0, _sitesTotal = 0, _sitesRun = 0;

  static BookingProvider? _platformOf(String key) => BookingProvider.values.where((p) => p.name == key).firstOrNull;

  void _scanSites(List<ClubModel> clubs, String search, BookingProvider platform) {
    final todo = clubs.where((c) => ClubSiteScan.websitesOf(c).isNotEmpty).toList();
    if (todo.isEmpty) return;
    final run = ++_sitesRun;
    bool stale() =>
        !mounted || run != _sitesRun || _selectedFilter != platform.name || _searchController.text.trim() != search;
    setState(() {
      _sitesScanning = true;
      _sitesDone = 0;
      _sitesTotal = todo.length;
    });
    ClubSiteScan.run(
      todo,
      nearLat: widget.me?.lat,
      nearLng: widget.me?.lng,
      max: 25,
      stop: stale,
      onFound: (id, provider) {
        if (stale() || provider != platform) return;
        final club = todo.firstWhere((c) => c.id == id);
        setState(() {
          if (!_clubs.any((c) => c.id == id)) _clubs = [..._clubs, club];
          _totalCount = _clubs.length;
        });
      },
      onChecked: (_) {
        if (!stale()) setState(() => _sitesDone++);
      },
    ).then((_) {
      if (mounted && run == _sitesRun) setState(() => _sitesScanning = false);
    }, onError: (_) {
      if (mounted && run == _sitesRun) setState(() => _sitesScanning = false);
    });
  }

  Timer? _searchDebounceTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSavedClubs();
    _loadInitialClubs();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 150) {
      if (_hasMore && !_isLoadingMore && !_isLoading && _selectedFilter != 'favorites') {
        _loadMoreClubs();
      }
    }
  }

  Future<void> _loadSavedClubs() async {
    try {
      final saved = await SavedClubsService.instance.getSavedClubs();
      if (mounted) {
        setState(() {
          _savedClubs = saved;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadInitialClubs() async {
    setState(() {
      _isLoading = true;
      _currentPage = 1;
      _sitesRun++; // une lecture des sites en cours s'arrête
      _sitesScanning = false;
    });

    if (_selectedFilter == 'favorites') {
      setState(() {
        _isLoading = false;
        _hasMore = false;
      });
      return;
    }

    final search = _searchController.text.trim();
    final filter = _selectedFilter;
    bool stale() => !mounted || _selectedFilter != filter || _searchController.text.trim() != search;
    try {
      // Les clubs du serveur et, pour « Tous », les clubs de padel de la zone (OpenStreetMap, recensement, Sirene),
      // triés par distance. Une ville ou un code postal (« Lille », « 59000 ») donne tous les clubs autour de ce lieu.
      final platform = BookingProvider.values.where((p) => p.name == filter).firstOrNull;
      var all = await NearbyClubs.list(
        search: search,
        me: widget.me,
        isPartner: filter == 'partners' ? true : null,
        minRating: filter == 'top_rated' ? 4.0 : null,
        withZone: filter == 'all' || platform != null,
        withGoogle: true,
      );
      if (all.isEmpty && search.isEmpty && (filter == 'all' || platform != null)) all = widget.allClubs;
      var unknown = const <ClubModel>[];
      if (platform != null) {
        // Onglets Playtomic / Anybuddy : les clubs reliés à la plateforme (voir ClubPlatforms) ; le site des autres
        // est ensuite lu (bouton « Réserver »).
        final found = await ClubPlatforms.forClubs(all);
        unknown = all.where((c) => found[c.id] == null).toList();
        all = all.where((c) => found[c.id] == platform).toList();
      }
      if (stale()) return; // une recherche plus récente est en cours
      setState(() {
        _clubs = all;
        _loadedQuery = search;
        _hasMore = false;
        _totalCount = all.length;
        _isLoading = false;
      });
      if (platform != null) _scanSites(unknown, search, platform);
    } catch (e) {
      if (stale()) return;
      setState(() {
        _clubs = widget.allClubs;
        _loadedQuery = null;
        _hasMore = false;
        _totalCount = widget.allClubs.length;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMoreClubs() async {
    if (_isLoadingMore || !_hasMore || _selectedFilter == 'favorites') return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final nextPage = _currentPage + 1;
      final search = _searchController.text.trim();
      final bool? isPartner = _selectedFilter == 'partners' ? true : null;
      final double? minRating = _selectedFilter == 'top_rated' ? 4.0 : null;

      final data = await ClubService.instance.getClubsPaginated(
        page: nextPage,
        pageSize: 10,
        search: search.isNotEmpty ? search : null,
        isPartner: isPartner,
        minRating: minRating,
      );

      final List<ClubModel> newClubs = data['clubs'] as List<ClubModel>;
      final bool hasMore = data['hasMore'] as bool;

      if (mounted) {
        setState(() {
          _currentPage = nextPage;
          final existingIds = _clubs.map((c) => c.id).toSet();
          for (final club in newClubs) {
            if (!existingIds.contains(club.id)) {
              _clubs.add(club);
            }
          }
          _hasMore = hasMore;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  void _onFilterChanged(String filter) {
    if (_selectedFilter == filter) return;
    setState(() {
      _selectedFilter = filter;
    });
    _loadInitialClubs();
  }

  void _onSearchChanged(String query) {
    setState(() {}); // Instant local fuzzy filter
    if (_selectedFilter != 'favorites') {
      _searchDebounceTimer?.cancel();
      _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
        _loadInitialClubs();
      });
    }
  }

  List<ClubModel> _getDisplayClubs() {
    final query = _searchController.text.trim();
    if (_selectedFilter == 'favorites') {
      if (query.isEmpty) return _savedClubs;
      return _savedClubs.where((club) {
        return FuzzySearchUtils.matches('${club.name} ${club.address} ${club.city}', query);
      }).toList();
    }
    // La recherche faite (nom, ville, code postal, clubs autour d'un lieu) n'est pas refiltrée ; seulement, pendant
    // la frappe, les clubs déjà affichés, en attendant la nouvelle recherche.
    if (query.isNotEmpty && query != _loadedQuery) {
      return _clubs.where((club) {
        return FuzzySearchUtils.matches('${club.name} ${club.address} ${club.city}', query);
      }).toList();
    }
    return _clubs;
  }

  @override
  Widget build(BuildContext context) {
    final displayClubs = _getDisplayClubs();
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final availableHeight = (MediaQuery.of(context).size.height - viewInsetsBottom).clamp(250.0, MediaQuery.of(context).size.height);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: Container(
        height: availableHeight * 0.85,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header title
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Rechercher un club',
                      style: AppTextStyles.h5.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!_isLoading && _selectedFilter != 'favorites' && _totalCount > 0) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${displayClubs.length}/$_totalCount',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        IconButton(
                          icon: Icon(Icons.close, color: AppColors.textSecondary, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Rechercher un club par nom ou ville...',
                    hintStyle: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    prefixIcon: Icon(Icons.search, color: AppColors.textTertiary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear, color: AppColors.textTertiary),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primaryBlue, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),

              // Filter chips
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  children: [
                    _buildFilterChip('all', 'Tous', Icons.grid_view),
                    const SizedBox(width: 8),
                    _buildFilterChip('playtomic', 'Playtomic', Icons.event_available),
                    const SizedBox(width: 8),
                    _buildFilterChip('anybuddy', 'Anybuddy', Icons.event_available),
                    const SizedBox(width: 8),
                    _buildFilterChip('favorites', 'Favoris', Icons.favorite, count: _savedClubs.length),
                    const SizedBox(width: 8),
                    _buildFilterChip('partners', 'Partenaires', Icons.verified),
                    const SizedBox(width: 8),
                    _buildFilterChip('top_rated', 'Top notés (★ 4.0+)', Icons.star),
                  ],
                ),
              ),

              if (_sitesScanning && !_isLoading && _platformOf(_selectedFilter) != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Je regarde le site de ces clubs… ($_sitesDone/$_sitesTotal)',
                          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 8),

              // Clubs List
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.primaryBlue),
                      )
                    : displayClubs.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _selectedFilter == 'favorites' ? Icons.favorite_border : Icons.search_off,
                                  size: 48,
                                  color: AppColors.textTertiary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _selectedFilter == 'favorites'
                                      ? 'Aucun club favori enregistré'
                                      : _sitesScanning && _platformOf(_selectedFilter) != null
                                          ? 'Je regarde le site des clubs…'
                                          : 'Aucun club trouvé',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (!_sitesScanning && _platformOf(_selectedFilter) != null) ...[
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 32),
                                    child: Text(
                                      'Sur la fiche d\'un club, « Comment réserver ici ? » permet d\'indiquer qu\'il est sur '
                                      '${_platformOf(_selectedFilter)!.label}.',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary),
                                    ),
                                  ),
                                ],
                                if (_selectedFilter == 'favorites') ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Ajoutez des clubs à vos favoris pour les retrouver ici',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 4),
                            itemCount: displayClubs.length + 1,
                            itemBuilder: (context, index) {
                              if (index == displayClubs.length) {
                                return _buildFooter(displayClubs.length);
                              }

                              final club = displayClubs[index];
                              return _buildClubTile(club);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, IconData icon, {int? count}) {
    final isSelected = _selectedFilter == key;
    return GestureDetector(
      onTap: () => _onFilterChanged(key),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.black : AppColors.inputFill,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected ? AppShadows.buttonShadow : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? Colors.white : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryLime
                      : const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: isSelected ? AppColors.ink : AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(int loadedCount) {
    if (_selectedFilter == 'favorites') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
        child: Center(
          child: Text(
            'Tous vos clubs favoris sont affichés ($loadedCount clubs)',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    if (_isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Chargement des clubs...',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMoreClubs,
            icon: const Icon(Icons.expand_more, size: 18),
            label: const Text('Charger plus de clubs'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryBlue,
              side: const BorderSide(color: AppColors.primaryBlue),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
      child: Center(
        child: Text(
          'Tous les clubs disponibles sont affichés ($loadedCount clubs)',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildClubTile(ClubModel club) {
    return ClubCard(
      club: club,
      onTap: () {
        widget.onClubSelected(club);
        Navigator.of(context).pop();
      },
    );
  }
}
