import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_map.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../core/services/storage_service.dart';
import 'edit_match_screen.dart';
import 'player_rating_screen.dart';
import '../../profile/presentation/player_profile_view_screen.dart';
import '../widgets/manage_players_sheet.dart';
import '../widgets/match_chat_widget.dart';
import '../widgets/finish_match_dialog.dart';

class MatchDetailScreen extends StatefulWidget {
  final MatchModel match;

  const MatchDetailScreen({super.key, required this.match});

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
    _tabController = TabController(length: 3, vsync: this);
    _match = widget.match;
    _startMessagePolling();
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _messageCheckTimer?.cancel();
    super.dispose();
  }

  void _onTabChanged() {
    // When user opens chat tab, mark messages as read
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
        // Only check if not currently viewing chat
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
      (_hasMatchEnded || _match.status == MatchStatus.inProgress);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Détails du match', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (_isOrganizer)
            PopupMenuButton<String>(
              onSelected: _handleMenuAction,
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 20),
                      SizedBox(width: 12),
                      Text('Modifier le match'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'cancel',
                  child: Row(
                    children: [
                      Icon(Icons.cancel, size: 20, color: Colors.red),
                      SizedBox(width: 12),
                      Text('Annuler le match', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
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
      margin: const EdgeInsets.all(24.0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _getMatchTypeColor(_match.type).withValues(alpha: 0.1),
            _getMatchTypeColor(_match.type).withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _getMatchTypeColor(_match.type).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _getMatchTypeColor(_match.type),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _match.type.name.toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textOnPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              if (_isOrganizer)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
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
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _match.title,
            style: AppTextStyles.h4.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            DateFormat('EEEE, MMMM d • h:mm a').format(_match.dateTime),
            style: AppTextStyles.bodyLarge.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildInfoChip(
                _match.location.clubName,
                Icons.location_on,
                AppColors.primaryBlue,
              ),
              const SizedBox(width: 12),
              _buildInfoChip(
                '${_match.duration.inMinutes}min',
                Icons.schedule,
                AppColors.secondary,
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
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
        labelStyle: AppTextStyles.labelMedium.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: AppTextStyles.labelMedium,
        tabs: [
          const Tab(text: 'Détails'),
          const Tab(text: 'Joueurs'),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Discussion'),
                if (_hasUnreadMessages) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    return SizedBox(
      height: 450,
      child: TabBarView(
        controller: _tabController,
        children: [_buildDetailsTab(), _buildPlayersTab(), _buildChatTab()],
      ),
    );
  }

  Widget _buildDetailsTab() {
    return Padding(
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
            center: LatLng(40.4168, -3.7038), // Use match location coordinates
            zoom: 15.0,
            height: 150,
            showUserLocation: false,
            enableInteraction: false,
          ),
        ],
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

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
    );
  }

  Widget _buildPlayerTile(PlayerSlot player, bool isConfirmed) {
    final currentUserId = StorageService.getUserId()?.toString();
    final isCurrentUserPlayer = player.userId == currentUserId;
    final canRemove = _isOrganizer && !isCurrentUserPlayer;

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
                      (player.userName ?? 'U')[0].toUpperCase(),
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
                  Text(
                    player.userName ?? 'Joueur inconnu',
                    style: AppTextStyles.labelLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (player.userSkillLevel != null)
                    Text(
                      'Niveau ${player.userSkillLevel}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isConfirmed
                    ? AppColors.secondary.withValues(alpha: 0.1)
                    : AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isConfirmed ? 'CONFIRMÉ' : 'EN ATTENTE',
                style: AppTextStyles.labelSmall.copyWith(
                  color: isConfirmed ? AppColors.secondary : AppColors.warning,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (canRemove)
              IconButton(
                icon: Icon(
                  Icons.remove_circle,
                  size: 24,
                  color: AppColors.error,
                ),
                onPressed: () => _handleRemoveParticipant(player),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              )
            else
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

  Widget _buildEmptySlot() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.divider.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.divider,
            ),
            child: Icon(
              Icons.person_add,
              color: AppColors.textTertiary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Place libre',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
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
    // Match is completed
    if (_isMatchCompleted) {
      if (_isJoined || _isOrganizer) {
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

  Widget _buildInfoChip(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'edit':
        _handleEditMatch();
        break;
      case 'cancel':
        _showCancelMatchDialog();
        break;
    }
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

    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Retirer le joueur',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir retirer ${player.userName ?? 'ce joueur'} du match?',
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
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${player.userName ?? 'Joueur'} a été retiré du match'),
                backgroundColor: AppColors.secondary,
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Échec du retrait du joueur. Veuillez réessayer.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur: ${e.toString()}'),
              backgroundColor: Colors.red,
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
          'Êtes-vous sûr de vouloir annuler ce match? Tous les joueurs seront notifiés et remboursés.',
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
              // Handle cancel match
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleJoinMatch() async {
    // Check if user can join
    if (!_canJoin) {
      String reason = 'Impossible de rejoindre ce match';
      if (_match.isFull) {
        reason = 'Ce match est déjà complet';
      } else if (_isOrganizer) {
        reason = 'Vous êtes l\'organisateur de ce match';
      } else if (_isJoined) {
        reason = 'Vous avez déjà rejoint ce match';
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
            'Match rejoint!',
            'Vous avez rejoint le match avec succès. La confirmation de paiement et les détails du match vous seront envoyés.',
          );
        } else {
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
          'Une erreur s\'est produite lors de la jonction au match: ${e.toString()}',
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
          'Êtes-vous sûr de vouloir quitter ce match? Vous recevrez un remboursement selon la politique d\'annulation.',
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
            'Une erreur s\'est produite lors de la sortie du match.',
          );
        }
      }
    }
  }

  Future<bool> _showJoinConfirmationDialog() async {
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
                  'Êtes-vous sûr de vouloir rejoindre ce match?',
                  style: AppTextStyles.bodyMedium,
                ),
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
                text: 'Rejoindre et payer €${_match.pricePerPlayer.toStringAsFixed(2)}',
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucun autre joueur à noter'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Navigate to player rating screen
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            PlayerRatingScreen(match: _match, playersToRate: playersToRate),
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Merci d\'avoir noté vos coéquipiers!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.secondary, size: 28),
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
