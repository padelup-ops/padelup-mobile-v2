import 'package:flutter/material.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../core/constants/tier_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class PlayerRatingScreen extends StatefulWidget {
  final MatchModel match;
  final List<PlayerSlot> playersToRate;

  const PlayerRatingScreen({
    super.key,
    required this.match,
    required this.playersToRate,
  });

  @override
  State<PlayerRatingScreen> createState() => _PlayerRatingScreenState();
}

class _PlayerRatingScreenState extends State<PlayerRatingScreen> {
  final Map<String, int> _playerRatings = {};
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Initialize all ratings to 4 (middle value of 1-8)
    for (final player in widget.playersToRate) {
      final userId = player.userId;
      if (userId != null && userId.isNotEmpty) {
        _playerRatings[userId] = 4;
      }
    }
  }

  Future<void> _submitRatings() async {
    if (_isSubmitting) return;

    // Check if all players have been rated
    bool allRated = widget.playersToRate.every(
      (player) {
        final userId = player.userId;
        return userId != null && _playerRatings.containsKey(userId) && _playerRatings[userId]! > 0;
      },
    );

    if (!allRated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez noter tous les joueurs avant de soumettre'),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final result = await MatchService.instance.submitMultipleRatings(
        matchId: int.parse(widget.match.id),
        playerRatings: _playerRatings,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Notes soumises avec succès!'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop(true); // Return true to indicate success
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Échec de la soumission des notes'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Noter les joueurs',
          style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.border,
          ),
        ),
      ),
      body: Column(
        children: [
          // Header section
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: AppColors.primaryBlue,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.match.title,
                  style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Notez vos coéquipiers (1-8)',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          // Players list
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: widget.playersToRate.length,
              itemBuilder: (context, index) {
                final player = widget.playersToRate[index];
                final userId = player.userId ?? '';
                final userName = player.userName ?? 'Joueur inconnu';
                final userAvatar = player.userAvatar;
                final userSkillLevel = player.userSkillLevel ?? 4;
                final currentRating = _playerRatings[userId] ?? 4;
                final tierInfo = TierConstants.getTierFromRating(currentRating.toDouble());

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: tierInfo.color.withValues(alpha: 0.3),
                      width: 2,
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
                      // Player info
                      Row(
                        children: [
                          // Avatar
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tierInfo.color.withValues(alpha: 0.3),
                                width: 2,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 28,
                              backgroundColor: tierInfo.color.withValues(alpha: 0.1),
                              backgroundImage: userAvatar != null
                                  ? NetworkImage(userAvatar)
                                  : null,
                              child: userAvatar == null
                                  ? Text(
                                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                                      style: AppTextStyles.h5.copyWith(
                                        color: tierInfo.color,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Name and skill level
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
                                const SizedBox(height: 4),
                                Text(
                                  'Niveau: $userSkillLevel',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Current rating badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: tierInfo.color,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$currentRating',
                              style: AppTextStyles.h5.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Tier indicator
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: tierInfo.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: tierInfo.color.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tierInfo.icon,
                              color: tierInfo.color,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tierInfo.displayName,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: tierInfo.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Rating slider
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Votre note:',
                                style: AppTextStyles.labelMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                tierInfo.description,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: tierInfo.color,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SliderTheme(
                            data: SliderThemeData(
                              activeTrackColor: tierInfo.color,
                              inactiveTrackColor: tierInfo.color.withValues(alpha: 0.2),
                              thumbColor: tierInfo.color,
                              overlayColor: tierInfo.color.withValues(alpha: 0.2),
                              valueIndicatorColor: tierInfo.color,
                              valueIndicatorTextStyle: AppTextStyles.labelMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 10,
                              ),
                            ),
                            child: Slider(
                              value: currentRating.toDouble(),
                              min: 1,
                              max: 8,
                              divisions: 7,
                              label: '$currentRating',
                              onChanged: (value) {
                                setState(() {
                                  _playerRatings[userId] = value.round();
                                });
                              },
                            ),
                          ),
                          // Rating scale labels
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(
                                8,
                                (i) => Text(
                                  '${i + 1}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: (i + 1) == currentRating
                                        ? tierInfo.color
                                        : AppColors.textTertiary,
                                    fontSize: 11,
                                    fontWeight: (i + 1) == currentRating
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Submit button
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitRatings,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: AppColors.textOnPrimary,
                    disabledBackgroundColor: AppColors.border,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: AppColors.textOnPrimary,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          'Soumettre les notes',
                          style: AppTextStyles.buttonLarge,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
