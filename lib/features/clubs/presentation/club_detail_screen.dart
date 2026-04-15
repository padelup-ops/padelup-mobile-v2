import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/models/club_model.dart';
import '../../../services/saved_clubs_service.dart';
import 'booking_screen.dart';

class ClubDetailScreen extends StatefulWidget {
  final ClubModel club;

  const ClubDetailScreen({
    super.key,
    required this.club,
  });

  @override
  State<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends State<ClubDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentImageIndex = 0;
  bool _isSaved = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkIfSaved();
  }

  Future<void> _checkIfSaved() async {
    final savedClubs = await SavedClubsService.instance.getSavedClubs();
    if (mounted) {
      setState(() {
        _isSaved = SavedClubsService.instance.isClubSaved(widget.club.id);
      });
    }
  }

  Future<void> _toggleSave() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    final success = await SavedClubsService.instance.toggleSaveClub(widget.club.id);

    if (mounted) {
      setState(() {
        _isSaving = false;
        if (success) {
          _isSaved = !_isSaved;
        }
      });

      // Show feedback
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isSaved ? 'Club ajouté aux favoris' : 'Club retiré des favoris'),
            duration: const Duration(seconds: 2),
            backgroundColor: AppColors.secondary,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Échec de la mise à jour du statut favori'),
            duration: Duration(seconds: 2),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                _buildRatingAndReviews(),
                _buildLocationMap(),
                _buildTabSection(),
                _buildTabContent(),
                const SizedBox(height: 100), // Space for FAB
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _buildBookingFAB(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 250,
      pinned: true,
      backgroundColor: AppColors.surface,
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: IconButton(
            icon: Icon(
              _isSaved ? Icons.favorite : Icons.favorite_border,
              color: _isSaved ? Colors.red : Colors.white,
            ),
            onPressed: _isSaving ? null : _toggleSave,
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.club.images.isNotEmpty)
              PageView.builder(
                itemCount: widget.club.images.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentImageIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Image.network(
                    widget.club.images[index],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        child: Icon(
                          Icons.sports_tennis,
                          size: 64,
                          color: AppColors.primaryBlue,
                        ),
                      );
                    },
                  );
                },
              )
            else if (widget.club.primaryPhoto != null && widget.club.primaryPhoto!.isNotEmpty)
              Image.network(
                widget.club.primaryPhoto!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                    child: Icon(
                      Icons.sports_tennis,
                      size: 64,
                      color: AppColors.primaryBlue,
                    ),
                  );
                },
              )
            else
              Container(
                color: AppColors.primaryBlue.withValues(alpha: 0.1),
                child: Icon(
                  Icons.sports_tennis,
                  size: 64,
                  color: AppColors.primaryBlue,
                ),
              ),
            // Image indicators
            if (widget.club.images.length > 1)
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: widget.club.images.asMap().entries.map((entry) {
                    return Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: entry.key == _currentImageIndex
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.5),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.club.name,
                  style: AppTextStyles.h3.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.club.isPartner)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'PARTENAIRE',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textOnPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.location_on,
                size: 16,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  widget.club.address,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                '${widget.club.distance.toStringAsFixed(1)} km',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.primaryBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRatingAndReviews() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        children: [
          Row(
            children: List.generate(5, (index) {
              return Icon(
                index < widget.club.rating.floor()
                    ? Icons.star
                    : index < widget.club.rating
                        ? Icons.star_half
                        : Icons.star_border,
                color: AppColors.warning,
                size: 20,
              );
            }),
          ),
          const SizedBox(width: 8),
          Text(
            '${widget.club.rating}',
            style: AppTextStyles.h6.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '(${widget.club.reviewCount} avis)',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            '€${widget.club.priceRange.min.toInt()}-${widget.club.priceRange.max.toInt()}/hr',
            style: AppTextStyles.h6.copyWith(
              color: AppColors.primaryBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationMap() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Localisation',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          CustomMap(
            clubs: [widget.club],
            center: LatLng(widget.club.latitude, widget.club.longitude),
            zoom: 15.0,
            height: 200,
            showUserLocation: false,
            enableInteraction: false,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.location_on,
                size: 16,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.club.address,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              CustomButton(
                text: 'Obtenir l\'itinéraire',
                type: ButtonType.text,
                isExpanded: false,
                height: 32,
                onPressed: () {
                  // Handle directions
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSection() {
    return Container(
      margin: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppColors.primaryBlue,
        labelColor: AppColors.primaryBlue,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: AppTextStyles.labelMedium,
        tabs: const [
          Tab(text: 'Terrains'),
          Tab(text: 'Équipements'),
          Tab(text: 'Horaires'),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    return SizedBox(
      height: 300,
      child: TabBarView(
        controller: _tabController,
        children: [
          _buildCourtsTab(),
          _buildAmenitiesTab(),
          _buildHoursTab(),
        ],
      ),
    );
  }

  Widget _buildCourtsTab() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Terrains disponibles',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: widget.club.courts.length,
              itemBuilder: (context, index) {
                final court = widget.club.courts[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: court.isIndoor
                              ? AppColors.primaryBlue.withValues(alpha: 0.1)
                              : AppColors.secondary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          court.isIndoor ? Icons.home : Icons.wb_sunny,
                          color: court.isIndoor ? AppColors.primaryBlue : AppColors.secondary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              court.name,
                              style: AppTextStyles.labelLarge.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${court.type} • ${court.isIndoor ? 'Intérieur' : 'Extérieur'}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '€${court.pricePerHour.toInt()}/hr',
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'par heure',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenitiesTab() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Installations et équipements',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: widget.club.amenities.length,
              itemBuilder: (context, index) {
                final amenity = widget.club.amenities[index];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _getAmenityIcon(amenity),
                        color: AppColors.primaryBlue,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          amenity,
                          style: AppTextStyles.labelMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHoursTab() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Heures d\'ouverture',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: widget.club.openingHours.entries.map((entry) {
                final isToday = _isToday(entry.key);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: isToday ? AppColors.primaryBlue.withValues(alpha: 0.1) : AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isToday ? AppColors.primaryBlue : AppColors.divider,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        entry.key,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: isToday ? FontWeight.w600 : FontWeight.w500,
                          color: isToday ? AppColors.primaryBlue : AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        entry.value,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: isToday ? AppColors.primaryBlue : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingFAB() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      width: double.infinity,
      child: CustomButton(
        text: 'Réserver un terrain',
        onPressed: () async {
          // If club has a reservation link, open it; otherwise use booking screen
          if (widget.club.contact.reservationLink != null &&
              widget.club.contact.reservationLink!.isNotEmpty) {
            final url = Uri.parse(widget.club.contact.reservationLink!);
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
            // Fall back to in-app booking screen
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => BookingScreen(club: widget.club),
              ),
            );
          }
        },
        leading: const Icon(
          Icons.event_available,
          color: AppColors.textOnPrimary,
          size: 20,
        ),
      ),
    );
  }

  IconData _getAmenityIcon(String amenity) {
    switch (amenity.toLowerCase()) {
      case 'parking':
        return Icons.local_parking;
      case 'pro shop':
        return Icons.store;
      case 'lockers':
        return Icons.lock;
      case 'shower':
        return Icons.shower;
      case 'café':
      case 'restaurant':
        return Icons.restaurant;
      case 'equipment rental':
        return Icons.sports_tennis;
      case 'vip lounge':
        return Icons.airline_seat_recline_extra;
      case 'spa':
        return Icons.spa;
      case 'personal training':
        return Icons.fitness_center;
      default:
        return Icons.check_circle;
    }
  }

  bool _isToday(String dayName) {
    final today = DateTime.now().weekday;
    final dayMap = {
      'Lundi': 1,
      'Mardi': 2,
      'Mercredi': 3,
      'Jeudi': 4,
      'Vendredi': 5,
      'Samedi': 6,
      'Dimanche': 7,
    };
    return dayMap[dayName] == today;
  }
}