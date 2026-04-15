import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../../shared/models/club_model.dart';
import 'club_detail_screen.dart';

class ClubsScreen extends StatefulWidget {
  const ClubsScreen({super.key});

  @override
  State<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends State<ClubsScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  List<ClubModel> _clubs = [];
  List<ClubModel> _filteredClubs = [];
  bool _isLoading = true;
  String _selectedFilter = 'Tous';
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final List<String> _filters = ['Tous', 'À proximité', 'Partenaires', 'Les mieux notés'];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);
    _loadClubs();
    _animationController.forward();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadClubs() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Try to get user's location for distance calculation
      final position = await LocationService.instance.getCurrentLocation();

      List<ClubModel> clubs;
      if (position != null) {
        // If we have location, get clubs with distance data
        clubs = await ClubService.instance.getNearbyClubs(
          maxDistanceKm: 1000, // Get all clubs within 1000km with distance data
          limit: 100,
        );
      } else {
        // Fallback to all clubs without distance
        clubs = await ClubService.instance.getAllClubs();
      }

      setState(() {
        _clubs = clubs;
        _filteredClubs = clubs;
        _isLoading = false;
      });
    } catch (e) {
      // On error, still try to show something
      final clubs = await ClubService.instance.getAllClubs();
      setState(() {
        _clubs = clubs;
        _filteredClubs = clubs;
        _isLoading = false;
      });
    }
  }

  void _filterClubs(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredClubs = _applySelectedFilter(_clubs);
      } else {
        _filteredClubs = _clubs
            .where((club) =>
                club.name.toLowerCase().contains(query.toLowerCase()) ||
                club.address.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  List<ClubModel> _applySelectedFilter(List<ClubModel> clubs) {
    switch (_selectedFilter) {
      case 'À proximité':
        // Filter clubs within 150km (increased for better results)
        // Only show clubs with distance data
        return clubs.where((club) =>
          club.distance > 0 && club.distance <= 150.0
        ).toList();
      case 'Partenaires':
        return clubs.where((club) => club.isPartner).toList();
      case 'Les mieux notés':
        // Show clubs with rating 4.5 or higher
        return clubs.where((club) => club.rating >= 4.5).toList();
      default:
        return clubs;
    }
  }

  void _onFilterSelected(String filter) {
    setState(() {
      _selectedFilter = filter;
      _filteredClubs = _applySelectedFilter(_clubs);
    });
    _searchController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Trouver des clubs', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.map_outlined, color: AppColors.textPrimary),
            onPressed: () {
              // Navigate to map view
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildSearchSection(),
                  _buildFilterSection(),
                  Expanded(child: _buildClubsList()),
                ],
              ),
            ),
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: CustomTextField(
        controller: _searchController,
        hint: 'Rechercher des clubs par nom ou localisation...',
        prefixIcon: const Icon(
          Icons.search,
          color: AppColors.textTertiary,
        ),
        onChanged: _filterClubs,
      ),
    );
  }

  Widget _buildFilterSection() {
    return Container(
      height: 50,
      margin: const EdgeInsets.symmetric(horizontal: 24.0),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = filter == _selectedFilter;
          
          return Container(
            margin: const EdgeInsets.only(right: 12),
            child: FilterChip(
              label: Text(
                filter,
                style: AppTextStyles.labelMedium.copyWith(
                  color: isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              selected: isSelected,
              onSelected: (_) => _onFilterSelected(filter),
              backgroundColor: AppColors.surface,
              selectedColor: AppColors.primaryBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? AppColors.primaryBlue : AppColors.border,
                ),
              ),
              elevation: 0,
              pressElevation: 2,
            ),
          );
        },
      ),
    );
  }

  Widget _buildClubsList() {
    if (_filteredClubs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 16),
            Text(
              'Aucun club trouvé',
              style: AppTextStyles.h6.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Essayez d\'ajuster votre recherche ou vos filtres',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24.0),
      itemCount: _filteredClubs.length,
      itemBuilder: (context, index) {
        return _buildClubCard(_filteredClubs[index]);
      },
    );
  }

  Widget _buildClubCard(ClubModel club) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _navigateToClubDetail(club),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Club Image/Icon
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        image: (club.images.isNotEmpty || (club.primaryPhoto != null && club.primaryPhoto!.isNotEmpty))
                            ? DecorationImage(
                                image: NetworkImage(club.images.isNotEmpty ? club.images.first : club.primaryPhoto!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: (club.images.isEmpty && (club.primaryPhoto == null || club.primaryPhoto!.isEmpty))
                          ? Icon(
                              Icons.sports_tennis,
                              color: AppColors.primaryBlue,
                              size: 32,
                            )
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  club.name,
                                  style: AppTextStyles.h6.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (club.isPartner) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'PARTENAIRE',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.textOnPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 9,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.star,
                                size: 16,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${club.rating}',
                                style: AppTextStyles.labelMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '(${club.reviewCount})',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                              const Spacer(),
                              if (club.distance > 0)
                                Text(
                                  '${club.distance.toStringAsFixed(1)} km',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            club.address,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoChip(
                      Icons.sports_tennis,
                      '${club.courts.length} Terrains',
                    ),
                    const SizedBox(width: 12),
                    _buildInfoChip(
                      Icons.euro,
                      '${club.priceRange.min.toInt()}-${club.priceRange.max.toInt()}€',
                    ),
                    const Spacer(),
                    CustomButton(
                      text: 'Voir les détails',
                      type: ButtonType.outline,
                      isExpanded: false,
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      onPressed: () => _navigateToClubDetail(club),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToClubDetail(ClubModel club) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ClubDetailScreen(club: club),
      ),
    );
  }
}