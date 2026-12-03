import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../features/auth/presentation/level_assessment_screen.dart';

class ProfileCompletionGuard {
  /// Checks if the current user profile is completed (level selected).
  /// If completed, returns true.
  /// If not completed, displays a warning dialog and returns false.
  static bool check(BuildContext context, {required String actionName}) {
    final user = AuthService.instance.currentUser;
    if (user != null && user.isCompleted) {
      return true;
    }

    showIncompleteProfileDialog(context, actionName: actionName);
    return false;
  }

  /// Displays the warning dialog explaining that the user must complete their profile and define their level.
  static void showIncompleteProfileDialog(BuildContext context, {required String actionName}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Profil incomplet',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Vous devez compléter votre profil et définir votre niveau de jeu avant de pouvoir $actionName.',
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sports_tennis, size: 18, color: Colors.orange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'L\'évaluation permet d\'assurer l\'équilibre des matchs.',
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.orange.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Plus tard',
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const LevelAssessmentScreen(isFromProfile: true),
                ),
              );
            },
            child: const Text(
              'Définir mon niveau',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
