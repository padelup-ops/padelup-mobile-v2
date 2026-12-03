import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';
import 'level_assessment_screen.dart';

class HandednessSelectionScreen extends StatefulWidget {
  final bool isFromProfile; // true if coming from profile edit, false if onboarding

  const HandednessSelectionScreen({
    super.key,
    this.isFromProfile = false,
  });

  @override
  State<HandednessSelectionScreen> createState() => _HandednessSelectionScreenState();
}

class _HandednessSelectionScreenState extends State<HandednessSelectionScreen>
    with SingleTickerProviderStateMixin {
  bool? _isRightHanded = true; // Default to right-handed as requested
  bool _isLoading = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _submitHandedness() async {
    if (_isRightHanded == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final result = await AuthService.instance.updateHandedness(_isRightHanded!);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          if (widget.isFromProfile) {
            Navigator.of(context).pop(_isRightHanded);
          } else {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const LevelAssessmentScreen(isFromProfile: false),
              ),
            );
          }
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible d'enregistrer votre main de jeu. Veuillez réessayer.",
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible d'enregistrer votre main de jeu. Veuillez réessayer.",
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Position de jeu',
          style: AppTextStyles.h6,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Où vous placez-vous sur le terrain ?',
                        style: AppTextStyles.h3.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sélectionnez votre côté de prédilection sur la piste de padel.',
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 40),
                      Row(
                        children: [
                          // Left side card
                          Expanded(
                            child: _buildHandednessCard(
                              title: 'À gauche',
                              subtitle: 'Côté revers',
                              isLeft: true,
                              isSelected: _isRightHanded == false,
                              themeColor: AppColors.black,
                              onTap: () {
                                setState(() {
                                  _isRightHanded = false;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Right side card
                          Expanded(
                            child: _buildHandednessCard(
                              title: 'À droite',
                              subtitle: 'Côté coup de droit',
                              isLeft: false,
                              isSelected: _isRightHanded == true,
                              themeColor: AppColors.primary,
                              onTap: () {
                                setState(() {
                                  _isRightHanded = true;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(24.0),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomButton(
                      text: _isLoading ? 'Enregistrement...' : 'Suivant',
                      onPressed: _isRightHanded != null ? _submitHandedness : null,
                      isLoading: _isLoading,
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHandednessCard({
    required String title,
    required String subtitle,
    required bool isLeft,
    required bool isSelected,
    required Color themeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 240,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppColors.black : AppColors.cardBorder,
            width: isSelected ? 2.5 : 1.2,
          ),
          boxShadow: isSelected ? AppShadows.elevatedCardShadow : AppShadows.cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: CustomPaint(
                    painter: PadelCourtPositionPainter(
                      isLeft: isLeft,
                      themeColor: themeColor,
                      isSelected: isSelected,
                    ),
                    child: Container(),
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.cardBorder),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Column(
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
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
  }
}

class PadelCourtPositionPainter extends CustomPainter {
  final bool isLeft;
  final Color themeColor;
  final bool isSelected;

  PadelCourtPositionPainter({
    required this.isLeft,
    required this.themeColor,
    required this.isSelected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;

    // Translate to center
    final centerX = size.width / 2;
    final centerY = size.height / 2;

    // Draw background highlight circle if selected
    if (isSelected) {
      paint.color = themeColor.withOpacity(0.08);
      paint.style = PaintingStyle.fill;
      canvas.drawCircle(Offset(centerX, centerY), size.width * 0.44, paint);
    }

    // Padel court dimensions (proportional)
    final double courtWidth = size.width * 0.65;
    final double courtHeight = size.height * 0.70;

    final courtRect = Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: courtWidth,
      height: courtHeight,
    );

    // 1. Draw Padel Court Base/Glass Boundary Walls (Outer boundary)
    paint.color = isSelected
        ? themeColor.withOpacity(0.12)
        : AppColors.textSecondary.withOpacity(0.05);
    paint.style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(courtRect, const Radius.circular(8)),
      paint,
    );

    // 2. Draw Highlighted Quadrant (Left vs Right)
    // The player stands on the bottom side of the court facing the net.
    // So "Left side" is the bottom-left quadrant.
    // "Right side" is the bottom-right quadrant.
    final highlightRect = isLeft
        ? Rect.fromLTRB(courtRect.left, centerY, centerX, courtRect.bottom)
        : Rect.fromLTRB(centerX, centerY, courtRect.right, courtRect.bottom);

    paint.color = isSelected
        ? themeColor.withOpacity(0.35)
        : AppColors.textSecondary.withOpacity(0.15);
    paint.style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        highlightRect,
        bottomLeft: isLeft ? const Radius.circular(8) : Radius.zero,
        bottomRight: !isLeft ? const Radius.circular(8) : Radius.zero,
      ),
      paint,
    );

    // 3. Draw Court Markings (White Lines)
    paint.color = Colors.white.withOpacity(isSelected ? 0.9 : 0.4);
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 2.0;

    // Court outline
    canvas.drawRRect(
      RRect.fromRectAndRadius(courtRect, const Radius.circular(8)),
      paint,
    );

    // Service lines (horizontal lines at 25% from top and bottom)
    final serviceLineOffset = courtHeight * 0.25;
    final topServiceY = centerY - serviceLineOffset;
    final bottomServiceY = centerY + serviceLineOffset;

    canvas.drawLine(
      Offset(courtRect.left, topServiceY),
      Offset(courtRect.right, topServiceY),
      paint,
    );
    canvas.drawLine(
      Offset(courtRect.left, bottomServiceY),
      Offset(courtRect.right, bottomServiceY),
      paint,
    );

    // Center service line (vertical line between the two service lines)
    canvas.drawLine(
      Offset(centerX, topServiceY),
      Offset(centerX, bottomServiceY),
      paint,
    );

    // 4. Draw Net (Center line)
    paint.color = (isSelected ? themeColor : AppColors.textSecondary).withOpacity(0.7);
    paint.strokeWidth = 3.5;
    canvas.drawLine(
      Offset(courtRect.left - 4, centerY),
      Offset(courtRect.right + 4, centerY),
      paint,
    );

    // Net posts (small dots on sides of net)
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(Offset(courtRect.left - 4, centerY), 3, paint);
    canvas.drawCircle(Offset(courtRect.right + 4, centerY), 3, paint);

    // 5. Draw Player Avatar (A glowing circle inside the selected quadrant)
    final playerX = isLeft
        ? (courtRect.left + centerX) / 2
        : (centerX + courtRect.right) / 2;
    final playerY = (centerY + courtRect.bottom) / 2;

    // Outer glow for player avatar
    paint.color = isSelected ? themeColor.withOpacity(0.4) : AppColors.textSecondary.withOpacity(0.2);
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(Offset(playerX, playerY), 10.0, paint);

    // Inner player dot
    paint.color = isSelected ? Colors.white : AppColors.background;
    canvas.drawCircle(Offset(playerX, playerY), 5.5, paint);

    paint.color = isSelected ? themeColor : AppColors.textSecondary;
    canvas.drawCircle(Offset(playerX, playerY), 3.0, paint);
  }

  @override
  bool shouldRepaint(covariant PadelCourtPositionPainter oldDelegate) {
    return oldDelegate.isLeft != isLeft ||
        oldDelegate.themeColor != themeColor ||
        oldDelegate.isSelected != isSelected;
  }
}
