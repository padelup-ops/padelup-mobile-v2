import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/models/club_model.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../clubs/presentation/club_detail_screen.dart';
import '../../zone/zone_clubs.dart';
import '../../zone/zone_club_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  List<ClubModel> _nearbyClubs = [];
  ClubModel? _selectedClub;
  bool _isLoading = true;
  String _currentFilter = 'all';
  LatLng _mapCenter = LatLng(40.4168, -3.7038); // Default to Madrid
  double _mapZoom = 12.0;

  @override
  void initState() {
    super.initState();
    _loadNearbyClubs();
  }

  Future<void> _loadNearbyClubs() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Try to get user's current location
      final position = await LocationService.instance.getCurrentLocation();

      List<ClubModel> clubs;
      if (position != null) {
        // Update map center to user's location
        setState(() {
          _mapCenter = LatLng(position.latitude, position.longitude);
        });

        // Get nearby clubs based on user location
        clubs = await ClubService.instance.getNearbyClubs(
          maxDistanceKm: 500, // Increased to show more clubs on the map
          limit: 100,
        );
      } else {
        // Fall back to all clubs if location not available
        clubs = await ClubService.instance.getAllClubs();
      }

      final merged = await _withZoneClubs(clubs);
      setState(() {
        _nearbyClubs = merged;
        _isLoading = false;
      });
    } catch (e) {
      // If there's an error, try to get all clubs
      final clubs = await ClubService.instance.getAllClubs();
      final merged = await _withZoneClubs(clubs);
      setState(() {
        _nearbyClubs = merged;
        _isLoading = false;
      });
    }
  }

  /// Ajoute les clubs de padel de la zone (OpenStreetMap) autour du centre de la carte, sans doublon avec les clubs
  /// du serveur (moins de 200 m).
  Future<List<ClubModel>> _withZoneClubs(List<ClubModel> serverClubs) async {
    await ZoneClubService.instance.load();
    final zone = ZoneClubService.instance.near(_mapCenter.latitude, _mapCenter.longitude, radiusKm: 60, limit: 300);
    final extra = zone
        .where((z) => !serverClubs.any((c) => ZoneClubService.duplicates(z.$1, c)))
        .map((z) => z.$1.toClubModel(distanceKm: z.$2));
    return [...serverClubs, ...extra];
  }

  /// Fiche du club : celle de l'app pour un club du serveur, la fiche « zone » pour un club OpenStreetMap.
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

  List<ClubModel> get _filteredClubs {
    switch (_currentFilter) {
      case 'available':
        // Show clubs that have at least one available court
        return _nearbyClubs
            .where((club) => club.courts.any((court) => court.isAvailable))
            .toList();
      case 'indoor':
        return _nearbyClubs
            .where((club) => club.courts.any((court) => court.isIndoor) || club.amenities.contains('Intérieur'))
            .toList();
      case 'outdoor':
        return _nearbyClubs
            .where((club) => club.courts.any((court) => !court.isIndoor) || club.amenities.contains('Extérieur'))
            .toList();
      default:
        return _nearbyClubs;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Explorer les Terrains', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                // Main map
                CustomMap(
                  clubs: _filteredClubs,
                  center: _mapCenter,
                  zoom: _mapZoom,
                  height: double.infinity,
                  onClubTapped: (club) {
                    setState(() {
                      _selectedClub = club;
                    });
                  },
                ),

                // Filter chips
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: _buildFilterChips(),
                ),

                // Selected club bottom sheet
                if (_selectedClub != null)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _buildClubBottomSheet(),
                  ),

                // Search button
                Positioned(
                  top: 80,
                  right: 16,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.primaryBlue,
                    onPressed: _showSearchDialog,
                    heroTag: "search_courts",
                    child: const Icon(Icons.search),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'all', 'label': 'Tous les Terrains', 'icon': Icons.sports_tennis},
      {'key': 'available', 'label': 'Disponible', 'icon': Icons.check_circle},
      {'key': 'indoor', 'label': 'Intérieur', 'icon': Icons.home},
      {'key': 'outdoor', 'label': 'Extérieur', 'icon': Icons.wb_sunny},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final isSelected = _currentFilter == filter['key'];
          return Container(
            margin: const EdgeInsets.only(right: 8),
            child: FilterChip(
              selected: isSelected,
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    filter['icon'] as IconData,
                    size: 16,
                    color: isSelected
                        ? AppColors.textOnPrimary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(filter['label'] as String),
                ],
              ),
              onSelected: (selected) {
                setState(() {
                  _currentFilter = filter['key'] as String;
                  _selectedClub = null; // Clear selected club

                  // Zoom to nearest filtered club
                  final filtered = _filteredClubs;
                  if (filtered.isNotEmpty) {
                    // Find the nearest club from the filtered results
                    final nearestClub = filtered.reduce(
                      (curr, next) =>
                          curr.distance < next.distance ? curr : next,
                    );
                    _mapCenter = LatLng(
                      nearestClub.latitude,
                      nearestClub.longitude,
                    );
                    _selectedClub = nearestClub;
                  }
                });
              },
              backgroundColor: AppColors.surface,
              selectedColor: AppColors.primaryBlue,
              labelStyle: AppTextStyles.labelSmall.copyWith(
                color: isSelected
                    ? AppColors.textOnPrimary
                    : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildClubBottomSheet() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedClub!.name,
                            style: AppTextStyles.h6.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _selectedClub!.address,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _selectedClub = null;
                        });
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Icon(Icons.star, size: 16, color: AppColors.warning),
                    const SizedBox(width: 4),
                    Text(
                      '${_selectedClub!.rating}',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(
                      Icons.location_on,
                      size: 16,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_selectedClub!.distance.toStringAsFixed(1)} km',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(
                      Icons.sports_tennis,
                      size: 16,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_selectedClub!.courts.length} terrains',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        text: 'Voir les Détails',
                        type: ButtonType.outline,
                        onPressed: () {
                          _openClub(_selectedClub!);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomButton(
                        text: 'Réserver un Terrain',
                        onPressed: () async {
                          // If club has a reservation link, open it; otherwise navigate to club detail
                          if (_selectedClub!.contact.reservationLink != null &&
                              _selectedClub!.contact.reservationLink!.isNotEmpty) {
                            final url = Uri.parse(_selectedClub!.contact.reservationLink!);
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            } else {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Impossible d\'ouvrir le lien de réservation'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            }
                          } else {
                            // Navigate to club detail for booking
                            _openClub(_selectedClub!);
                          }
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

  void _showFilterOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: 300,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filtrer les Terrains',
                    style: AppTextStyles.h5.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Plus d\'options de filtrage bientôt disponibles...',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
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

  void _showSearchDialog() {
    final searchController = TextEditingController();
    List<ClubModel> searchResults = [];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Rechercher des Terrains',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: searchController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Entrez le nom du club...',
                      hintStyle: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppColors.primaryBlue,
                      ),
                      suffixIcon: searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                setDialogState(() {
                                  searchController.clear();
                                  searchResults = [];
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (query) {
                      setDialogState(() {
                        if (query.isEmpty) {
                          searchResults = [];
                        } else {
                          searchResults = _nearbyClubs
                              .where(
                                (club) =>
                                    club.name.toLowerCase().contains(
                                      query.toLowerCase(),
                                    ) ||
                                    club.address.toLowerCase().contains(
                                      query.toLowerCase(),
                                    ),
                              )
                              .toList();
                        }
                      });
                    },
                  ),
                  if (searchResults.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: searchResults.length,
                        itemBuilder: (context, index) {
                          final club = searchResults[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primaryBlue.withValues(
                                alpha: 0.1,
                              ),
                              child: const Icon(
                                Icons.sports_tennis,
                                color: AppColors.primaryBlue,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              club.name,
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              club.address,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              '${club.distance.toStringAsFixed(1)} km',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              setState(() {
                                _selectedClub = club;
                                _mapCenter = LatLng(
                                  club.latitude,
                                  club.longitude,
                                );
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ] else if (searchController.text.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Aucun club trouvé',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Fermer',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
