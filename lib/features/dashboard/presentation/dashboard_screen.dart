import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../services/match_service.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../../services/notification_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/models/user_model.dart';
import '../../clubs/presentation/clubs_screen.dart';
import '../../clubs/presentation/club_detail_screen.dart';
import '../../matches/presentation/matches_screen.dart';
import '../../explore/presentation/explore_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../profile/presentation/notifications_screen.dart';
import '../../matchmaking/presentation/radar_screen.dart';
import '../../autobook/auto_screens.dart';
import '../../update/update_checker.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late TabController _tabController;
  List<MatchModel> _upcomingMatches = [];
  List<ClubModel> _nearbyClubs = [];
  UserModel? _currentUser;
  bool _isLoading = true;
  bool _locationPermissionDenied = false;
  int _unreadNotificationsCount = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _initializeData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    // Get location permission first
    await _requestLocationPermission();
    // Load all data
    await _loadData();
  }

  Future<void> _requestLocationPermission() async {
    final hasPermission = await LocationService.instance.checkLocationPermission();
    if (!hasPermission) {
      setState(() {
        _locationPermissionDenied = true;
      });
    } else {
      // Get current location
      await LocationService.instance.getCurrentLocation();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get current user profile
      final profileResult = await AuthService.instance.getProfile();
      if (profileResult['success'] == true) {
        _currentUser = profileResult['user'];
      }

      // Fetch upcoming matches
      final matches = await MatchService.instance.getUpcomingMatches();

      // Fetch nearby clubs
      final clubs = _locationPermissionDenied
          ? await ClubService.instance.getAllClubs()
          : await ClubService.instance.getNearbyClubs(maxDistanceKm: 200);

      // Fetch unread notifications count
      final notificationResult = await NotificationService.instance.getUnreadCount();
      final unreadCount = notificationResult['success'] == true
          ? notificationResult['count'] as int
          : 0;

      if (mounted) {
        setState(() {
          _upcomingMatches = matches;
          _nearbyClubs = clubs;
          _unreadNotificationsCount = unreadCount;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(
                index: _selectedIndex,
                children: [
                  _buildHomeTab(),
                  _buildExploreTab(),
                  const RadarScreen(),
                  _buildMatchesTab(),
                  _buildProfileTab(),
                ],
              ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildHomeTab() {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildQuickStats(),
            // Mise à jour disponible (les mises à jour automatiques ne passent pas toujours).
            const UpdateBanner(),
            const AutoBookingHomeCard(),
            _buildUpcomingMatches(),
            _buildNearbyClubs(),
            if (_locationPermissionDenied)
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Card(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.location_off,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Permission de localisation refusée. Activez-la pour voir les clubs à proximité.',
                                style: AppTextStyles.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: 'Ouvrir les paramètres',
                          type: ButtonType.outline,
                          height: 36,
                          onPressed: () async {
                            await LocationService.instance.openAppSettings();
                            // After returning from settings, try to get location again
                            await _requestLocationPermission();
                            if (!_locationPermissionDenied) {
                              await _loadData();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExploreTab() {
    return const ExploreScreen();
  }

  Widget _buildMatchesTab() {
    return const MatchesScreen();
  }

  Widget _buildProfileTab() {
    return const ProfileScreen();
  }

  Widget _buildHeader() {
    if (_currentUser == null) {
      // Show loading or placeholder
      return const Padding(
        padding: EdgeInsets.all(24.0),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final username = _currentUser!.name;
    final firstLetter = username.isNotEmpty ? username[0].toUpperCase() : 'U';

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primaryBlue,
            backgroundImage: _currentUser!.avatar != null && _currentUser!.avatar!.isNotEmpty
                ? NetworkImage(_currentUser!.avatar!)
                : null,
            child: _currentUser!.avatar == null || _currentUser!.avatar!.isEmpty
                ? Text(
                    firstLetter,
                    style: AppTextStyles.h6.copyWith(
                      color: AppColors.textOnPrimary,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bon retour,',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  username,
                  style: AppTextStyles.h5.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Badge(
              label: _unreadNotificationsCount > 0
                  ? Text('$_unreadNotificationsCount')
                  : null,
              isLabelVisible: _unreadNotificationsCount > 0,
              backgroundColor: AppColors.error,
              textColor: AppColors.textOnPrimary,
              child: const Icon(
                Icons.notifications_outlined,
                color: AppColors.textPrimary,
              ),
            ),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
              // Refresh unread count after returning from notifications
              _loadData();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats() {
    if (_currentUser == null) {
      return const SizedBox.shrink();
    }

    // Use default values if stats are not available
    final matchesPlayed = _currentUser?.stats?.matchesPlayed ?? 0;
    final winRate = _currentUser?.stats?.winRate ?? 0.0;
    final skillLevel = _currentUser?.skillLevel ?? 5;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryBlue, AppColors.primaryBlueDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBlue.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildStatItem(
                'Matchs',
                '$matchesPlayed',
                Icons.sports_tennis,
              ),
            ),
            Container(
              width: 1,
              height: 40,
              color: AppColors.textOnPrimary.withValues(alpha: 0.3),
            ),
            Expanded(
              child: _buildStatItem(
                'Taux de victoire',
                '${(winRate).toInt()}%',
                Icons.emoji_events,
              ),
            ),
            Container(
              width: 1,
              height: 40,
              color: AppColors.textOnPrimary.withValues(alpha: 0.3),
            ),
            Expanded(
              child: _buildStatItem(
                'Niveau',
                '$skillLevel/8',
                Icons.trending_up,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(
          icon,
          color: AppColors.textOnPrimary,
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: AppTextStyles.h6.copyWith(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.textOnPrimary.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingMatches() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Prochains matchs',
                style: AppTextStyles.h5.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              CustomButton(
                text: 'Voir tout',
                type: ButtonType.text,
                isExpanded: false,
                height: 32,
                onPressed: () {
                  setState(() {
                    _selectedIndex = 3; // Navigate to matches tab
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          _upcomingMatches.isEmpty
              ? _buildEmptyMatchesState()
              : SizedBox(
                  height: 180,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _upcomingMatches.length,
                    itemBuilder: (context, index) {
                      return _buildMatchCard(_upcomingMatches[index]);
                    },
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildEmptyMatchesState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.sports_tennis,
                size: 48,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Aucun match à venir',
              style: AppTextStyles.h6.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Rejoignez ou créez un match pour commencer',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            CustomButton(
              text: 'Parcourir les matchs',
              type: ButtonType.outline,
              isExpanded: false,
              height: 36,
              onPressed: () {
                setState(() {
                  _selectedIndex = 3; // Navigate to matches tab
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchCard(MatchModel match) {
    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getMatchTypeColor(match.type).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  match.type.name.toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: _getMatchTypeColor(match.type),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${match.players.where((p) => p.status == PlayerStatus.confirmed).length}/${match.maxPlayers}',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            match.title,
            style: AppTextStyles.h6.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            match.location.clubName,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.schedule,
                size: 16,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 4),
              Text(
                '${match.dateTime.day}/${match.dateTime.month} at ${match.dateTime.hour}:${match.dateTime.minute.toString().padLeft(2, '0')}',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.euro,
                size: 16,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 4),
              Text(
                '${match.pricePerPlayer.toStringAsFixed(2)} par joueur',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNearbyClubs() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Clubs à proximité',
                style: AppTextStyles.h5.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              CustomButton(
                text: 'Voir tout',
                type: ButtonType.text,
                isExpanded: false,
                height: 32,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const ClubsScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _nearbyClubs.take(3).length,
            itemBuilder: (context, index) {
              return _buildClubCard(_nearbyClubs[index]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildClubCard(ClubModel club) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ClubDetailScreen(club: club),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 60,
              height: 60,
              color: AppColors.divider,
              child: const Icon(
                Icons.sports_tennis,
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  club.name,
                  style: AppTextStyles.h6.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (club.distance != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '${club.distance.toStringAsFixed(1)} km',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: AppColors.textTertiary,
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primaryBlue,
        unselectedItemColor: AppColors.textTertiary,
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore),
            label: 'Explorer',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.radar_outlined),
            activeIcon: Icon(Icons.radar),
            label: 'Radar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.sports_tennis_outlined),
            activeIcon: Icon(Icons.sports_tennis),
            label: 'Matchs',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outlined),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Color _getMatchTypeColor(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return AppColors.secondary;
      case MatchType.competitive:
        return AppColors.primaryBlue;
      case MatchType.tournament:
        return AppColors.warning;
      case MatchType.training:
        return AppColors.courtGreen;
    }
  }
}