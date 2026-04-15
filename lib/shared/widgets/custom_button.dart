import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

enum ButtonType { primary, secondary, outline, text, destructive }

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
    this.height = 56,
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
    }
  }

  Widget _buildButtonChild() {
    if (isLoading) {
      return const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.textOnPrimary),
        ),
      );
    }

    final children = <Widget>[
      if (leading != null) ...[
        leading!,
        const SizedBox(width: 8),
      ],
      Text(
        text,
        style: _getTextStyle(),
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
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
          backgroundColor: AppColors.secondary,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
          foregroundColor: AppColors.primaryBlue,
          disabledForegroundColor: AppColors.textTertiary,
          side: BorderSide(
            color: onPressed == null ? AppColors.textTertiary : AppColors.primaryBlue,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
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
          foregroundColor: AppColors.primaryBlue,
          disabledForegroundColor: AppColors.textTertiary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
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
          backgroundColor: AppColors.error,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.textTertiary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: child,
      ),
    );
  }

  TextStyle _getTextStyle() {
    final baseStyle = AppTextStyles.buttonMedium;

    switch (type) {
      case ButtonType.primary:
      case ButtonType.secondary:
      case ButtonType.destructive:
        return baseStyle.copyWith(color: AppColors.textOnPrimary);
      case ButtonType.outline:
      case ButtonType.text:
        return baseStyle.copyWith(color: AppColors.primaryBlue);
    }
  }
}