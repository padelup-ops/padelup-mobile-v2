import 'package:flutter/material.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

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

  List<PlayerSlot> get _confirmedPlayers {
    return widget.match.players
        .where((p) => p.status == PlayerStatus.confirmed && p.userId != null)
        .toList();
  }

  bool get _canSubmit {
    return _winners.isNotEmpty &&
        _losers.isNotEmpty &&
        (_winners.length + _losers.length) == _confirmedPlayers.length;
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Match finished successfully!'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Failed to finish match'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events,
                      color: AppColors.warning,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Finish Match',
                    style: AppTextStyles.h4.copyWith(fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Select winners and losers from the players',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_confirmedPlayers.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 48,
                              color: AppColors.textTertiary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No confirmed players',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._confirmedPlayers.map((player) {
                        final userId = player.userId!;
                        final userName = player.userName ?? 'Unknown Player';
                        final isWinner = _winners.contains(userId);
                        final isLoser = _losers.contains(userId);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isWinner
                                ? AppColors.success.withValues(alpha: 0.05)
                                : isLoser
                                    ? AppColors.error.withValues(alpha: 0.05)
                                    : AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isWinner
                                  ? AppColors.success
                                  : isLoser
                                      ? AppColors.error
                                      : AppColors.border,
                              width: isWinner || isLoser ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                                    backgroundImage: player.userAvatar != null
                                        ? NetworkImage(player.userAvatar!)
                                        : null,
                                    child: player.userAvatar == null
                                        ? Text(
                                            userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                                            style: AppTextStyles.labelLarge.copyWith(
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
                                          userName,
                                          style: AppTextStyles.labelLarge.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (player.userSkillLevel != null)
                                          Text(
                                            'Level ${player.userSkillLevel}',
                                            style: AppTextStyles.bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (isWinner)
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.success.withValues(alpha: 0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.emoji_events,
                                        color: AppColors.success,
                                        size: 20,
                                      ),
                                    )
                                  else if (isLoser)
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.error.withValues(alpha: 0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        color: AppColors.error,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _toggleWinner(userId),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.success,
                                        backgroundColor: isWinner
                                            ? AppColors.success.withValues(alpha: 0.1)
                                            : Colors.transparent,
                                        side: BorderSide(
                                          color: AppColors.success,
                                          width: isWinner ? 2 : 1,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                      ),
                                      child: Text(
                                        isWinner ? 'Winner ✓' : 'Winner',
                                        style: AppTextStyles.labelMedium.copyWith(
                                          color: AppColors.success,
                                          fontWeight: isWinner ? FontWeight.w600 : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _toggleLoser(userId),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                        backgroundColor: isLoser
                                            ? AppColors.error.withValues(alpha: 0.1)
                                            : Colors.transparent,
                                        side: BorderSide(
                                          color: AppColors.error,
                                          width: isLoser ? 2 : 1,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                      ),
                                      child: Text(
                                        isLoser ? 'Loser ✓' : 'Loser',
                                        style: AppTextStyles.labelMedium.copyWith(
                                          color: AppColors.error,
                                          fontWeight: isLoser ? FontWeight.w600 : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),

                    if (_confirmedPlayers.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      // Summary
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.emoji_events,
                                      color: AppColors.success,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${_winners.length}',
                                    style: AppTextStyles.h5.copyWith(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 32,
                              color: AppColors.divider,
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: AppColors.error,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${_losers.length}',
                                    style: AppTextStyles.h5.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (!_canSubmit)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.warning.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: AppColors.warning,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Assign all players to winners or losers',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),

            // Actions
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.buttonMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: (_canSubmit && !_isSubmitting) ? _handleSubmit : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.textOnPrimary,
                        disabledBackgroundColor: AppColors.border,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.textOnPrimary,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Finish Match',
                              style: AppTextStyles.buttonMedium,
                            ),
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
}
