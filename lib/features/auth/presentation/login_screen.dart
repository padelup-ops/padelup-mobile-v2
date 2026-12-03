import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/social_auth_icons.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import 'profile_setup_screen.dart';
import '../../../shared/models/user_model.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../../shared/utils/responsive.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  int _logoTapCount = 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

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

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await AuthService.instance.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        // Navigate to dashboard
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const DashboardScreen(),
          ),
        );
      } else {
        setState(() {
          _errorMessage = result['message'] ??
              'Connexion impossible. Vérifiez vos identifiants et réessayez.';
        });

        // Show error message
        AppSnackBar.error(context, _errorMessage!);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = AppMessages.fromException(
          e,
          'Connexion impossible. Veuillez réessayer.',
        );
      });

      AppSnackBar.error(context, _errorMessage!);
    }
  }

  void _navigateToRegister() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const RegisterScreen(),
      ),
    );
  }

  Future<void> _handleGoogleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await AuthService.instance.loginWithGoogle();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        final isNewUser = result['is_new_user'] == true;
        if (isNewUser) {
          final user = result['user'] as UserModel?;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => ProfileSetupScreen(
                name: user?.name ?? '',
                email: user?.email ?? '',
              ),
            ),
          );
        } else {
          // Navigate to dashboard
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const DashboardScreen(),
            ),
          );
        }
      } else {
        // Only show error if it wasn't cancelled by user
        if (result['message'] != AppMessages.signInCancelled) {
          setState(() {
            _errorMessage = result['message'] ??
                'Impossible de vous connecter avec Google. Veuillez réessayer.';
          });

          AppSnackBar.error(context, _errorMessage!);
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = AppMessages.fromException(
          e,
          'Impossible de vous connecter avec Google. Veuillez réessayer.',
        );
      });

      AppSnackBar.error(context, _errorMessage!);
    }
  }

  Future<void> _handleAppleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await AuthService.instance.loginWithApple();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        final isNewUser = result['is_new_user'] == true;
        if (isNewUser) {
          final user = result['user'] as UserModel?;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => ProfileSetupScreen(
                name: user?.name ?? '',
                email: user?.email ?? '',
              ),
            ),
          );
        } else {
          // Navigate to dashboard
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const DashboardScreen(),
            ),
          );
        }
      } else {
        // Only show error if it wasn't cancelled by user
        if (result['message'] != AppMessages.signInCancelled) {
          setState(() {
            _errorMessage = result['message'] ??
                'Impossible de vous connecter avec Apple. Veuillez réessayer.';
          });

          AppSnackBar.error(context, _errorMessage!);
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = AppMessages.fromException(
          e,
          'Impossible de vous connecter avec Apple. Veuillez réessayer.',
        );
      });

      AppSnackBar.error(context, _errorMessage!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.formBackground,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: SingleChildScrollView(
              padding: responsiveFormPadding(context, vertical: 16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    _buildHeader(),
                    const SizedBox(height: 48),
                    _buildLoginForm(),
                    const SizedBox(height: 16),
                    _buildForgotPassword(),
                    const SizedBox(height: 14),
                    _buildLoginButton(),
                    const SizedBox(height: 10),
                    _buildDivider(),
                    const SizedBox(height: 10),
                    _buildSocialLogin(),
                    const SizedBox(height: 20),
                    _buildSignUpSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 36),
          GestureDetector(
            onTap: () {
              _logoTapCount++;
              if (_logoTapCount >= 5) {
                FirebaseCrashlytics.instance.crash();
              }
            },
            child: SvgPicture.asset(
              'assets/images/logo.svg',
              width: 250,
            ),
          ),
          const SizedBox(height: 24),
          // Text(
          //   'Bienvenue',
          //   textAlign: TextAlign.center,
          //   style: AppTextStyles.h2.copyWith(
          //     fontWeight: FontWeight.w700,
          //   ),
          // ),
          const SizedBox(height: 8),
          Text(
            'Connectez-vous à votre compte pour continuer à jouer',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Column(
      children: [
        CustomTextField(
          label: 'Nom d\'utilisateur ou e-mail',
          hint: 'Entrez votre nom d\'utilisateur ou e-mail',
          controller: _usernameController,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: const Icon(
            Symbols.person_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return "Veuillez saisir votre nom d'utilisateur ou votre e-mail.";
            }
            if (value.trim().length < 3) {
              return "L'identifiant doit contenir au moins 3 caractères.";
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Mot de passe',
          hint: 'Entrez votre mot de passe',
          controller: _passwordController,
          obscureText: true,
          prefixIcon: const Icon(
            Symbols.lock_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez saisir votre mot de passe.';
            }
            if (value.length < AppConstants.minPasswordLength) {
              return 'Le mot de passe doit contenir au moins ${AppConstants.minPasswordLength} caractères.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildForgotPassword() {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const ForgotPasswordScreen(),
            ),
          );
        },
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          'Mot de passe oublié ?',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildLoginButton() {
    return CustomButton(
      text: 'Se connecter',
      type: ButtonType.primary,
      height: 54,
      leading: const Icon(
        Symbols.mail_rounded,
        color: AppColors.textOnPrimary,
        size: 22,
      ),
      onPressed: _handleLogin,
      isLoading: _isLoading,
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(
          child: Divider(
            color: Color(0xFFE5E7EB),
            thickness: 1,
            height: 1,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'ou avec',
            style: AppTextStyles.caption.copyWith(
              color: const Color(0xFF9CA3AF),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const Expanded(
          child: Divider(
            color: Color(0xFFE5E7EB),
            thickness: 1,
            height: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildSocialLogin() {
    return Column(
      children: [
        CustomButton(
          text: 'Continuer avec Google',
          type: ButtonType.social,
          height: 52,
          leading: SocialAuthIcons.google(size: 20),
          onPressed: _isLoading ? null : _handleGoogleLogin,
        ),
        if (!Platform.isAndroid) ...[
          const SizedBox(height: 12),
          CustomButton(
            text: 'Continuer avec Apple',
            type: ButtonType.social,
            height: 52,
            leading: SocialAuthIcons.apple(size: 20),
            onPressed: _isLoading ? null : _handleAppleLogin,
          ),
        ],
      ],
    );
  }

  Widget _buildSignUpSection() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Vous n\'avez pas de compte ? ',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          CustomButton(
            text: 'S\'inscrire',
            type: ButtonType.text,
            isExpanded: false,
            height: 32,
            foregroundColor: AppColors.textPrimary,
            textStyle: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            onPressed: _navigateToRegister,
          ),
        ],
      ),
    );
  }
}