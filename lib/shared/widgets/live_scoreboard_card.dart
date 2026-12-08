import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class LiveScoreboardCard extends StatelessWidget {
  final String team1Name;
  final String team2Name;
  final int team1Score;
  final int team2Score;
  final String durationText;
  final bool isLive;
  final VoidCallback? onTeam1Increment;
  final VoidCallback? onTeam1Decrement;
  final VoidCallback? onTeam2Increment;
  final VoidCallback? onTeam2Decrement;
  final VoidCallback? onCancel;
  final VoidCallback? onEndMatch;

  const LiveScoreboardCard({
    super.key,
    required this.team1Name,
    required this.team2Name,
    required this.team1Score,
    required this.team2Score,
    this.durationText = '00:00',
    this.isLive = true,
    this.onTeam1Increment,
    this.onTeam1Decrement,
    this.onTeam2Increment,
    this.onTeam2Decrement,
    this.onCancel,
    this.onEndMatch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Live & Timer Header
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.liveRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'LIVE',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.timer_rounded, size: 14, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      durationText,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Teams and Score Display
          Row(
            children: [
              // Team 1
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'TEAM 1',
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white54,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      team1Name,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              // Big Score
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '$team1Score : $team2Score',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    letterSpacing: 2.0,
                  ),
                ),
              ),

              // Team 2
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'TEAM 2',
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white54,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      team2Name,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Steppers
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Team 1 Stepper (- / +)
              Row(
                children: [
                  _ScoreButton(
                    icon: Symbols.remove_rounded,
                    isLime: false,
                    onTap: onTeam1Decrement,
                  ),
                  const SizedBox(width: 8),
                  _ScoreButton(
                    icon: Symbols.add_rounded,
                    isLime: true,
                    onTap: onTeam1Increment,
                  ),
                ],
              ),
              // Team 2 Stepper (- / +)
              Row(
                children: [
                  _ScoreButton(
                    icon: Symbols.remove_rounded,
                    isLime: false,
                    onTap: onTeam2Decrement,
                  ),
                  const SizedBox(width: 8),
                  _ScoreButton(
                    icon: Symbols.add_rounded,
                    isLime: true,
                    onTap: onTeam2Increment,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Bottom Action Buttons (Cancel & End Match)
          Row(
            children: [
              if (onCancel != null)
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.15),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: onCancel,
                    child: const Text('Annuler', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              if (onCancel != null && onEndMatch != null) const SizedBox(width: 12),
              if (onEndMatch != null)
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textOnPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: onEndMatch,
                    child: const Text('Terminer le match', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreButton extends StatelessWidget {
  final IconData icon;
  final bool isLime;
  final VoidCallback? onTap;

  const _ScoreButton({
    required this.icon,
    required this.isLime,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isLime ? AppColors.primary : Colors.white.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            icon,
            size: 20,
            color: isLime ? AppColors.ink : Colors.white,
          ),
        ),
      ),
    );
  }
}

