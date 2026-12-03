import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/storage_service.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../auth/presentation/login_screen.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingItem> _slides = const [
    _OnboardingItem(
      title: 'Play',
      description:
          'Réservez vos terrains, rejoignez des matchs ouverts ou des tournois et perfectionnez votre jeu avec des entraînements.',
      imagePath: 'assets/images/onboarding_courts.png',
      accentColor: AppColors.primaryBlue,
    ),
    _OnboardingItem(
      title: 'Connect',
      description:
          'Trouvez des joueurs autour de vous et développez votre communauté de padel.',
      imagePath: 'assets/images/onboarding_matchmaking.png',
      accentColor: AppColors.courtGreen,
    ),
    _OnboardingItem(
      title: 'Compete',
      description:
          'Affrontez des joueurs de votre niveau et suivez facilement toutes vos performances.',
      imagePath: 'assets/images/onboarding_community.png',
      accentColor: AppColors.secondary,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    await StorageService.setOnboardingComplete(true);
    bool isLoggedIn = false;
    try {
      isLoggedIn = await AuthService.instance.isLoggedIn();
    } catch (e) {
      debugPrint('Error checking login state in onboarding: $e');
      isLoggedIn = false;
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            isLoggedIn ? const DashboardScreen() : const LoginScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: PadelUp logo ("Passer" lives in the bottom bar)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: SizedBox(
                height: 36,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SvgPicture.asset(
                    'assets/images/logo.svg',
                    height: 26,
                  ),
                ),
              ),
            ),

            // Page View with Slides
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Illustration
                        Expanded(
                          flex: 6,
                          child: Center(
                            child: _buildIllustration(slide, size),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Title (Big & Bold)
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.h1.copyWith(
                            fontSize: 36,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.0,
                            height: 1.15,
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Description (French)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            slide.description,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontSize: 16,
                              color: AppColors.textSecondary,
                              height: 1.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Bottom Navigation Area
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                children: [
                  // Indicators
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: _slides.length,
                    effect: ExpandingDotsEffect(
                      activeDotColor: AppColors.secondary,
                      dotColor: AppColors.border,
                      dotHeight: 8,
                      dotWidth: 8,
                      expansionFactor: 3.5,
                      spacing: 6,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Action Button
                  if (isLastPage) ...[
                    CustomButton(
                      text: 'Commencer sur PadelUp',
                      onPressed: _completeOnboarding,
                      // Same black as the label on the lime button.
                      leading: const Icon(
                        Icons.rocket_launch_rounded,
                        size: 20,
                        color: AppColors.textOnPrimary,
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          // Pill, like the app's other buttons; soft border so
                          // it stays secondary next to "Suivant".
                          child: CustomButton(
                            text: 'Passer',
                            type: ButtonType.outline,
                            onPressed: _completeOnboarding,
                            foregroundColor: AppColors.textPrimary,
                            border: const BorderSide(color: AppColors.border, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 2,
                          child: CustomButton(
                            text: 'Suivant',
                            onPressed: _nextPage,
                            // Same black as the label on the lime button.
                            trailing: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppColors.textOnPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIllustration(_OnboardingItem slide, Size size) {
    final boxHeight = size.height * 0.40;
    // Capped to the box height so the glow isn't clipped on wide screens
    // (unfolded foldables, tablets, landscape). Unchanged on phones.
    final glowSize = math.min(size.width * 0.72, boxHeight);

    return SizedBox(
      height: boxHeight,
      width: size.width * 0.88,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft ambient circular glow matching the slide accent color
          Container(
            width: glowSize,
            height: glowSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  slide.accentColor.withValues(alpha: 0.16),
                  slide.accentColor.withValues(alpha: 0.04),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.65, 1.0],
              ),
            ),
          ),
          // Transparent 3D character illustration
          Image.asset(
            slide.imagePath,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              // Elegant fallback graphic if the asset image is loading or missing
              return _buildFallbackGraphic(slide);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackGraphic(_OnboardingItem slide) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            slide.accentColor.withValues(alpha: 0.12),
            AppColors.background,
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            color: slide.accentColor.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(
              color: slide.accentColor.withValues(alpha: 0.4),
              width: 2,
            ),
          ),
          child: Icon(
            Icons.sports_tennis_rounded,
            size: 44,
            color: slide.accentColor == AppColors.primaryBlue
                ? AppColors.secondary
                : slide.accentColor,
          ),
        ),
      ),
    );
  }
}

class _OnboardingItem {
  final String title;
  final String description;
  final String imagePath;
  final Color accentColor;

  const _OnboardingItem({
    required this.title,
    required this.description,
    required this.imagePath,
    required this.accentColor,
  });
}

