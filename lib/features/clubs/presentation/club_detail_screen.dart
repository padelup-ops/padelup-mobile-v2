import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/models/club_model.dart';
import '../../../services/saved_clubs_service.dart';
import 'booking_screen.dart';
import '../../../shared/utils/profile_completion_guard.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../weather/play_weather.dart';
import '../../../shared/models/club_real_data.dart';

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
    await SavedClubsService.instance.getSavedClubs();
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
        AppSnackBar.success(
          context,
          _isSaved ? 'Club ajouté à vos favoris.' : 'Club retiré de vos favoris.',
          duration: const Duration(seconds: 2),
        );
      } else {
        AppSnackBar.error(
          context,
          'Impossible de mettre à jour vos favoris. Veuillez réessayer.',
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
                _buildPlayWeather(),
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
    // 250 on phones as before. Taller on wide screens (unfolded foldables,
    // tablets) so the photos aren't cropped into a thin panorama.
    final width = MediaQuery.sizeOf(context).width;
    final expandedHeight = width < 600 ? 250.0 : math.min(width / 2, 400.0);

    return SliverAppBar(
      expandedHeight: expandedHeight,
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
          child: _isSaving
              ? const SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(
                    _isSaved ? Icons.favorite : Icons.favorite_border,
                    color: _isSaved ? Colors.red : Colors.white,
                  ),
                  onPressed: _toggleSave,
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

  /// Note et prix : seulement s'ils sont réels (avis de joueurs, prix des terrains du club) ; sinon rien.
  Widget _buildRatingAndReviews() {
    final rating = widget.club.realRating;
    final prices = widget.club.courts.map((c) => c.pricePerHour).where((p) => p > 0).toList();
    final minPrice = widget.club.realMinPrice;
    final maxPrice = prices.isNotEmpty ? prices.reduce(math.max) : minPrice;
    if (rating == null && minPrice == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        children: [
          if (rating != null) ...[
            Row(
              children: List.generate(5, (index) {
                return Icon(
                  index < rating.floor()
                      ? Icons.star
                      : index < rating
                          ? Icons.star_half
                          : Icons.star_border,
                  color: AppColors.warning,
                  size: 20,
                );
              }),
            ),
            const SizedBox(width: 8),
            Text(
              rating.toStringAsFixed(1),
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
          ],
          const Spacer(),
          if (minPrice != null)
            Text(
              maxPrice != null && maxPrice > minPrice
                  ? '€${minPrice.toInt()}-${maxPrice.toInt()}/h'
                  : '€${minPrice.toInt()}/h',
              style: AppTextStyles.h6.copyWith(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  /// Météo de jeu : pluie, vent et indice padel des 12 prochaines heures.
  Widget _buildPlayWeather() {
    final club = widget.club;
    if (club.latitude == 0 && club.longitude == 0) return const SizedBox.shrink();
    final indoorOnly = club.courts.isNotEmpty && club.courts.every((c) => c.isIndoor);
    return PlayWeatherSection(
      latitude: club.latitude,
      longitude: club.longitude,
      indoor: indoorOnly,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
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
                onPressed: () async {
                  final latitude = widget.club.latitude;
                  final longitude = widget.club.longitude;
                  final url = Platform.isIOS
                      ? Uri.parse('https://maps.apple.com/?daddr=$latitude,$longitude')
                      : Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude');
                  try {
                    // Modern operating systems restrict package queries, so canLaunchUrl returns false
                    // unless configuration files are updated. Calling launchUrl directly bypasses this.
                    final success = await launchUrl(url, mode: LaunchMode.externalApplication);
                    if (!success && mounted) {
                      AppSnackBar.error(
                        context,
                        "Impossible d'ouvrir l'itinéraire. Vérifiez qu'une application de cartes est installée.",
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      AppSnackBar.error(
                        context,
                        "Impossible d'ouvrir l'itinéraire. Vérifiez qu'une application de cartes est installée.",
                      );
                    }
                  }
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
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder, width: 1.2),
                    boxShadow: AppShadows.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.inputFill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          court.isIndoor ? Symbols.roofing_rounded : Symbols.wb_sunny_rounded,
                          color: AppColors.black,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              court.name,
                              style: AppTextStyles.labelLarge.copyWith(
                                fontWeight: FontWeight.w700,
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '€${court.pricePerHour.toInt()}/hr',
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.black,
                          ),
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

  Widget _buildAmenitiesTab() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Installations et équipements',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              // 2 columns on phones, more on wide screens.
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                childAspectRatio: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: widget.club.amenities.length,
              itemBuilder: (context, index) {
                final amenity = widget.club.amenities[index];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cardBorder, width: 1.2),
                    boxShadow: AppShadows.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _getAmenityIcon(amenity),
                        color: AppColors.black,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          amenity,
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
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
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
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
                    color: isToday ? AppColors.inputFill : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isToday ? AppColors.black : AppColors.cardBorder,
                      width: isToday ? 1.5 : 1.2,
                    ),
                    boxShadow: AppShadows.cardShadow,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            entry.key,
                            style: AppTextStyles.labelLarge.copyWith(
                              fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (isToday) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Aujourd\'hui',
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        entry.value,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: isToday ? AppColors.black : AppColors.textSecondary,
                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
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
    // Prix réel des terrains du club, sinon aucun prix (plus de valeur inventée).
    final realPrice = widget.club.realMinPrice;
    final priceStr = realPrice != null ? '€${realPrice.toStringAsFixed(0)}' : null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(36),
        boxShadow: AppShadows.podShadow,
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          if (priceStr != null)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                priceStr,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                '/heure',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const Spacer(),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.black,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            ),
            onPressed: () async {
              if (!ProfileCompletionGuard.check(context, actionName: 'réserver un terrain')) {
                return;
              }

              // If club has a reservation link, open it; otherwise use booking screen
              if (widget.club.contact.reservationLink != null &&
                  widget.club.contact.reservationLink!.isNotEmpty) {
                final url = Uri.parse(widget.club.contact.reservationLink!);
                try {
                  final success = await launchUrl(url);
                  if (!success && mounted) {
                    AppSnackBar.error(
                      context,
                      "Impossible d'ouvrir la page de réservation du club. Veuillez réessayer.",
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    AppSnackBar.error(
                      context,
                      "Impossible d'ouvrir la page de réservation du club. Veuillez réessayer.",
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
            child: const Text(
              'Réserver',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getAmenityIcon(String amenity) {
    switch (amenity.toLowerCase()) {
      case 'parking':
        return Symbols.local_parking_rounded;
      case 'pro shop':
        return Symbols.store_rounded;
      case 'lockers':
        return Symbols.lock_rounded;
      case 'shower':
        return Symbols.shower_rounded;
      case 'café':
      case 'restaurant':
        return Symbols.restaurant_rounded;
      case 'equipment rental':
        return Symbols.sports_tennis_rounded;
      case 'vip lounge':
        return Symbols.chair_rounded;
      case 'spa':
        return Symbols.spa_rounded;
      case 'personal training':
        return Symbols.fitness_center_rounded;
      default:
        return Symbols.check_circle_rounded;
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