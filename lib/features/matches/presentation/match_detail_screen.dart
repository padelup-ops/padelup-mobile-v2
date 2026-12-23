import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/widgets/padel_court_3d.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../services/deep_link_service.dart';
import '../../../core/services/storage_service.dart';
import 'edit_match_screen.dart';
import 'player_rating_screen.dart';
import '../../profile/presentation/player_profile_view_screen.dart';
import '../widgets/manage_players_sheet.dart';
import '../widgets/match_chat_widget.dart';
import '../widgets/match_comments_sheet.dart';
import '../widgets/finish_match_dialog.dart';
import '../../../shared/utils/profile_completion_guard.dart';
import '../../../shared/models/friend_request_model.dart';
import '../../../services/friend_service.dart';
import '../../../services/notification_service.dart';
import '../../../shared/utils/fuzzy_search_utils.dart';

class MatchDetailScreen extends StatefulWidget {
  final MatchModel match;
  final int initialTabIndex;
  final bool openComments;

  /// Starts the join flow as soon as the screen opens (used when the user
  /// accepted an invitation from a share link).
  final bool autoJoin;

  const MatchDetailScreen({
    super.key,
    required this.match,
    this.initialTabIndex = 0,
    this.openComments = false,
    this.autoJoin = false,
  });

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late MatchModel _match;
  bool _isLoading = false;
  int _lastMessageCount = 0;
  bool _hasUnreadMessages = false;
  Timer? _messageCheckTimer;

  @override
  void initState() {
    super.initState();
    _match = widget.match;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: (widget.initialTabIndex >= 0 && widget.initialTabIndex < 3)
          ? widget.initialTabIndex
          : 0,
    );
    _startMessagePolling();
    _tabController.addListener(_onTabChanged);

    if (widget.autoJoin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _canJoin && !_hasMatchEnded && _match.status != MatchStatus.cancelled) {
          _handleJoinMatch();
        }
      });
    }

    if (widget.openComments && _match.isPublic) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          MatchCommentsSheet.show(
            context,
            matchId: _match.id,
            isOrganizer: _isOrganizer,
            matchTitle: _match.title,
            initialCount: _match.commentsCount,
          );
        }
      });
    }
  }

  @override
  void didUpdateWidget(MatchDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match != widget.match) {
      _match = widget.match;
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _messageCheckTimer?.cancel();
    super.dispose();
  }

  void _onTabChanged() {
    // When user opens chat tab (index 2), mark messages as read
    if (_tabController.index == 2) {
      setState(() {
        _hasUnreadMessages = false;
      });
    }
  }

  void _startMessagePolling() {
    // Check for new messages every 5 seconds
    _messageCheckTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted && _tabController.index != 2) {
        _checkForNewMessages();
      }
    });
  }

  Future<void> _checkForNewMessages() async {
    try {
      final currentUserId = StorageService.getUserId()?.toString();
      if (currentUserId == null) return;

      final messages = await MatchService.instance.getMatchMessages(
        int.parse(_match.id),
      );

      if (mounted) {
        // Filter out messages sent by the current user
        final otherUsersMessages = messages.where((msg) {
          final senderId = msg['sender']?.toString() ?? msg['sender_id']?.toString();
          return senderId != null && senderId != currentUserId;
        }).toList();

        final currentMessageCount = otherUsersMessages.length;
        if (_lastMessageCount > 0 && currentMessageCount > _lastMessageCount) {
          setState(() {
            _hasUnreadMessages = true;
          });
        }
        _lastMessageCount = currentMessageCount;
      }
    } catch (e) {
      // Handle error silently
    }
  }

  bool get _isOrganizer {
    final userId = StorageService.getUserId();
    return userId != null && _match.organizerId == userId.toString();
  }

  bool get _isJoined {
    final userId = StorageService.getUserId();
    return userId != null &&
        _match.players.any(
          (p) =>
              p.userId == userId.toString() &&
              p.status == PlayerStatus.confirmed,
        );
  }

  bool get _canJoin => !_match.isFull && !_isOrganizer && !_isJoined;

  bool get _isMatchCompleted => _match.status == MatchStatus.completed;

  bool get _hasMatchEnded {
    final endTime = _match.dateTime.add(_match.duration);
    return DateTime.now().isAfter(endTime);
  }

  bool get _canFinishMatch =>
      _isOrganizer &&
      !_isMatchCompleted &&
      // A cancelled match has no result to declare.
      _match.status != MatchStatus.cancelled &&
      (_hasMatchEnded || _match.status == MatchStatus.inProgress);

  @override
  Widget build(BuildContext context) {
    final hasResults = _match.winnerIds.isNotEmpty || _match.loserIds.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Détails du match', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: AppColors.textPrimary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'share',
                child: Text('Partager le match'),
              ),
              if (_match.isPublic)
                const PopupMenuItem(
                  value: 'comments',
                  child: Text('Commentaires'),
                ),
              if (hasResults)
                const PopupMenuItem(
                  value: 'winners',
                  child: Text('Liste des vainqueurs'),
                ),
              // Solo match: the organizer wins by default, nothing to declare.
              if (_isOrganizer &&
                  !_match.isSoloMatch &&
                  (_isMatchCompleted || _canFinishMatch))
                PopupMenuItem(
                  value: 'results',
                  child: Text(hasResults ? 'Modifier les vainqueurs' : 'Déclarer les vainqueurs'),
                ),
              if (_isOrganizer && !_isMatchCompleted && _match.status != MatchStatus.cancelled) ...[
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Modifier le match'),
                ),
                const PopupMenuItem(
                  value: 'cancel',
                  child: Text('Annuler le match', style: TextStyle(color: Colors.red)),
                ),
              ],
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildStatusBar(),
            _buildShareCard(),
            _buildTabSection(),
            _buildTabContent(),
          ],
        ),
      ),
      bottomNavigationBar: _buildActionBar(),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.only(left: 24.0, right: 24.0, top: 16.0, bottom: 16.0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getMatchTypeColor(_match.type).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _match.type.displayName.toUpperCase(),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: _getMatchTypeColor(_match.type),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_match.status == MatchStatus.cancelled) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'ANNULÉ',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ] else if (_match.status == MatchStatus.completed) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'TERMINÉ',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (_isOrganizer) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'ORGANISATEUR',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: Text(
                    '${_match.players.where((p) => p.status == PlayerStatus.confirmed).length}/${_match.maxPlayers}',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              _match.title,
              style: AppTextStyles.h6.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 4),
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
                  _match.location.clubName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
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
                '${_match.dateTime.day}/${_match.dateTime.month} à ${_match.dateTime.hour}:${_match.dateTime.minute.toString().padLeft(2, '0')}',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              if (_match.duration.inMinutes > 0) ...[
                const SizedBox(width: 12),
                Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_match.duration.inMinutes} min',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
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
                '${_match.pricePerPlayer.toStringAsFixed(2)} par joueur',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_match.organizerId.isNotEmpty) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => PlayerProfileViewScreen(userId: _match.organizerId),
                  ),
                );
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryBlue,
                  ),
                  child: ClipOval(
                    child: _match.organizerDisplayAvatar != null && _match.organizerDisplayAvatar!.isNotEmpty
                        ? Image.network(
                            _match.organizerDisplayAvatar!,
                            width: 20,
                            height: 20,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                _match.organizerDisplayName.isNotEmpty ? _match.organizerDisplayName[0].toUpperCase() : 'U',
                                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              _match.organizerDisplayName.isNotEmpty ? _match.organizerDisplayName[0].toUpperCase() : 'U',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                      children: [
                        const TextSpan(text: 'Créé par '),
                        TextSpan(
                          text: _match.organizerDisplayName,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_ios, size: 8, color: AppColors.textTertiary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _copyShareLink() {
    final code = _match.shareCode;
    if (code == null || code.isEmpty) return;
    // The www host is the one the app is verified for, so the link opens the
    // app directly when it's installed.
    Clipboard.setData(ClipboardData(text: DeepLinkService.shareUrl(code)));
    AppSnackBar.success(context, 'Lien du match copié.');
  }

  Widget _buildShareCard() {
    if (_match.shareCode == null || _match.shareCode!.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(left: 24.0, right: 24.0, top: 16.0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.share, color: AppColors.primaryBlue, size: 18),
              const SizedBox(width: 8),
              Text(
                'Partager le match',
                style: AppTextStyles.h6.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Invitez vos amis à rejoindre ce match en partageant le code ou le lien direct.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Code: ${_match.shareCode}',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                          fontFamily: 'monospace',
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: _match.shareCode ?? ''));
                          AppSnackBar.success(context, 'Code du match copié.');
                        },
                        child: const Icon(
                          Icons.copy,
                          size: 18,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _copyShareLink,
                icon: const Icon(Icons.link, size: 16),
                label: const Text('Lien'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24.0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatusItem(
              'Joueurs',
              '${_match.players.where((p) => p.status == PlayerStatus.confirmed).length}/${_match.maxPlayers}',
              Icons.people,
            ),
          ),
          Container(width: 1, height: 40, color: AppColors.divider),
          Expanded(
            child: _buildStatusItem(
              'Niveau',
              '${_match.minSkillLevel}-${_match.maxSkillLevel}',
              Icons.trending_up,
            ),
          ),
          Container(width: 1, height: 40, color: AppColors.divider),
          Expanded(
            child: _buildStatusItem(
              'Prix',
              '€${_match.pricePerPlayer.toStringAsFixed(2)}',
              Icons.euro,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primaryBlue, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildTabSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.cardShadow,
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppColors.primaryBlue,
        labelColor: AppColors.primaryBlue,
        unselectedLabelColor: AppColors.textSecondary,
        labelPadding: const EdgeInsets.symmetric(horizontal: 4.0),
        labelStyle: AppTextStyles.labelMedium.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        unselectedLabelStyle: AppTextStyles.labelMedium.copyWith(
          fontSize: 13,
        ),
        tabs: [
          const Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Détails'),
            ),
          ),
          const Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Joueurs'),
            ),
          ),
          Tab(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Discussion'),
                  if (_hasUnreadMessages) ...[
                    const SizedBox(width: 4),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    return SizedBox(
      height: 520,
      child: TabBarView(
        controller: _tabController,
        children: [
          _buildDetailsTab(),
          _buildPlayersTab(),
          _buildChatTab(),
        ],
      ),
    );
  }

  Widget _buildDetailsTab() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_match.description != null && _match.description!.isNotEmpty) ...[
              Text(
                'Description',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(_match.description!, style: AppTextStyles.bodyMedium),
              const SizedBox(height: 24),
            ],
            Text(
              'Détails de localisation',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 20,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _match.location.clubName,
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _match.location.address,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Terrain: ${_match.location.courtName}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            CustomMap(
              center: LatLng(_match.location.latitude, _match.location.longitude),
              markerLocation: LatLng(_match.location.latitude, _match.location.longitude),
              zoom: 15.0,
              height: 150,
              showUserLocation: false,
              enableInteraction: false,
            ),
            const SizedBox(height: 12),
            CustomButton(
              text: 'Obtenir l\'itinéraire',
              type: ButtonType.text,
              isExpanded: false,
              height: 32,
              onPressed: () async {
                final latitude = _match.location.latitude;
                final longitude = _match.location.longitude;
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
                      "Impossible d'ouvrir l'application de cartes.",
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    AppSnackBar.error(
                      context,
                      "Impossible d'ouvrir l'application de cartes.",
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayersTab() {
    final confirmedPlayers = _match.players
        .where((p) => p.status == PlayerStatus.confirmed)
        .toList();
    final pendingPlayers = _match.players
        .where((p) => p.status == PlayerStatus.pending)
        .toList();
    final emptySlots = _match.maxPlayers - confirmedPlayers.length;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isMatchCompleted) ...[
              _buildResultsSummaryBanner(),
              const SizedBox(height: 20),
            ],
            _buildCourt(confirmedPlayers),
            const SizedBox(height: 20),
            if (confirmedPlayers.isNotEmpty) ...[
              Text(
                'Joueurs confirmés (${confirmedPlayers.length})',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ...confirmedPlayers.map((player) => _buildPlayerTile(player, true)),
              const SizedBox(height: 16),
            ],
            if (pendingPlayers.isNotEmpty) ...[
              Text(
                'Joueurs en attente (${pendingPlayers.length})',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ...pendingPlayers.map((player) => _buildPlayerTile(player, false)),
              const SizedBox(height: 16),
            ],
            if (emptySlots > 0) ...[
              Text(
                'Places disponibles ($emptySlots)',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ...List.generate(emptySlots, (index) => _buildEmptySlot()),
            ],
          ],
        ),
      ),
    );
  }

  /// Le terrain en 3D avec les joueurs confirmés à leur place ; toucher une place libre invite (organisateur).
  Widget _buildCourt(List<PlayerSlot> confirmed) {
    final currentUserId = StorageService.getUserId()?.toString();
    final canInvite = _isOrganizer && !_isMatchCompleted && _match.status != MatchStatus.cancelled;
    return PadelCourt3D(
      clubName: _match.location.clubName,
      maxPlayers: _match.maxPlayers,
      onFreeTap: canInvite ? _showInvitePlayerModal : null,
      players: [
        for (final p in confirmed.take(4))
          CourtPlayer(
            name: p.displayName,
            avatarUrl: p.userAvatar,
            isMe: p.userId != null && p.userId == currentUserId,
            onTap: p.userId == null
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => PlayerProfileViewScreen(userId: p.userId!)),
                    ),
          ),
      ],
    );
  }

  Widget _buildResultsSummaryBanner() {
    final hasResults = _match.winnerIds.isNotEmpty || _match.loserIds.isNotEmpty;
    final winningPlayers = _match.players
        .where((p) {
          final pId = int.tryParse(p.userId ?? '');
          return pId != null && _match.winnerIds.contains(pId);
        })
        .toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasResults
              ? AppColors.ink.withValues(alpha: 0.3)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: hasResults
                      ? AppColors.ink.withValues(alpha: 0.1)
                      : AppColors.warning.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.emoji_events,
                  color: hasResults ? AppColors.ink : AppColors.warning,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Résultats du match',
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (_isOrganizer)
                TextButton.icon(
                  onPressed: _handleFinishMatch,
                  icon: const Icon(Icons.edit, size: 16),
                  label: Text(
                    hasResults ? 'Modifier' : 'Définir',
                    style: AppTextStyles.labelSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasResults && winningPlayers.isNotEmpty) ...[
            Row(
              children: [
                Icon(Icons.check_circle, color: AppColors.ink, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Vainqueurs : ${winningPlayers.map((p) => p.displayName).join(', ')}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (hasResults) ...[
            Text(
              'Résultats enregistrés (${_match.winnerIds.length} vainqueur(s))',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
          ] else ...[
            Text(
              'Les vainqueurs n\'ont pas encore été enregistrés.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayerTile(PlayerSlot player, bool isConfirmed) {
    final currentUserId = StorageService.getUserId()?.toString();
    final isCurrentUserPlayer = player.userId == currentUserId;
    final canRemove = _isOrganizer &&
        !isCurrentUserPlayer &&
        !_isMatchCompleted &&
        !_hasMatchEnded &&
        _match.status != MatchStatus.cancelled;

    final pId = int.tryParse(player.userId ?? '');
    final isWinner = pId != null && _match.winnerIds.contains(pId);
    final isLoser = pId != null && _match.loserIds.contains(pId);

    return InkWell(
      onTap: player.userId != null
          ? () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      PlayerProfileViewScreen(userId: player.userId!),
                ),
              );
            }
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
              backgroundImage: player.userAvatar != null
                  ? NetworkImage(player.userAvatar!)
                  : null,
              child: player.userAvatar == null
                  ? Text(
                      (player.displayName.isNotEmpty ? player.displayName : 'U')[0].toUpperCase(),
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          player.displayName,
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (player.userId == _match.organizerId) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Créateur',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                      if (_isMatchCompleted && isWinner) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Vainqueur',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.success,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ] else if (_isMatchCompleted && isLoser) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Défaite',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (player.userSkillLevel != null)
                    Text(
                      'Niveau ${player.userSkillLevel}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textTertiary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (!isConfirmed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'EN ATTENTE',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
            if (canRemove) ...[
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(
                  Icons.remove_circle,
                  size: 24,
                  color: AppColors.error,
                ),
                onPressed: () => _handleRemoveParticipant(player),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySlot() {
    final canInvite = _isOrganizer && !_isMatchCompleted && _match.status != MatchStatus.cancelled;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: canInvite
            ? AppColors.surface
            : AppColors.divider.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: canInvite
              ? AppColors.primaryBlue.withValues(alpha: 0.3)
              : AppColors.divider,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: canInvite ? _showInvitePlayerModal : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: canInvite
                        ? AppColors.primaryBlue.withValues(alpha: 0.1)
                        : AppColors.divider,
                  ),
                  child: Icon(
                    Icons.person_add,
                    color: canInvite ? AppColors.primaryBlue : AppColors.textTertiary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Place libre',
                        style: AppTextStyles.labelMedium.copyWith(
                          fontWeight: canInvite ? FontWeight.w600 : FontWeight.normal,
                          color: canInvite ? AppColors.textPrimary : AppColors.textTertiary,
                        ),
                      ),
                      if (canInvite)
                        Text(
                          'Appuyez pour inviter un joueur',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.primaryBlue,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                if (canInvite)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 14, color: AppColors.primaryBlue),
                        const SizedBox(width: 4),
                        Text(
                          'Inviter',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showInvitePlayerModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _InvitePlayerBottomSheet(
        match: _match,
      ),
    );
  }

  Widget _buildChatTab() {
    return MatchChatWidget(
      matchId: _match.id,
      isOrganizer: _isOrganizer,
      isParticipant: _isJoined,
    );
  }

  Widget _buildActionBar() {
    return Container(
      padding: const EdgeInsets.all(24.0),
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
      child: SafeArea(top: false, child: _buildActionButton()),
    );
  }

  Widget _buildActionButton() {
    // Match is cancelled
    if (_match.status == MatchStatus.cancelled) {
      return CustomButton(
        text: 'Match annulé',
        onPressed: null,
      );
    }

    // Match is completed
    if (_isMatchCompleted) {
      if (_isOrganizer) {
        // Alone in the match: the win is automatic, so there is nothing to
        // define or edit. Once other players are in, the normal flow returns.
        if (_match.isSoloMatch) {
          return const CustomButton(
            text: 'Victoire par défaut',
            type: ButtonType.outline,
            onPressed: null,
            leading: Icon(Icons.emoji_events_rounded, size: 18),
          );
        }

        return Row(
          children: [
            Expanded(
              child: CustomButton(
                text: _match.winnerIds.isEmpty ? 'Définir vainqueurs' : 'Modifier vainqueurs',
                type: ButtonType.outline,
                onPressed: _handleFinishMatch,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomButton(
                text: 'Donner un avis',
                onPressed: _handleGiveFeedback,
              ),
            ),
          ],
        );
      }
      if (_isJoined) {
        return CustomButton(
          text: 'Donner un avis',
          onPressed: _handleGiveFeedback,
        );
      }
      return CustomButton(text: 'Match terminé', onPressed: null);
    }

    // Organizer can finish match when time has passed
    if (_canFinishMatch) {
      return CustomButton(
        text: 'Marquer comme terminé',
        onPressed: _handleFinishMatch,
      );
    }

    // Organizer actions for ongoing match
    if (_isOrganizer) {
      return Row(
        children: [
          Expanded(
            child: CustomButton(
              text: 'Gérer les joueurs',
              type: ButtonType.outline,
              onPressed: _handleManagePlayers,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: CustomButton(
              text: 'Modifier le match',
              onPressed: _handleEditMatch,
            ),
          ),
        ],
      );
    }

    if (_isJoined) {
      return CustomButton(
        text: 'Quitter le match',
        type: ButtonType.outline,
        onPressed: _handleLeaveMatch,
      );
    }

    if (_canJoin) {
      return CustomButton(
        text: 'Rejoindre le match - €${_match.pricePerPlayer.toStringAsFixed(2)}',
        onPressed: _handleJoinMatch,
        isLoading: _isLoading,
      );
    }

    return CustomButton(text: 'Match complet', onPressed: null);
  }


  void _handleMenuAction(String action) {
    switch (action) {
      case 'share':
        _copyShareLink();
        break;
      case 'comments':
        MatchCommentsSheet.show(
          context,
          matchId: _match.id,
          isOrganizer: _isOrganizer,
          matchTitle: _match.title,
          initialCount: _match.commentsCount,
        );
        break;
      case 'winners':
        _showWinnersDialog();
        break;
      case 'results':
        _handleFinishMatch();
        break;
      case 'edit':
        _handleEditMatch();
        break;
      case 'cancel':
        _showCancelMatchDialog();
        break;
    }
  }

  void _showWinnersDialog() {
    final winningPlayers = _match.players.where((p) {
      final pId = int.tryParse(p.userId ?? '');
      return pId != null && _match.winnerIds.contains(pId);
    }).toList();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Vainqueurs du match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
        ),
        content: winningPlayers.isNotEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: winningPlayers.map((p) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.secondary.withValues(alpha: 0.15),
                          child: Text(
                            p.displayName.isNotEmpty ? p.displayName[0].toUpperCase() : '?',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.displayName,
                                style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                              ),
                              if (p.userSkillLevel != null)
                                Text(
                                  'Niveau : ${p.userSkillLevel}',
                                  style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              )
            : Text(
                'Résultats enregistrés (${_match.winnerIds.length} vainqueur(s)).',
                style: AppTextStyles.bodyMedium,
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _handleEditMatch() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => EditMatchScreen(match: _match)),
    );

    if (result == true && mounted) {
      // Refresh match data if update was successful
      _refreshMatchData();
    }
  }

  void _handleManagePlayers() {
    ManagePlayersSheet.show(
      context,
      _match,
      onPlayersUpdated: _refreshMatchData,
    );
  }

  Future<void> _refreshMatchData() async {
    try {
      final matchService = MatchService.instance;
      final updatedMatch = await matchService.getMatchById(
        int.parse(_match.id),
      );
      if (updatedMatch != null && mounted) {
        setState(() {
          _match = updatedMatch;
        });
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _handleRemoveParticipant(PlayerSlot player) async {
    if (player.userId == null) return;

    if (_isMatchCompleted || _hasMatchEnded || _match.status == MatchStatus.cancelled) {
      _showErrorDialog(
        'Action impossible',
        'Vous ne pouvez pas retirer un joueur une fois le match terminé ou annulé.',
      );
      return;
    }

    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Retirer le joueur',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir retirer ${player.displayName} du match ?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Annuler',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Retirer',
            type: ButtonType.outline,
            isExpanded: false,
            height: 36,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (shouldRemove == true) {
      try {
        // Find the participant ID from match participants
        final participantId = player.userId!;
        final result = await MatchService.instance.removeParticipant(
          int.parse(_match.id),
          participantId,
        );

        if (result) {
          // Refresh match data
          await _refreshMatchData();

          if (mounted) {
            AppSnackBar.success(
              context,
              '${player.displayName} ne fait plus partie du match.',
            );
          }
        } else {
          if (mounted) {
            AppSnackBar.error(
              context,
              'Impossible de retirer ce joueur. Veuillez réessayer.',
            );
          }
        }
      } catch (e) {
        if (mounted) {
          AppSnackBar.error(
            context,
            AppMessages.fromException(
              e,
              'Impossible de retirer ce joueur. Veuillez réessayer.',
            ),
          );
        }
      }
    }
  }

  void _showCancelMatchDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Annuler le match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir annuler ce match ? Tous les joueurs seront prévenus et remboursés.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Garder le match',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Annuler le match',
            type: ButtonType.outline,
            isExpanded: false,
            height: 36,
            onPressed: () {
              Navigator.of(context).pop();
              _handleCancelMatch();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleCancelMatch() async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Annulation du match...', style: AppTextStyles.bodyMedium),
          ],
        ),
      ),
    );

    try {
      final matchService = MatchService.instance;
      final result = await matchService.updateMatch(
        int.parse(_match.id),
        {'action': 'cancel'},
      );

      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog

        if (result) {
          // Refresh the match data
          final updatedMatch = await matchService.getMatchById(
            int.parse(_match.id),
          );
          if (updatedMatch != null) {
            setState(() {
              _match = updatedMatch;
            });
          }

          _showSuccessDialog(
            'Match annulé',
            'Le match a été annulé avec succès. Tous les joueurs ont été notifiés.',
          );
        } else {
          _showErrorDialog(
            'Échec de l\'annulation',
            'Impossible d\'annuler le match. Veuillez réessayer.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        _showErrorDialog(
          'Erreur',
          AppMessages.fromException(
            e,
            "Impossible d'annuler le match. Veuillez réessayer.",
          ),
        );
      }
    }
  }

  Future<void> _handleJoinMatch() async {
    if (!ProfileCompletionGuard.check(context, actionName: 'rejoindre un match')) {
      return;
    }

    // Check if user can join
    if (!_canJoin) {
      String reason = 'Vous ne pouvez pas rejoindre ce match pour le moment.';
      if (_match.isFull) {
        reason = 'Ce match est déjà complet.';
      } else if (_isOrganizer) {
        reason = 'Vous êtes l\'organisateur de ce match.';
      } else if (_isJoined) {
        reason = 'Vous avez déjà rejoint ce match.';
      }
      _showErrorDialog('Impossible de rejoindre le match', reason);
      return;
    }

    // Show confirmation with payment details
    final shouldJoin = await _showJoinConfirmationDialog();
    if (!shouldJoin) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final matchService = MatchService.instance;
      final result = await matchService.joinMatch(int.parse(_match.id));

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          // Refresh the match data
          final updatedMatch = await matchService.getMatchById(
            int.parse(_match.id),
          );
          if (updatedMatch != null) {
            setState(() {
              _match = updatedMatch;
            });
          }

          _showSuccessDialog(
            'Match rejoint !',
            _match.pricePerPlayer <= 0
                ? 'Vous avez rejoint le match avec succès. Les détails du match vous seront envoyés.'
                : 'Vous avez rejoint le match avec succès. La confirmation de paiement et les détails du match vous seront envoyés.',
          );
        } else {
          if (result['profile_incomplete'] == true ||
              (result['message'] != null && result['message'].toString().toLowerCase().contains('profil'))) {
            ProfileCompletionGuard.showIncompleteProfileDialog(context, actionName: 'rejoindre un match');
            return;
          }
          _showErrorDialog(
            'Échec de rejoindre',
            result['message'] ?? 'Impossible de rejoindre le match. Veuillez réessayer.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _showErrorDialog(
          'Erreur',
          AppMessages.fromException(
            e,
            'Impossible de rejoindre le match. Veuillez réessayer.',
          ),
        );
      }
    }
  }

  Future<void> _handleLeaveMatch() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Quitter le match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir quitter ce match ? Vous recevrez un remboursement selon la politique d\'annulation.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Rester dans le match',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Quitter le match',
            type: ButtonType.outline,
            isExpanded: false,
            height: 36,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (shouldLeave == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        final matchService = MatchService.instance;
        final result = await matchService.leaveMatch(int.parse(_match.id));

        if (mounted) {
          setState(() {
            _isLoading = false;
          });

          if (result['success'] == true) {
            // Refresh the match data
            final updatedMatch = await matchService.getMatchById(
              int.parse(_match.id),
            );
            if (updatedMatch != null) {
              setState(() {
                _match = updatedMatch;
              });
            }

            _showSuccessDialog(
              'Match quitté',
              'Vous avez quitté le match avec succès. Le remboursement sera traité selon notre politique.',
            );
          } else {
            _showErrorDialog(
              'Échec de quitter',
              result['message'] ??
                  'Impossible de quitter le match. Veuillez réessayer.',
            );
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          _showErrorDialog(
            'Erreur',
            AppMessages.fromException(
              e,
              'Impossible de quitter le match. Veuillez réessayer.',
            ),
          );
        }
      }
    }
  }

  Future<bool> _showJoinConfirmationDialog() async {
    // Free match: a plain "are you sure" confirmation, no payment details.
    final isFree = _match.pricePerPlayer <= 0;

    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Rejoindre le match',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Êtes-vous sûr de vouloir rejoindre ce match ?',
                  style: AppTextStyles.bodyMedium,
                ),
                if (!isFree) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Détails du paiement',
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Coût par joueur:',
                              style: AppTextStyles.bodyMedium,
                            ),
                            Text(
                              '€${_match.pricePerPlayer.toStringAsFixed(2)}',
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Places disponibles:',
                              style: AppTextStyles.bodyMedium,
                            ),
                            Text(
                              '${_match.maxPlayers - _match.players.where((p) => p.status == PlayerStatus.confirmed).length}',
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Annuler',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              CustomButton(
                text: isFree
                    ? 'Rejoindre'
                    : 'Rejoindre et payer €${_match.pricePerPlayer.toStringAsFixed(2)}',
                isExpanded: false,
                height: 36,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _handleFinishMatch() async {
    await FinishMatchDialog.show(context, _match, _refreshMatchData);
  }

  void _handleGiveFeedback() async {
    // Get all confirmed players except the current user
    final currentUserId = StorageService.getUserId()?.toString();
    final playersToRate = _match.players
        .where(
          (p) =>
              p.status == PlayerStatus.confirmed &&
              p.userId != currentUserId &&
              p.userId != null,
        )
        .toList();

    if (playersToRate.isEmpty) {
      AppSnackBar.warning(
        context,
        "Il n'y a aucun autre joueur à noter pour ce match.",
      );
      return;
    }

    // Navigate to player rating screen. It shows its own success toast.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            PlayerRatingScreen(match: _match, playersToRate: playersToRate),
      ),
    );
  }

  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.ink, size: 28),
            const SizedBox(width: 12),
            Text(
              title,
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          CustomButton(
            text: 'OK',
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Return to matches screen
            },
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.error, color: Colors.red, size: 28),
            const SizedBox(width: 12),
            Text(
              title,
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          CustomButton(
            text: 'OK',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Color _getMatchTypeColor(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return AppColors.ink;
      case MatchType.competitive:
        return AppColors.primaryBlue;
      case MatchType.tournament:
        return AppColors.warning;
      case MatchType.training:
        return AppColors.courtGreen;
    }
  }
}

class _InvitePlayerBottomSheet extends StatefulWidget {
  final MatchModel match;

  const _InvitePlayerBottomSheet({required this.match});

  @override
  State<_InvitePlayerBottomSheet> createState() => _InvitePlayerBottomSheetState();
}

class _InvitePlayerBottomSheetState extends State<_InvitePlayerBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<Friendship> _friends = [];
  List<Map<String, dynamic>> _exactMatchUsers = [];
  bool _isLoadingFriends = true;
  bool _isSearchingNonFriends = false;
  Timer? _searchDebounceTimer;
  final Set<int> _invitedUserIds = {};
  final Set<int> _sendingInviteIds = {};

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    final result = await FriendService.instance.getFriends();
    if (mounted) {
      setState(() {
        _isLoadingFriends = false;
        if (result['success']) {
          final allFriends = result['friends'] as List<Friendship>;
          final existingPlayerIds = widget.match.players
              .map((p) => p.userId?.toString())
              .whereType<String>()
              .toSet();
          existingPlayerIds.add(widget.match.organizerId);

          _friends = allFriends.where((f) {
            return !existingPlayerIds.contains(f.userId.toString());
          }).toList();
        }
      });
    }
  }

  void _onSearchChanged(String query) {
    setState(() {}); // Instant fuzzy local search on friends

    final trimmed = query.trim();
    _searchDebounceTimer?.cancel();

    if (trimmed.length >= 2) {
      _searchDebounceTimer = Timer(const Duration(milliseconds: 350), () {
        _searchNonFriends(trimmed);
      });
    } else {
      setState(() {
        _exactMatchUsers = [];
        _isSearchingNonFriends = false;
      });
    }
  }

  Future<void> _searchNonFriends(String query) async {
    setState(() {
      _isSearchingNonFriends = true;
    });

    final results = await FriendService.instance.searchUsers(query);
    if (mounted) {
      String clean(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final qNorm = clean(query);
      final friendUserIds = _friends.map((f) => f.userId).toSet();
      final existingPlayerIds = widget.match.players
          .map((p) => p.userId?.toString())
          .whereType<String>()
          .toSet();
      existingPlayerIds.add(widget.match.organizerId);

      // ONLY show non-friend players if they EXACTLY match query by username, full_name, or email (case-insensitive)
      final exactMatches = results.where((user) {
        final userId = user['id'] as int?;
        if (userId == null) return false;
        if (friendUserIds.contains(userId) || existingPlayerIds.contains(userId.toString())) {
          return false;
        }

        final username = clean((user['username'] ?? '').toString());
        final fullName = clean((user['full_name'] ?? '').toString());
        final email = clean((user['email'] ?? '').toString());

        final nameParts = fullName.split(' ');
        final reversedFullName = nameParts.reversed.join(' ');

        return username == qNorm || fullName == qNorm || reversedFullName == qNorm || email == qNorm;
      }).toList();

      setState(() {
        _exactMatchUsers = exactMatches;
        _isSearchingNonFriends = false;
      });
    }
  }

  List<Friendship> get _matchingFriends {
    final query = _searchController.text.trim();
    if (query.isEmpty) return _friends;
    return _friends.where((f) {
      final target = '${f.displayName} ${f.username} ${f.email ?? ''}';
      return FuzzySearchUtils.matches(target, query);
    }).toList();
  }

  Future<void> _invitePlayer(int userId, String displayName) async {
    setState(() {
      _sendingInviteIds.add(userId);
    });

    try {
      final matchId = int.parse(widget.match.id);
      final result = await NotificationService.instance.inviteFriendsToMatch(
        matchId: matchId,
        friendIds: [userId],
      );

      if (mounted) {
        setState(() {
          _sendingInviteIds.remove(userId);
          if (result['success']) {
            _invitedUserIds.add(userId);
          }
        });

        if (result['success']) {
          AppSnackBar.success(context, 'Invitation envoyée à $displayName.');
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible d'envoyer l'invitation. Veuillez réessayer.",
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sendingInviteIds.remove(userId);
        });
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible d'envoyer l'invitation. Veuillez réessayer.",
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final availableHeight = (MediaQuery.of(context).size.height - viewInsetsBottom).clamp(280.0, MediaQuery.of(context).size.height);
    final matchingFriends = _matchingFriends;
    final query = _searchController.text.trim();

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
              // Drag Handle
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Inviter un joueur',
                      style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: AppColors.textSecondary, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Nom d\'un ami, ou pseudo exact d\'un joueur...',
                    hintStyle: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    prefixIcon: Icon(Icons.search, color: AppColors.textTertiary, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear, color: AppColors.textTertiary, size: 18),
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

              // Content List
              Expanded(
                child: _isLoadingFriends
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.primaryBlue),
                      )
                    : ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        children: [
                          // Friends section
                          if (matchingFriends.isNotEmpty) ...[
                            Text(
                              query.isNotEmpty
                                  ? 'Amis correspondants (${matchingFriends.length})'
                                  : 'Mes amis (${matchingFriends.length})',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...matchingFriends.map((f) => _buildFriendInviteTile(f)),
                            const SizedBox(height: 16),
                          ],

                          // Exact match non-friends section
                          if (_exactMatchUsers.isNotEmpty) ...[
                            Text(
                              'Autre joueur (correspondance exacte)',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._exactMatchUsers.map((u) => _buildNonFriendInviteTile(u)),
                            const SizedBox(height: 16),
                          ] else if (query.isNotEmpty && matchingFriends.isEmpty && !_isSearchingNonFriends) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32.0, horizontal: 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.search_off, size: 48, color: AppColors.textTertiary),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Aucun ami trouvé pour "$query"',
                                    style: AppTextStyles.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Pour inviter un joueur qui n\'est pas dans vos amis, saisissez son pseudo, nom complet ou email exact.',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (_isSearchingNonFriends)
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFriendInviteTile(Friendship f) {
    final isSending = _sendingInviteIds.contains(f.userId);
    final isInvited = _invitedUserIds.contains(f.userId);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
              backgroundImage: f.avatar != null ? NetworkImage(f.avatar!) : null,
              child: f.avatar == null
                  ? Text(
                      f.displayName.isNotEmpty ? f.displayName[0].toUpperCase() : 'U',
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.displayName,
                    style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${f.username}',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isSending)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
              )
            else if (isInvited)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check, size: 14, color: AppColors.success),
                    const SizedBox(width: 4),
                    Text(
                      'Invité',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () => _invitePlayer(f.userId, f.displayName),
                icon: const Icon(Icons.send, size: 14),
                label: const Text('Inviter'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNonFriendInviteTile(Map<String, dynamic> u) {
    final userId = u['id'] as int;
    final displayName = (u['full_name'] as String?)?.isNotEmpty == true
        ? u['full_name'] as String
        : (u['username'] as String? ?? 'Joueur');
    final username = u['username'] as String? ?? '';
    final avatar = u['avatar'] as String?;
    final isSending = _sendingInviteIds.contains(userId);
    final isInvited = _invitedUserIds.contains(userId);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null
                  ? Text(
                      displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                      style: AppTextStyles.labelLarge.copyWith(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@$username • Non ami',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isSending)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
              )
            else if (isInvited)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check, size: 14, color: AppColors.success),
                    const SizedBox(width: 4),
                    Text(
                      'Invité',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () => _invitePlayer(userId, displayName),
                icon: const Icon(Icons.send, size: 14),
                label: const Text('Inviter'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
