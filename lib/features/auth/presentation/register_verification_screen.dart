import 'package:flutter/material.dart';
import 'dart:async';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';
import 'profile_setup_screen.dart';

class RegisterVerificationScreen extends StatefulWidget {
  final String email;
  final String username;

  const RegisterVerificationScreen({
    super.key,
    required this.email,
    required this.username,
  });

  @override
  State<RegisterVerificationScreen> createState() => _RegisterVerificationScreenState();
}

class _RegisterVerificationScreenState extends State<RegisterVerificationScreen>
    with SingleTickerProviderStateMixin {
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isResending = false;
  
  // Timer for code resend cooldown
  Timer? _cooldownTimer;
  int _cooldownSeconds = 60;
  bool _canResend = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _startCooldown();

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
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _cooldownTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    setState(() {
      _cooldownSeconds = 60;
      _canResend = false;
    });
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSeconds > 1) {
        setState(() {
          _cooldownSeconds--;
        });
      } else {
        setState(() {
          _canResend = true;
        });
        timer.cancel();
      }
    });
  }

  Future<void> _handleVerify() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final result = await AuthService.instance.verifyRegisterCode(
        email: widget.email,
        code: _codeController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        AppSnackBar.success(
          context,
          'Votre compte est activé. Bienvenue sur PadelUp !',
        );

        // Code verification succeeded and token is stored in StorageService.
        // Navigate to profile setup screen.
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ProfileSetupScreen(
              name: widget.username,
              email: widget.email,
            ),
          ),
        );
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              'Ce code est invalide ou a expiré. Vérifiez-le ou demandez-en un nouveau.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      AppSnackBar.error(
        context,
        AppMessages.fromException(
          e,
          'Impossible de vérifier le code. Veuillez réessayer.',
        ),
      );
    }
  }

  Future<void> _handleResend() async {
    if (!_canResend || _isResending) return;

    setState(() {
      _isResending = true;
    });

    try {
      final result = await AuthService.instance.resendRegisterCode(
        email: widget.email,
      );

      if (!mounted) return;

      setState(() {
        _isResending = false;
      });

      if (result['success'] == true) {
        AppSnackBar.success(
          context,
          result['message'] ?? 'Nouveau code envoyé. Vérifiez votre boîte mail.',
        );
        _startCooldown();
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'envoyer un nouveau code. Veuillez réessayer.",
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
      });
      AppSnackBar.error(
        context,
        AppMessages.fromException(
          e,
          "Impossible d'envoyer un nouveau code. Veuillez réessayer.",
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios,
              color: AppColors.textPrimary,
            ),
            onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        'Vérifiez votre e-mail',
                        style: AppTextStyles.h2.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Un code de confirmation à 6 chiffres a été envoyé à l\'adresse ${widget.email}. Veuillez le copier et le coller ci-dessous.',
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 40),
                      CustomTextField(
                        label: 'Code de confirmation',
                        hint: 'Entrez le code à 6 chiffres',
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        prefixIcon: const Icon(
                          Icons.lock_clock_outlined,
                          color: AppColors.textTertiary,
                          size: 20,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Veuillez saisir le code de confirmation.';
                          }
                          if (value.trim().length != 6) {
                            return 'Le code doit contenir 6 chiffres.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 40),
                      CustomButton(
                        text: 'Confirmer',
                        type: ButtonType.primary,
                        height: 52,
                        onPressed: _handleVerify,
                        isLoading: _isLoading,
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: _canResend
                            ? TextButton(
                                onPressed: _isResending ? null : _handleResend,
                                child: Text(
                                  'Renvoyer le code',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.primaryBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : Text(
                                'Renvoyer le code dans $_cooldownSeconds s',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
