import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_text_styles.dart';

/// Reusable card component displaying user match statistics:
/// - Matchs (played)
/// - Gagnés (won)
/// - Taux de victoire (win rate %)
class QuickStatsCard extends StatelessWidget {
  final int matchesPlayed;
  final int matchesWon;
  final double winRate;
  final EdgeInsetsGeometry margin;

  const QuickStatsCard({
    super.key,
    required this.matchesPlayed,
    required this.matchesWon,
    required this.winRate,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.primaryLime,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.cardShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _buildStatItem(
                'Matchs',
                '$matchesPlayed',
                Symbols.sports_tennis_rounded,
              ),
            ),
            Container(
              width: 1,
              height: 38,
              color: AppColors.black.withValues(alpha: 0.15),
            ),
            Expanded(
              child: _buildStatItem(
                'Gagnés',
                '$matchesWon',
                Symbols.emoji_events_rounded,
              ),
            ),
            Container(
              width: 1,
              height: 38,
              color: AppColors.black.withValues(alpha: 0.15),
            ),
            Expanded(
              child: _buildStatItem(
                'Victoires',
                '${winRate.toInt()}%',
                Symbols.trending_up_rounded,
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
          color: AppColors.black,
          size: 24,
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTextStyles.h6.copyWith(
            color: AppColors.black,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.black.withValues(alpha: 0.75),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
