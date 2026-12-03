import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

enum AppSnackBarType { success, error, warning, info }

/// App-wide toast, styled like the floating dock: a dark rounded card with
/// white text and a coloured status badge.
///
/// Use these helpers instead of building `SnackBar`s inline so every message
/// looks the same:
///
/// ```dart
/// AppSnackBar.success(context, 'Merci ! Vos notes ont été envoyées.');
/// AppSnackBar.error(context, result['message'] ?? AppMessages.genericError);
/// ```
class AppSnackBar {
  AppSnackBar._();

  static void success(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        type: AppSnackBarType.success,
        title: title,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void error(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        type: AppSnackBarType.error,
        title: title,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void warning(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        type: AppSnackBarType.warning,
        title: title,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  static void info(
    BuildContext context,
    String message, {
    String? title,
    IconData? icon,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      show(
        context,
        message,
        type: AppSnackBarType.info,
        title: title,
        icon: icon,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  /// Shows a toast, replacing the one currently visible so messages from
  /// quick successive actions don't queue up.
  static void show(
    BuildContext context,
    String message, {
    AppSnackBarType type = AppSnackBarType.info,
    String? title,
    IconData? icon,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(build(
        message,
        type: type,
        title: title,
        icon: icon,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      ));
  }

  static SnackBar build(
    String message, {
    AppSnackBarType type = AppSnackBarType.info,
    String? title,
    IconData? icon,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final style = _BadgeStyle.of(type);
    final hasTitle = title != null && title.isNotEmpty;

    return SnackBar(
      backgroundColor: AppColors.darkCard,
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      duration: duration ??
          (type == AppSnackBarType.error
              ? const Duration(seconds: 5)
              : const Duration(seconds: 4)),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: AppColors.primary,
              onPressed: onAction,
            )
          : null,
      content: Row(
        crossAxisAlignment:
            hasTitle ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: style.background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon ?? style.icon, size: 18, color: style.foreground),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasTitle)
                  Text(
                    title,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textOnDark,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                if (message.isNotEmpty)
                  Text(
                    message,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: hasTitle
                          ? AppColors.textOnDark.withValues(alpha: 0.72)
                          : AppColors.textOnDark,
                      fontWeight: hasTitle ? FontWeight.w400 : FontWeight.w500,
                      fontSize: hasTitle ? 13 : 14,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeStyle {
  final Color background;
  final Color foreground;
  final IconData icon;

  const _BadgeStyle(this.background, this.foreground, this.icon);

  static _BadgeStyle of(AppSnackBarType type) {
    switch (type) {
      case AppSnackBarType.success:
        return const _BadgeStyle(
          AppColors.primary,
          AppColors.textOnPrimary,
          Icons.check_rounded,
        );
      case AppSnackBarType.error:
        return const _BadgeStyle(
          AppColors.error,
          AppColors.textOnDark,
          Icons.close_rounded,
        );
      case AppSnackBarType.warning:
        return const _BadgeStyle(
          AppColors.warning,
          AppColors.black,
          Icons.priority_high_rounded,
        );
      case AppSnackBarType.info:
        return _BadgeStyle(
          AppColors.textOnDark.withValues(alpha: 0.14),
          AppColors.textOnDark,
          Icons.info_outline_rounded,
        );
    }
  }
}
