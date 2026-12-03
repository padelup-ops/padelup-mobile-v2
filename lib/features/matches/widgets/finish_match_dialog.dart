import 'package:flutter/material.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/match_service.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'solo_victory_dialog.dart';

class FinishMatchDialog extends StatefulWidget {
  final MatchModel match;
  final VoidCallback onMatchFinished;

  const FinishMatchDialog({
    super.key,
    required this.match,
    required this.onMatchFinished,
  });

  static Future<void> show(
    BuildContext context,
    MatchModel match,
    VoidCallback onMatchFinished,
  ) {
    // Nothing to declare when the organizer played alone: they win by default.
    if (match.isSoloMatch) {
      return SoloVictoryDialog.show(context, match, onRecorded: onMatchFinished);
    }

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => FinishMatchDialog(
        match: match,
        onMatchFinished: onMatchFinished,
      ),
    );
  }

  @override
  State<FinishMatchDialog> createState() => _FinishMatchDialogState();
}

class _FinishMatchDialogState extends State<FinishMatchDialog> {
  final Set<String> _winners = {};
  final Set<String> _losers = {};
  bool _isSubmitting = false;

  bool get _isAlreadyCompleted =>
      widget.match.status == MatchStatus.completed ||
      widget.match.winnerIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    for (final wid in widget.match.winnerIds) {
      _winners.add(wid.toString());
    }
    for (final lid in widget.match.loserIds) {
      _losers.add(lid.toString());
    }
  }

  List<PlayerSlot> get _confirmedPlayers {
    return widget.match.players
        .where((p) => p.status == PlayerStatus.confirmed && p.userId != null)
        .toList();
  }

  int get _unassignedCount =>
      _confirmedPlayers.length - (_winners.length + _losers.length);

  bool get _canSubmit {
    if (_confirmedPlayers.length < 2) return false;
    return _winners.isNotEmpty && _losers.isNotEmpty && _unassignedCount == 0;
  }

  void _toggleWinner(String userId) {
    setState(() {
      if (_winners.contains(userId)) {
        _winners.remove(userId);
      } else {
        _winners.add(userId);
        _losers.remove(userId);
      }
    });
  }

  void _toggleLoser(String userId) {
    setState(() {
      if (_losers.contains(userId)) {
        _losers.remove(userId);
      } else {
        _losers.add(userId);
        _winners.remove(userId);
      }
    });
  }

  Future<void> _handleSubmit() async {
    if (!_canSubmit || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final result = await MatchService.instance.finishMatch(
        matchId: int.parse(widget.match.id),
        winnerIds: _winners.toList(),
        loserIds: _losers.toList(),
      );

      if (!mounted) return;

      if (result['success'] == true) {
        Navigator.of(context).pop();
        widget.onMatchFinished();
        // Client-side text: the dialog knows which case it is in, so it
        // doesn't depend on the exact wording of the server's message.
        final successMsg = _isAlreadyCompleted
            ? 'Résultats mis à jour.'
            : 'Match terminé ! Les résultats ont été enregistrés.';
        AppSnackBar.success(context, successMsg);
      } else {
        setState(() => _isSubmitting = false);
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'enregistrer les résultats. Veuillez réessayer.",
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppSnackBar.error(
        context,
        AppMessages.fromException(
          e,
          "Impossible d'enregistrer les résultats. Veuillez réessayer.",
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _confirmedPlayers.isEmpty
                      ? [_buildEmptyState()]
                      : _confirmedPlayers.map(_buildPlayerCard).toList(),
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: Material(
              color: AppColors.chipBackground,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isSubmitting ? null : () => Navigator.of(context).pop(),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      size: 28,
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _isAlreadyCompleted ? 'Résultats du match' : 'Terminer le match',
                  style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Désignez les vainqueurs et les perdants.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (_confirmedPlayers.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildStatusChip(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip() {
    final String text;
    final bool ready = _canSubmit;
    if (ready) {
      final w = _winners.length;
      final l = _losers.length;
      text = '$w vainqueur${w > 1 ? 's' : ''} · $l perdant${l > 1 ? 's' : ''}';
    } else if (_unassignedCount > 0) {
      final n = _unassignedCount;
      text = n == 1
          ? '1 joueur reste à désigner'
          : '$n joueurs restent à désigner';
    } else {
      text = 'Il faut au moins un vainqueur et un perdant';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: ready
            ? AppColors.primary.withValues(alpha: 0.22)
            : AppColors.chipBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ready)
            const Icon(
              Icons.check_circle_rounded,
              size: 14,
              color: AppColors.textPrimary,
            )
          else
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: AppColors.warning,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: AppTextStyles.labelSmall.copyWith(
                color: ready ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.people_outline_rounded,
            size: 44,
            color: AppColors.textTertiary,
          ),
          const SizedBox(height: 12),
          Text(
            'Aucun joueur confirmé dans ce match.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard(PlayerSlot player) {
    final userId = player.userId!;
    final userName = player.displayName;
    final isWinner = _winners.contains(userId);
    final isLoser = _losers.contains(userId);
    final hasAvatar =
        player.userAvatar != null && player.userAvatar!.trim().isNotEmpty;
    final subtitle = [
      if (player.userSkillLevel != null) 'Niveau ${player.userSkillLevel}',
      if (userId == widget.match.organizerId) 'Organisateur',
    ].join(' · ');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isWinner
            ? AppColors.primary.withValues(alpha: 0.08)
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isWinner
              ? AppColors.primary
              : isLoser
                  ? AppColors.textPrimary.withValues(alpha: 0.18)
                  : AppColors.cardBorder,
          width: (isWinner || isLoser) ? 1.5 : 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.chipBackground,
                backgroundImage:
                    hasAvatar ? NetworkImage(player.userAvatar!) : null,
                child: hasAvatar
                    ? null
                    : Text(
                        userName.isNotEmpty ? userName[0].toUpperCase() : '?',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Pill toggle: lime for a win, black for a loss (a loss is a
          // result, not an error, so no red).
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.chipBackground,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ResultSegment(
                    label: 'Vainqueur',
                    icon: Icons.emoji_events_rounded,
                    selected: isWinner,
                    selectedBackground: AppColors.primary,
                    selectedForeground: AppColors.textOnPrimary,
                    onTap: _isSubmitting ? null : () => _toggleWinner(userId),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ResultSegment(
                    label: 'Défaite',
                    icon: Icons.close_rounded,
                    selected: isLoser,
                    selectedBackground: AppColors.darkCard,
                    selectedForeground: AppColors.textOnDark,
                    onTap: _isSubmitting ? null : () => _toggleLoser(userId),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider, width: 1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomButton(
            text: _isAlreadyCompleted
                ? 'Valider les résultats'
                : 'Valider le match',
            isLoading: _isSubmitting,
            onPressed: _canSubmit ? _handleSubmit : null,
            leading: const Icon(Icons.check_rounded, size: 20),
          ),
          const SizedBox(height: 4),
          CustomButton(
            text: 'Annuler',
            type: ButtonType.text,
            height: 44,
            foregroundColor: AppColors.textSecondary,
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _ResultSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedBackground;
  final Color selectedForeground;
  final VoidCallback? onTap;

  const _ResultSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedBackground,
    required this.selectedForeground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground =
        selected ? selectedForeground : AppColors.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          decoration: BoxDecoration(
            color: selected ? selectedBackground : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 6),
              // Flexible so large system text sizes shrink the label
              // instead of overflowing the pill.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
