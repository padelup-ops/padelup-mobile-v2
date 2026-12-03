import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_text_styles.dart';

/// Modern hero banner card displaying padel user statistics and a primary
/// "Créer un match" call-to-action button, styled with Volt lime background
/// and overlapping padel rackets illustration matching the app design system.
///
/// Features smooth entry animation (fade-in + bounce-in) and an increasing
/// number count-up animation for played matches, wins, and win rate.
class DashboardHeroStatsCard extends StatefulWidget {
  final int matchesPlayed;
  final int matchesWon;
  final double winRate;
  final VoidCallback onCreateMatch;
  final EdgeInsetsGeometry margin;

  const DashboardHeroStatsCard({
    super.key,
    required this.matchesPlayed,
    required this.matchesWon,
    required this.winRate,
    required this.onCreateMatch,
    this.margin = const EdgeInsets.symmetric(horizontal: 24),
  });

  @override
  State<DashboardHeroStatsCard> createState() => _DashboardHeroStatsCardState();
}

class _DashboardHeroStatsCardState extends State<DashboardHeroStatsCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _numberAnimation;
  late Animation<Offset> _racketSlideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    // Fade-in: from 0% to 45% of the timeline
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    // Bounce-in: elastic scale with easeOutBack from 0% to 65%
    _scaleAnimation = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );

    // Padel rackets graphic entry: slide from right with subtle bounce
    _racketSlideAnimation = Tween<Offset>(
      begin: const Offset(0.15, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.1, 0.75, curve: Curves.easeOutBack),
      ),
    );

    // Numbers count-up animation: smooth easeOutCubic deceleration
    _numberAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant DashboardHeroStatsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.matchesPlayed != widget.matchesPlayed ||
        oldWidget.matchesWon != widget.matchesWon ||
        oldWidget.winRate != widget.winRate) {
      _controller.forward(from: 0.2);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final currentMatches =
            (_numberAnimation.value * widget.matchesPlayed).round();
        final currentWins =
            (_numberAnimation.value * widget.matchesWon).round();
        final currentWinRate =
            (_numberAnimation.value * widget.winRate).round();

        final matchesText = widget.matchesPlayed == 0
            ? '0 Match Joué'
            : '$currentMatches ${currentMatches <= 1 ? "Match Joué" : "Matchs Joués"}';

        final statsSubtitle = widget.matchesPlayed == 0
            ? 'Prêt pour votre premier match ?'
            : '$currentWins ${currentWins <= 1 ? "victoire" : "victoires"}  •  $currentWinRate%\u00A0de\u00A0réussite';

        return FadeTransition(
          opacity: _fadeAnimation,
          child: Transform.scale(
            scale: _scaleAnimation.value,
            alignment: Alignment.center,
            child: Container(
              width: double.infinity,
              margin: widget.margin,
              decoration: BoxDecoration(
                color: AppColors.primaryLime,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // Padel Rackets Graphic on the right side
                  Positioned(
                    right: -40,
                    top: 10,
                    bottom: -50,
                    width: 140,
                    child: SlideTransition(
                      position: _racketSlideAnimation,
                      child: Image.asset(
                        'assets/images/padel_rackets_banner.png',
                        fit: BoxFit.contain,
                        alignment: Alignment.centerRight,
                        errorBuilder: (context, error, stackTrace) {
                          return const Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: EdgeInsets.only(right: 16),
                              child: Icon(
                                Symbols.sports_tennis_rounded,
                                size: 72,
                                color: Color(0x33000000),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Content on the left side
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 85, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Stats Headline with increasing count
                        Text(
                          matchesText,
                          style: AppTextStyles.h4.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            height: 1.15,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Stats Subtitle with increasing count (1 line guaranteed)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            statsSubtitle,
                            maxLines: 1,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.black.withValues(alpha: 0.72),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Action Button (matches 'Join Now' style -> 'Créer un match')
                        GestureDetector(
                          onTap: widget.onCreateMatch,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.black,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.black.withValues(alpha: 0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Symbols.add_circle_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Créer un match',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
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
      },
    );
  }
}
