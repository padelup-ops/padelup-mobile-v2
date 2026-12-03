import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'custom_button.dart';

/// Centered prompt in the app's style: lime icon badge, title, message, an
/// optional note, a lime primary button and an optional "later" button.
///
/// ```dart
/// AppPromptDialog.show(
///   context,
///   icon: Icons.star_rounded,
///   title: 'Évaluez votre match !',
///   message: '…',
///   primaryLabel: 'Noter les joueurs',
///   onPrimary: () => …,
/// );
/// ```
class AppPromptDialog extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final IconData? noteIcon;
  final Color? noteIconColor;
  final String? note;
  final String primaryLabel;
  final IconData? primaryIcon;

  /// Runs after the dialog has closed.
  final VoidCallback? onPrimary;

  /// Closes the dialog without action, e.g. "Plus tard". Hidden when null.
  final String? secondaryLabel;

  const AppPromptDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.noteIcon,
    this.noteIconColor,
    this.note,
    required this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.secondaryLabel,
  });

  static Future<void> show(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    IconData? noteIcon,
    Color? noteIconColor,
    String? note,
    required String primaryLabel,
    IconData? primaryIcon,
    VoidCallback? onPrimary,
    String? secondaryLabel,
    bool barrierDismissible = true,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => AppPromptDialog(
        icon: icon,
        title: title,
        message: message,
        noteIcon: noteIcon,
        noteIconColor: noteIconColor,
        note: note,
        primaryLabel: primaryLabel,
        primaryIcon: primaryIcon,
        onPrimary: onPrimary,
        secondaryLabel: secondaryLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 28, 24, secondaryLabel == null ? 24 : 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Lime disc inside a soft lime halo
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 32, color: AppColors.textOnPrimary),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (note != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.chipBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        noteIcon ?? Icons.info_outline_rounded,
                        size: 20,
                        color: noteIconColor ?? AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          note!,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              CustomButton(
                text: primaryLabel,
                leading: primaryIcon != null ? Icon(primaryIcon, size: 20) : null,
                onPressed: () {
                  Navigator.of(context).pop();
                  onPrimary?.call();
                },
              ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 4),
                CustomButton(
                  text: secondaryLabel!,
                  type: ButtonType.text,
                  height: 44,
                  foregroundColor: AppColors.textSecondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
