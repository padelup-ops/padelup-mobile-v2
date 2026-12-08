import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../services/app_update_service.dart';
import '../../services/deep_link_service.dart';
import '../auth/presentation/login_screen.dart';
import '../dashboard/presentation/dashboard_screen.dart';
import 'presentation/update_prompt_screen.dart';
import '../../core/services/storage_service.dart';
import '../onboarding/presentation/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late VideoPlayerController _videoController;
  bool _isVideoInitialized = false;

  bool _isAuthCheckDone = false;
  bool _isVideoPlaybackDone = false;
  bool _isUpdateCheckDone = false;
  bool _isNavigationStarted = false;
  Widget? _nextScreen;
  AppUpdateCheckResult? _updateCheckResult;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: AppConstants.defaultAnimationDuration,
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _animationController.forward();

    // Initialize Video Player
    _videoController = VideoPlayerController.asset(
      AppColors.isDark
          ? 'assets/videos/logo_dark.mp4'
          : 'assets/videos/logo.mp4',
    );
    try {
      _videoController
          .initialize()
          .then((_) {
            if (mounted) {
              setState(() {
                _isVideoInitialized = true;
              });
              _videoController.addListener(_videoListener);
              _videoController.play();
              _videoController.setLooping(false);
            }
          })
          .catchError((error) {
            debugPrint('Video player initialization failed: $error');
            _handleVideoFailure();
          });
    } catch (e) {
      debugPrint('Video player synchronous initialization failed: $e');
      _handleVideoFailure();
    }

    // Check authentication status and app updates in parallel
    _checkAuthenticationStatus();
    _checkUpdates();

    // Installed from a match share link? Recover it before onboarding/sign-up
    // (where the user may copy something else, like a verification code).
    final isFreshInstall = !StorageService.isOnboardingComplete();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinkService.instance.checkClipboardAfterInstall(
        isFreshInstall: isFreshInstall,
      );
    });

    // Fallback safety timeout: ensure splash screen navigates after 6 seconds max if video hangs or fails
    Future.delayed(const Duration(seconds: 6), () {
      if (mounted && !_isNavigationStarted) {
        if (!_isVideoInitialized || !_videoController.value.isPlaying) {
          _isVideoPlaybackDone = true;
          _isAuthCheckDone = true;
          _isUpdateCheckDone = true;
          _nextScreen ??= StorageService.isOnboardingComplete()
              ? const LoginScreen()
              : const OnboardingScreen();
          _attemptNavigation();
        }
      }
    });
  }

  void _handleVideoFailure() {
    if (mounted) {
      setState(() {
        _isVideoPlaybackDone = true;
      });
      _attemptNavigation();
    }
  }

  void _videoListener() {
    if (!mounted) return;
    final value = _videoController.value;
    // Check if the video has played completely to the end
    if (value.isInitialized &&
        (!value.isPlaying || value.position >= value.duration) &&
        value.position > Duration.zero) {
      _videoController.removeListener(_videoListener);
      _isVideoPlaybackDone = true;
      _attemptNavigation();
    }
  }

  Future<void> _checkAuthenticationStatus() async {
    // 1. If user has not completed onboarding, show onboarding first
    final isOnboardingComplete = StorageService.isOnboardingComplete();
    Widget destination;

    if (!isOnboardingComplete) {
      destination = const OnboardingScreen();
    } else {
      // 2. Otherwise check if user is logged in
      final isLoggedIn = await AuthService.instance.isLoggedIn();
      if (isLoggedIn) {
        // Try to validate the token and load user data
        final profileResult = await AuthService.instance.getProfile();
        if (profileResult['success'] == true) {
          destination = const DashboardScreen();
        } else {
          destination = const LoginScreen();
        }
      } else {
        destination = const LoginScreen();
      }
    }

    if (mounted) {
      _isAuthCheckDone = true;
      _nextScreen = destination;
      _attemptNavigation();
    }
  }

  Future<void> _checkUpdates() async {
    final result = await AppUpdateService.instance.checkForUpdates();
    if (mounted) {
      setState(() {
        _updateCheckResult = result;
        _isUpdateCheckDone = true;
      });
      _attemptNavigation();
    }
  }

  void _attemptNavigation() {
    if (_isAuthCheckDone &&
        _isVideoPlaybackDone &&
        _isUpdateCheckDone &&
        !_isNavigationStarted) {
      // 1. Force update takes absolute precedence - displays non-dismissible required update modal
      if (_updateCheckResult?.status == UpdateStatus.forceUpdate) {
        _isNavigationStarted = true;
        AppUpdateService.showForceUpdateModal(context, _updateCheckResult!);
        return;
      }

      // 2. Soft update displays the bottom sheet first, then navigates on dismiss
      if (_updateCheckResult?.status == UpdateStatus.softUpdate) {
        _isNavigationStarted = true;
        showSoftUpdateBottomSheet(
          context: context,
          storeUrl: _updateCheckResult!.storeUrl,
          latestVersion: _updateCheckResult!.latestVersion,
          onDismiss: () {
            if (mounted) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => _nextScreen!),
              );
            }
          },
        );
        return;
      }

      // 3. Normal navigation if no updates are found
      _isNavigationStarted = true;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (context) => _nextScreen!));
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _videoController.removeListener(_videoListener);
    _videoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Center(
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // App Logo Video Animation
                    _isVideoInitialized
                        ? SizedBox(
                            width: 280,
                            child: ClipRect(
                              child: AspectRatio(
                                aspectRatio: _videoController.value.aspectRatio,
                                child: Transform.scale(
                                  scale:
                                      1.02, // slightly scale to hide sub-pixel rendering artifact lines at the edge
                                  child: VideoPlayer(_videoController),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox(width: 280, height: 120),
                    const SizedBox(height: 8),

                    Text(
                      'Trouver • Jouer • Connecter',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
