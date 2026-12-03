import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_text_styles.dart';

class TicketReceiptWidget extends StatelessWidget {
  final Widget topContent;
  final Widget bottomContent;
  final String? barcodeText;
  final double notchRadius;

  const TicketReceiptWidget({
    super.key,
    required this.topContent,
    required this.bottomContent,
    this.barcodeText,
    this.notchRadius = 14.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.all(Radius.circular(24)),
        boxShadow: AppShadows.cardShadow,
      ),
      child: ClipPath(
        clipper: _TicketClipper(notchRadius: notchRadius),
        child: Container(
          color: AppColors.surface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              topContent,
              // Dashed perforation line with side notches
              Padding(
                padding: EdgeInsets.symmetric(horizontal: notchRadius + 4),
                child: const _DashedLine(color: AppColors.perforatedLine),
              ),
              bottomContent,
              if (barcodeText != null) ...[
                const SizedBox(height: 12),
                _buildBarcode(barcodeText!),
                const SizedBox(height: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBarcode(String code) {
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(46, (index) {
              final isThick = index % 3 == 0 || index % 7 == 0;
              final isSpace = index % 5 == 0 && index % 2 != 0;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                width: isThick ? 3.5 : 1.8,
                color: isSpace ? Colors.transparent : AppColors.black,
              );
            }),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          code,
          style: AppTextStyles.caption.copyWith(
            letterSpacing: 3.0,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TicketClipper extends CustomClipper<Path> {
  final double notchRadius;

  _TicketClipper({required this.notchRadius});

  @override
  Path getClip(Size size) {
    final path = Path();
    final r = notchRadius;
    final w = size.width;
    final h = size.height;

    // Corner radius
    const cr = 24.0;

    // Start at top-left
    path.moveTo(0, cr);
    path.quadraticBezierTo(0, 0, cr, 0);
    path.lineTo(w - cr, 0);
    path.quadraticBezierTo(w, 0, w, cr);

    // Right edge down to notch (at roughly 60% height or center)
    // To position accurately, we clip at middle or calculated offset
    final notchY = h * 0.58;

    path.lineTo(w, notchY - r);
    // Right notch inward
    path.arcToPoint(
      Offset(w, notchY + r),
      radius: Radius.circular(r),
      clockwise: false,
    );

    // Down to bottom-right
    path.lineTo(w, h - cr);
    path.quadraticBezierTo(w, h, w - cr, h);
    path.lineTo(cr, h);
    path.quadraticBezierTo(0, h, 0, h - cr);

    // Left edge up to left notch
    path.lineTo(0, notchY + r);
    // Left notch inward
    path.arcToPoint(
      Offset(0, notchY - r),
      radius: Radius.circular(r),
      clockwise: false,
    );

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DashedLine extends StatelessWidget {
  final Color color;

  const _DashedLine({
    this.color = AppColors.perforatedLine,
  });

  @override
  Widget build(BuildContext context) {
    const height = 1.5;
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        final count = (boxWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(count, (_) {
            return const SizedBox(
              width: dashWidth,
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(color: AppColors.perforatedLine),
              ),
            );
          }),
        );
      },
    );
  }
}

