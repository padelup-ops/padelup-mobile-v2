import 'package:flutter/material.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/match_service.dart';
import '../../profile/presentation/player_profile_view_screen.dart';

class ManagePlayersSheet extends StatefulWidget {
  final MatchModel match;
  final Function()? onPlayersUpdated;

  const ManagePlayersSheet({
    super.key,
    required this.match,
    this.onPlayersUpdated,
  });

  static void show(
    BuildContext context,
    MatchModel match, {
    Function()? onPlayersUpdated,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ManagePlayersSheet(
        match: match,
        onPlayersUpdated: onPlayersUpdated,
      ),
    );
  }

  @override
  State<ManagePlayersSheet> createState() => _ManagePlayersSheetState();
}

class _ManagePlayersSheetState extends State<ManagePlayersSheet> {
  final matchService = MatchService.instance;
  final Set<String> _removingPlayers = {};

  List<PlayerSlot> get confirmedPlayers {
    return widget.match.players
        .where((p) => p.status == PlayerStatus.confirmed && p.userId != widget.match.organizerId)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(),
          _buildContent(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Gérer les joueurs',
                style: AppTextStyles.h6.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textSecondary),
                onPressed: () => Navigator.of(context).pop(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (confirmedPlayers.isEmpty) {
      return Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(48.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.group_off,
                  size: 64,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Aucun joueur pour le moment',
                  style: AppTextStyles.h6.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Aucun joueur n\'a encore rejoint ce match',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Expanded(
      child: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: confirmedPlayers.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final player = confirmedPlayers[index];
          return _buildPlayerTile(player);
        },
      ),
    );
  }

  Widget _buildPlayerTile(PlayerSlot player) {
    final isRemoving = _removingPlayers.contains(player.userId);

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
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isRemoving ? AppColors.error.withValues(alpha: 0.3) : AppColors.divider,
          ),
        ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
            backgroundImage: player.userAvatar != null
                ? NetworkImage(player.userAvatar!)
                : null,
            child: player.userAvatar == null
                ? Text(
                    (player.displayName.isNotEmpty ? player.displayName : 'U')[0].toUpperCase(),
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 16),

          // Player Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.displayName,
                  style: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star,
                          size: 14,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Niveau ${player.userSkillLevel ?? '?'}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatJoinTime(player.joinedAt),
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Remove Button
          SizedBox(
            height: 32,
            child: CustomButton(
              text: isRemoving ? 'Retrait...' : 'Retirer',
              type: ButtonType.outline,
              onPressed: isRemoving ? null : () => _handleRemovePlayer(player),
              isLoading: isRemoving,
              isExpanded: false,
            ),
          ),
        ],
      ),
    ),
  );
}

  String _formatJoinTime(DateTime? joinedAt) {
    if (joinedAt == null) return 'Inconnu';

    final now = DateTime.now();
    final difference = now.difference(joinedAt);

    if (difference.inMinutes < 60) {
      return 'Il y a ${difference.inMinutes} min';
    } else if (difference.inHours < 24) {
      return 'Il y a ${difference.inHours} h';
    } else {
      return 'Il y a ${difference.inDays} j';
    }
  }

  Future<void> _handleRemovePlayer(PlayerSlot player) async {
    final shouldRemove = await _showConfirmDialog(player.displayName);
    if (!shouldRemove) return;

    setState(() {
      _removingPlayers.add(player.userId!);
    });

    try {
      final success = await matchService.removeParticipant(
        int.parse(widget.match.id),
        player.userId!,
      );

      if (mounted) {
        if (success) {
          // Remove player from local list
          widget.match.players.removeWhere((p) => p.userId == player.userId);

          AppSnackBar.success(
            context,
            '${player.displayName} ne fait plus partie du match.',
          );

          // Notify parent to refresh
          widget.onPlayersUpdated?.call();

          // Close sheet if no more players
          if (confirmedPlayers.isEmpty) {
            Navigator.of(context).pop();
          }
        } else {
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
    } finally {
      if (mounted) {
        setState(() {
          _removingPlayers.remove(player.userId);
        });
      }
    }
  }

  Future<bool> _showConfirmDialog(String playerName) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.warning,
              color: AppColors.warning,
              size: 24,
            ),
            const SizedBox(width: 12),
            Text(
              'Retirer le joueur',
              style: AppTextStyles.h6.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: Text(
          'Êtes-vous sûr de vouloir retirer $playerName de ce match ? Cette personne sera prévenue et remboursée si nécessaire.',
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
    ) ??
        false;
  }
}