import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

enum ButtonType { primary, secondary, outline, text, destructive, dark, social }

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final ButtonType type;
  final bool isLoading;
  final bool isExpanded;
  final EdgeInsets? padding;
  final Widget? leading;
  final Widget? trailing;
  final double? height;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final BorderRadius? borderRadius;
  final BorderSide? border;
  final TextStyle? textStyle;

  const CustomButton({
    super.key,
    required this.text,
    this.onPressed,
    this.type = ButtonType.primary,
    this.isLoading = false,
    this.isExpanded = true,
    this.padding,
    this.leading,
    this.trailing,
    this.height = 52,
    this.backgroundColor,
    this.foregroundColor,
    this.borderRadius,
    this.border,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final buttonChild = _buildButtonChild();

    switch (type) {
      case ButtonType.primary:
        return _buildPrimaryButton(buttonChild);
      case ButtonType.secondary:
        return _buildSecondaryButton(buttonChild);
      case ButtonType.outline:
        return _buildOutlineButton(buttonChild);
      case ButtonType.text:
        return _buildTextButton(buttonChild);
      case ButtonType.destructive:
        return _buildDestructiveButton(buttonChild);
      case ButtonType.dark:
        return _buildDarkButton(buttonChild);
      case ButtonType.social:
        return _buildSocialButton(buttonChild);
    }
  }

  Widget _buildButtonChild() {
    if (isLoading) {
      Color spinnerColor;
      if (foregroundColor != null) {
        spinnerColor = foregroundColor!;
      } else if (type == ButtonType.primary) {
        spinnerColor = AppColors.textOnPrimary; // Black spinner on lime button
      } else if (type == ButtonType.outline ||
          type == ButtonType.text ||
          type == ButtonType.social) {
        spinnerColor = AppColors.textPrimary;
      } else {
        spinnerColor = Colors.white;
      }

      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
        ),
      );
    }

    final children = <Widget>[
      if (leading != null) ...[
        leading!,
        const SizedBox(width: 8),
      ],
      Flexible(
        child: Text(
          text,
          style: _getTextStyle(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        trailing!,
      ],
    ];

    return Row(
      mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }

  Widget _buildPrimaryButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.primary,
          foregroundColor: foregroundColor ?? AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
            side: border ?? BorderSide.none,
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  Widget _buildSecondaryButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.secondary,
          foregroundColor: foregroundColor ?? Colors.white,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
            side: border ?? BorderSide.none,
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  Widget _buildOutlineButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: foregroundColor ?? AppColors.secondary,
          disabledForegroundColor: AppColors.textTertiary,
          side: border ??
              BorderSide(
                color: onPressed == null
                    ? AppColors.textTertiary
                    : (foregroundColor ?? AppColors.secondary),
                width: 1.5,
              ),
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  Widget _buildTextButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height,
      child: TextButton(
        onPressed: isLoading ? null : onPressed,
        style: TextButton.styleFrom(
          foregroundColor: foregroundColor ?? AppColors.secondary,
          disabledForegroundColor: AppColors.textTertiary,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(12),
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: child,
      ),
    );
  }

  Widget _buildDestructiveButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.error,
          foregroundColor: foregroundColor ?? Colors.white,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
            side: border ?? BorderSide.none,
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  Widget _buildDarkButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height ?? 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.black,
          foregroundColor: foregroundColor ?? Colors.white,
          disabledBackgroundColor: const Color(0xFF3A3A3C),
          disabledForegroundColor: Colors.white54,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
            side: border ?? BorderSide.none,
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  Widget _buildSocialButton(Widget child) {
    return SizedBox(
      width: isExpanded ? double.infinity : null,
      height: height ?? 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.inputFill,
          foregroundColor: foregroundColor ?? AppColors.textPrimary,
          disabledBackgroundColor: const Color(0xFFE0E0E0),
          disabledForegroundColor: const Color(0xFF9E9E9E),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(28),
            side: border ?? BorderSide.none,
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  TextStyle _getTextStyle() {
    if (textStyle != null) return textStyle!;
    final baseStyle = AppTextStyles.buttonMedium;

    switch (type) {
      case ButtonType.primary:
        return baseStyle.copyWith(
          color: foregroundColor ?? AppColors.textOnPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        );
      case ButtonType.secondary:
      case ButtonType.destructive:
      case ButtonType.dark:
        return baseStyle.copyWith(
          color: foregroundColor ?? Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        );
      case ButtonType.social:
        return baseStyle.copyWith(
          color: foregroundColor ?? AppColors.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        );
      case ButtonType.outline:
      case ButtonType.text:
        return baseStyle.copyWith(
          color: foregroundColor ?? AppColors.secondary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        );
    }
  }
}
