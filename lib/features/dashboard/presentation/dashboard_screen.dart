import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/floating_dock_nav_bar.dart';
import '../../matches/presentation/match_detail_screen.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../services/match_service.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/fcm_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/models/user_model.dart';
import '../../clubs/presentation/clubs_screen.dart';
import '../../clubs/presentation/club_detail_screen.dart';
import '../../matches/presentation/matches_screen.dart';
import '../../explore/presentation/explore_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../profile/presentation/notifications_screen.dart';
import '../../../services/booking_service.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/widgets/dashboard_hero_stats_card.dart';
import '../../matches/presentation/create_match_screen.dart';
import '../../../shared/utils/profile_completion_guard.dart';
import '../../matches/presentation/player_rating_screen.dart';
import '../../matches/widgets/finish_match_dialog.dart';
import '../../matches/widgets/solo_victory_dialog.dart';
import '../../../shared/widgets/app_prompt_dialog.dart';
import '../../../services/app_update_service.dart';
import '../../../services/deep_link_service.dart';
import '../../../core/services/storage_service.dart';
import '../../matches/widgets/shared_match_invite_sheet.dart';
import 'widgets/dashboard_activities_section.dart';
import '../../season/seasons.dart';
import '../../../shared/models/club_real_data.dart';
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
  List<MatchModel> _myCreatedMatches = [];
  List<MatchModel> _availableMatches = [];
  List<MatchModel> _joinedMatches = [];
  List<ClubModel> _nearbyClubs = [];
  UserModel? _currentUser;
  bool _isLoading = true;
  bool _locationPermissionDenied = false;
  int _unreadNotificationsCount = 0;
  StreamSubscription<RemoteMessage>? _fcmSubscription;
  StreamSubscription<RemoteMessage>? _fcmOpenedSubscription;
  static bool _hasPromptedRatingThisSession = false;
  bool _isOpeningSharedMatch = false;
  bool _hasShownSharedMatch = false;
  List<BookingModel> _bookings = [];
  int _matchesPlayed = 0;
  int _matchesWon = 0;
  double _winRate = 0.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initializeData();
    _listenToForegroundNotifications();
    // Share links: one may be waiting (cold start, or received before login),
    // and more can arrive while the app is open.
    DeepLinkService.instance.pendingShareCode.addListener(_onPendingShareCode);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingSharedMatch());
  }

  void _onPendingShareCode() {
    if (DeepLinkService.instance.pendingShareCode.value == null) return;
    // Not from inside the notifier's own notification.
    Future.microtask(_openPendingSharedMatch);
  }

  /// Opens the match of a share link the app was launched (or resumed) with.
  Future<void> _openPendingSharedMatch() async {
    if (!mounted || _isOpeningSharedMatch) return;
    final code = DeepLinkService.instance.takePendingShareCode();
    if (code == null) return;

    _isOpeningSharedMatch = true;
    _hasShownSharedMatch = true;
    try {
      final match = await MatchService.instance.getMatchByShareCode(code);
      if (!mounted) return;
      if (match == null) {
        AppSnackBar.error(
          context,
          'Ce match est introuvable. Il a peut-être été supprimé.',
        );
        return;
      }
      await SharedMatchInviteSheet.show(
        context,
        match: match,
        onOpenMatch: ({required bool autoJoin}) {
          if (!mounted) return;
          Navigator.of(context)
              .push(MaterialPageRoute(
                builder: (context) => MatchDetailScreen(match: match, autoJoin: autoJoin),
              ))
              .then((_) => _loadData());
        },
      );
    } finally {
      _isOpeningSharedMatch = false;
    }
    // Another link may have come in while this one was open.
    if (mounted && DeepLinkService.instance.pendingShareCode.value != null) {
      _openPendingSharedMatch();
    }
  }

  void _listenToForegroundNotifications() {
    _fcmSubscription = FCMService.instance.onForegroundMessage.listen((RemoteMessage message) {
      if (!mounted) return;

      setState(() {
        _unreadNotificationsCount++;
      });

      final title = message.notification?.title ?? 'Notification';
      final body = message.notification?.body ?? '';
      final notifType = message.data['type'] ?? message.data['notification_type'];
      final isRatingPrompt = notifType == 'match_ended' ||
          message.data['action'] == 'rate_match' ||
          body.toLowerCase().contains('évaluer') ||
          body.toLowerCase().contains('noter');
      final matchIdStr = message.data['match_id'];
      final matchId = matchIdStr != null ? int.tryParse(matchIdStr.toString()) : null;

      // When match ends / rating prompt, suppress bottom snackbar to keep only the modal prompt
      if (isRatingPrompt) {
        if (!_hasPromptedRatingThisSession && matchId != null) {
          _openRatingForMatchId(matchId);
        }
        return;
      }

      AppSnackBar.info(
        context,
        body,
        title: title,
        icon: Icons.notifications_rounded,
        duration: const Duration(seconds: 5),
        actionLabel: 'Voir',
        onAction: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const NotificationsScreen()),
          ).then((_) => _loadData());
        },
      );
    });

    // Listen to push notification clicks that open the app
    _fcmOpenedSubscription = FCMService.instance.onMessageOpenedApp.listen((RemoteMessage message) {
      if (!mounted) return;
      _handlePushNotificationTap(message.data);
    });
  }

  Future<void> _handlePushNotificationTap(Map<String, dynamic> data) async {
    final type = data['type'] ?? data['notification_type'];
    final matchIdStr = data['match_id'];
    if (matchIdStr == null) return;
    final matchId = int.tryParse(matchIdStr.toString());
    if (matchId == null) return;

    if (type == 'match_ended' || data['action'] == 'rate_match') {
      await _openRatingForMatchId(matchId);
    } else {
      final match = await MatchService.instance.getMatchById(matchId);
      if (match != null && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => MatchDetailScreen(match: match)),
        ).then((_) => _loadData());
      }
    }
  }

  Future<void> _openRatingForMatchId(int matchId) async {
    final match = await MatchService.instance.getMatchById(matchId);
    if (match == null || !mounted) return;

    // An older "match ended" notification for a match cancelled since:
    // there is no result to declare, just show the match.
    if (match.status == MatchStatus.cancelled) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => MatchDetailScreen(match: match)),
      ).then((_) => _loadData());
      return;
    }

    final currentUserId = StorageService.getUserId()?.toString();
    final playersToRate = match.players.where((p) =>
      p.status == PlayerStatus.confirmed &&
      p.userId != currentUserId &&
      p.userId != null
    ).toList();

    final isOrganizer = match.organizerId == currentUserId;
    final winnerDefined = match.winnerIds.isNotEmpty;

    _hasPromptedRatingThisSession = true;

    if (isOrganizer && match.isSoloMatch) {
      await SoloVictoryDialog.show(context, match, onRecorded: _loadData);
    } else if (isOrganizer && !winnerDefined) {
      _showCreatorEndMatchPrompt(match, playersToRate);
    } else if (playersToRate.isNotEmpty) {
      _showPlayerRatingModal(match, playersToRate);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => MatchDetailScreen(match: match)),
      ).then((_) => _loadData());
    }
  }

  @override
  void dispose() {
    DeepLinkService.instance.pendingShareCode.removeListener(_onPendingShareCode);
    _fcmSubscription?.cancel();
    _fcmOpenedSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    // Check if an app update is required
    await _checkAppUpdateRequirement();
    // Get location permission first
    await _requestLocationPermission();
    // Load all data
    await _loadData();
    // Check if user has an unrated completed match (not on top of a shared
    // match invitation; it'll come up next launch)
    if (!_hasShownSharedMatch) {
      await _checkPendingRatingMatch();
    }
  }

  Future<void> _checkAppUpdateRequirement() async {
    try {
      final updateResult = await AppUpdateService.instance.checkForUpdates();
      if (updateResult.status == UpdateStatus.forceUpdate && mounted) {
        AppUpdateService.showForceUpdateModal(context, updateResult);
      }
    } catch (e) {
      debugPrint('Error checking app update in dashboard: $e');
    }
  }

  Future<void> _checkPendingRatingMatch() async {
    if (_hasPromptedRatingThisSession) return;
    try {
      final pendingData = await MatchService.instance.getPendingRatingMatch();
      if (pendingData == null || !mounted) return;

      final match = pendingData['match'] as MatchModel;
      // The backend skips cancelled matches; guard anyway.
      if (match.status == MatchStatus.cancelled) return;
      final isOrganizer = pendingData['is_organizer'] == true;
      final winnerDefined = pendingData['winner_defined'] == true;
      final currentUserId = StorageService.getUserId()?.toString();

      final playersToRate = match.players.where((p) =>
        p.status == PlayerStatus.confirmed &&
        p.userId != currentUserId &&
        p.userId != null
      ).toList();

      _hasPromptedRatingThisSession = true;

      if (isOrganizer && match.isSoloMatch) {
        // Played alone: they win by default. Show it once per match, since
        // this check keeps returning the match for 48 h.
        if (!StorageService.hasSeenSoloVictory(match.id)) {
          await SoloVictoryDialog.show(context, match, onRecorded: _loadData);
        }
      } else if (isOrganizer && !winnerDefined) {
        _showCreatorEndMatchPrompt(match, playersToRate);
      } else if (playersToRate.isNotEmpty) {
        _showPlayerRatingModal(match, playersToRate);
      }
    } catch (e) {
      debugPrint('Error checking pending rating match: $e');
    }
  }

  /// "Votre match « X »" or "Votre match" when it has no title.
  String _yourMatchLabel(MatchModel match) {
    final title = match.title.trim();
    return title.isEmpty ? 'Votre match' : 'Votre match « $title »';
  }

  void _showPlayerRatingModal(MatchModel match, List<PlayerSlot> playersToRate) {
    if (!mounted) return;
    AppPromptDialog.show(
      context,
      icon: Icons.star_rounded,
      title: 'Évaluez votre match !',
      message: '${_yourMatchLabel(match)} est terminé. Notez vos partenaires '
          'pour garder un bon esprit sportif.',
      noteIcon: Icons.timer_outlined,
      note: 'Vous avez 48 h après le match pour noter les joueurs.',
      primaryLabel: 'Noter les joueurs',
      secondaryLabel: 'Plus tard',
      onPrimary: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PlayerRatingScreen(
              match: match,
              playersToRate: playersToRate,
            ),
          ),
        ).then((_) => _loadData());
      },
    );
  }

  void _showCreatorEndMatchPrompt(MatchModel match, List<PlayerSlot> playersToRate) {
    if (!mounted) return;
    AppPromptDialog.show(
      context,
      icon: Icons.emoji_events_rounded,
      title: 'Résultat du match',
      message: "${_yourMatchLabel(match)} est terminé. En tant qu'organisateur, "
          'déclarez les vainqueurs, puis notez les participants.',
      noteIcon: Icons.schedule_rounded,
      noteIconColor: AppColors.goldMedal,
      note: 'Sans réponse de votre part sous 48 h, vous serez désigné '
          'vainqueur par défaut.',
      primaryLabel: 'Déclarer les vainqueurs',
      secondaryLabel: 'Plus tard',
      onPrimary: () {
        FinishMatchDialog.show(context, match, () {
          _loadData();
          if (playersToRate.isNotEmpty && mounted) {
            _showPlayerRatingModal(match, playersToRate);
          }
        });
      },
    );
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
      if (profileResult['success'] == true && profileResult['user'] != null) {
        _currentUser = profileResult['user'];
      }

      int completedCount = 0;
      int wonCount = 0;

      try {
        if (_currentUser != null) {
          final currentUserId = int.tryParse(_currentUser!.id);
          final allMatches = await MatchService.instance.getMyMatches();
          if (currentUserId != null) {
            for (final match in allMatches) {
              if (match.status == MatchStatus.completed) {
                completedCount++;
                if (match.winnerIds.contains(currentUserId)) {
                  wonCount++;
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error calculating match stats: $e');
      }

      final computedWinRate = completedCount > 0 ? (wonCount / completedCount) * 100 : 0.0;

      // Use user stats as fallback if completedCount is 0
      final finalMatchesPlayed = completedCount > 0
          ? completedCount
          : (_currentUser?.stats.matchesPlayed ?? 0);
      final finalMatchesWon = wonCount > 0
          ? wonCount
          : (_currentUser?.stats.matchesWon ?? 0);
      final finalWinRate = (completedCount > 0 && wonCount > 0)
          ? computedWinRate
          : (_currentUser?.stats.winRate ?? 0.0);

      // Fetch upcoming matches and categories in parallel
      List<MatchModel> upcomingMatches = [];
      List<MatchModel> myCreatedMatches = [];
      List<MatchModel> availableMatches = [];
      List<MatchModel> joinedMatches = [];
      try {
        final matchResults = await Future.wait([
          MatchService.instance.getUpcomingMatches(),
          MatchService.instance.getMyCreatedMatches(),
          MatchService.instance.getAvailableMatches(),
          MatchService.instance.getJoinedMatches(),
        ]);
        upcomingMatches = matchResults[0];
        myCreatedMatches = matchResults[1];
        availableMatches = matchResults[2];
        joinedMatches = matchResults[3];
      } catch (e) {
        debugPrint('Error loading matches in dashboard: $e');
      }

      // Fetch nearby clubs
      List<ClubModel> clubs = [];
      try {
        clubs = _locationPermissionDenied
            ? await ClubService.instance.getAllClubs()
            : await ClubService.instance.getNearbyClubs(maxDistanceKm: 200);
      } catch (_) {}

      // Fetch user bookings
      List<BookingModel> bookings = [];
      try {
        bookings = await BookingService.instance.getBookings();
      } catch (_) {}

      // Fetch unread notifications count
      int unreadCount = 0;
      try {
        final notificationResult = await NotificationService.instance.getUnreadCount();
        if (notificationResult['success'] == true) {
          unreadCount = notificationResult['count'] as int;
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _upcomingMatches = upcomingMatches;
          _myCreatedMatches = myCreatedMatches;
          _availableMatches = availableMatches;
          _joinedMatches = joinedMatches;
          _nearbyClubs = clubs;
          _bookings = bookings;
          _unreadNotificationsCount = unreadCount;
          _matchesPlayed = finalMatchesPlayed;
          _matchesWon = finalMatchesWon;
          _winRate = finalWinRate;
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
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(
                index: _selectedIndex,
                children: [
                  _buildHomeTab(),
                  const ClubsScreen(),
                  _buildExploreTab(),
                  _buildMatchesTab(),
                  _buildProfileTab(),
                ],
              ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildHomeTab() {
    // Ambiance de saison (feuilles, neige, confettis…) derrière le contenu de l'accueil.
    return Stack(
      children: [
        Positioned.fill(child: SeasonalOverlay(active: _selectedIndex == 0)),
        _buildHomeContent(),
      ],
    );
  }

  Widget _buildHomeContent() {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Noël : guirlande lumineuse en haut de l'accueil (rien le reste de l'année).
            const SeasonGarland(),
            _buildHeader(),
            // App de test : un nouveau build est sur TestFlight.
            const UpdateBanner(),
            _buildQuickStats(),
            const SizedBox(height: 8),
            // Réservation auto : prochaine ouverture surveillée, créneau trouvé, prochain match réservé.
            const AutoBookingHomeCard(),
            _buildActivitiesSection(),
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
            const SizedBox(height: 100),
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
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
      child: Row(
        children: [
          // Noël : bonnet sur la photo du joueur.
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary,
            backgroundImage: _currentUser!.avatar != null && _currentUser!.avatar!.isNotEmpty
                ? NetworkImage(_currentUser!.avatar!)
                : null,
            child: _currentUser!.avatar == null || _currentUser!.avatar!.isEmpty
                ? Text(
                    firstLetter,
                    style: AppTextStyles.h6.copyWith(
                      color: AppColors.black,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
              const Positioned(top: -17, left: -7, child: SantaHat(size: 32)),
            ],
          ),
          const SizedBox(width: 14),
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
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: AppShadows.cardShadow,
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Badge(
                label: _unreadNotificationsCount > 0
                    ? Text('$_unreadNotificationsCount')
                    : null,
                isLabelVisible: _unreadNotificationsCount > 0,
                backgroundColor: AppColors.liveRed,
                textColor: Colors.white,
                child: const Icon(
                  Symbols.notifications_rounded,
                  color: AppColors.textPrimary,
                  size: 22,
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
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats() {
    if (_currentUser == null) {
      return const SizedBox.shrink();
    }

    final matchesPlayed = _matchesPlayed > 0
        ? _matchesPlayed
        : (_currentUser?.stats.matchesPlayed ?? 0);
    final matchesWon = _matchesWon > 0
        ? _matchesWon
        : (_currentUser?.stats.matchesWon ?? 0);
    final winRate = _winRate > 0.0
        ? _winRate
        : (_currentUser?.stats.winRate ?? 0.0);

    return DashboardHeroStatsCard(
      matchesPlayed: matchesPlayed,
      matchesWon: matchesWon,
      winRate: winRate,
      onCreateMatch: () {
        if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const CreateMatchScreen(),
          ),
        ).then((_) => _loadData());
      },
      margin: const EdgeInsets.symmetric(horizontal: 24),
    );
  }

  Widget _buildActivitiesSection() {
    return DashboardActivitiesSection(
      bookings: _bookings,
      allMatches: _upcomingMatches,
      myCreatedMatches: _myCreatedMatches,
      availableMatches: _availableMatches,
      joinedMatches: _joinedMatches,
      currentUserId: _currentUser?.id,
      onRefresh: _loadData,
      onNavigateToTab: (tabIndex) {
        setState(() {
          _selectedIndex = tabIndex;
        });
      },
    );
  }

  Widget _buildNearbyClubs() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Clubs à proximité',
                  style: AppTextStyles.h5.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                CustomButton(
                  text: 'Voir tout',
                  type: ButtonType.text,
                  isExpanded: false,
                  height: 32,
                  onPressed: () {
                    setState(() {
                      _selectedIndex = 1;
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _nearbyClubs.isEmpty
              ? _buildEmptyClubsState()
              : SizedBox(
                  height: 235,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: _nearbyClubs.length,
                    itemBuilder: (context, index) {
                      return _buildClubCard(_nearbyClubs[index]);
                    },
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildClubFallbackImage() {
    return Container(
      color: const Color(0xFF1E293B),
      child: const Center(
        child: Icon(
          Symbols.sports_tennis_rounded,
          size: 48,
          color: AppColors.primaryLime,
        ),
      ),
    );
  }

  Widget _buildEmptyClubsState() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Center(
        child: Column(
          children: [
            const Icon(Symbols.stadium_rounded, size: 36, color: AppColors.textSecondary),
            const SizedBox(height: 8),
            Text(
              'Aucun club trouvé à proximité',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClubCard(ClubModel club) {
    final photoUrl = club.primaryPhoto != null && club.primaryPhoto!.isNotEmpty
        ? club.primaryPhoto!
        : (club.images.isNotEmpty ? club.images.first : null);

    // Dynamic indoor/outdoor identification strictly based on DB court data and amenities
    final hasIndoor = club.courts.any((c) => c.isIndoor);
    final hasOutdoor = club.courts.any((c) => !c.isIndoor);

    String? courtBadgeText;
    IconData? courtBadgeIcon;

    if (hasIndoor && hasOutdoor) {
      courtBadgeText = 'Indoor & Outdoor';
      courtBadgeIcon = Symbols.roofing_rounded;
    } else if (hasIndoor) {
      courtBadgeText = 'Indoor';
      courtBadgeIcon = Symbols.roofing_rounded;
    } else if (hasOutdoor) {
      courtBadgeText = 'Outdoor';
      courtBadgeIcon = Symbols.sunny_rounded;
    } else {
      // Dynamic fallback to DB club amenities or partner status
      final hasIndoorAmenity = club.amenities.any(
        (a) => a.toLowerCase().contains('indoor') || a.toLowerCase().contains('couvert'),
      );
      final hasOutdoorAmenity = club.amenities.any(
        (a) => a.toLowerCase().contains('outdoor') || a.toLowerCase().contains('extérieur'),
      );

      if (hasIndoorAmenity && hasOutdoorAmenity) {
        courtBadgeText = 'Indoor & Outdoor';
        courtBadgeIcon = Symbols.roofing_rounded;
      } else if (hasIndoorAmenity) {
        courtBadgeText = 'Indoor';
        courtBadgeIcon = Symbols.roofing_rounded;
      } else if (hasOutdoorAmenity) {
        courtBadgeText = 'Outdoor';
        courtBadgeIcon = Symbols.sunny_rounded;
      } else if (club.isPartner) {
        courtBadgeText = 'Partenaire';
        courtBadgeIcon = Symbols.verified_rounded;
      }
    }

    // Prix et note : seulement des données réelles (voir club_real_data.dart).
    final double minPrice = club.realMinPrice ?? 0;
    final double? rating = club.realRating;

    final currency = club.priceRange.currency.isNotEmpty ? club.priceRange.currency : 'EUR';
    final priceText = minPrice > 0
        ? '${minPrice.toStringAsFixed(0)} $currency/h'
        : 'Tarif sur demande';

    final locationText = club.distance > 0
        ? '${club.city.isNotEmpty ? "${club.city} • " : ""}${club.distance.toStringAsFixed(1)} km'
        : (club.city.isNotEmpty ? club.city : club.address);

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ClubDetailScreen(club: club),
          ),
        );
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 255,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppShadows.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // 1. Background Image taking the whole card
            Positioned.fill(
              child: photoUrl != null
                  ? Image.network(
                      photoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildClubFallbackImage(),
                    )
                  : _buildClubFallbackImage(),
            ),

            // 2. Dark Gradient Overlay for text readability
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.88),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),

            // 3. Top Badges Row
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Rating Badge
                  if (rating != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Color(0xFFFFC107),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox.shrink(),

                  // Pill tag matching image: Volt lime "⚡ Indoor / Outdoor"
                  if (courtBadgeText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLime,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (courtBadgeIcon != null) ...[
                            Icon(
                              courtBadgeIcon,
                              size: 13,
                              color: AppColors.black,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            courtBadgeText,
                            style: const TextStyle(
                              color: AppColors.black,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 4. Bottom Info Overlay
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Club Name
                  Text(
                    club.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),

                  // Location
                  Row(
                    children: [
                      const Icon(
                        Symbols.location_on_rounded,
                        size: 13,
                        color: Colors.white70,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          locationText,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Bottom Price & Book Now Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Price in Volt Lime
                      Flexible(
                        child: Text(
                          priceText,
                          style: const TextStyle(
                            color: AppColors.primaryLime,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),

                      // White Pill Button "Réserver"
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Text(
                          'Réserver',
                          style: TextStyle(
                            color: AppColors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      bottom: true,
      child: FloatingDockNavBar(
        selectedIndex: _selectedIndex,
        onItemSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
      ),
    );
  }

}
