import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/auth_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/utils/responsive.dart';
import '../../../shared/widgets/app_snackbar.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _codeSent = false;
  String? _errorMessage;
  bool _limitReached = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRequestReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      AppSnackBar.error(context, 'Veuillez saisir votre adresse e-mail.');
      return;
    }

    // Client-side rate check
    final localAttempts = await StorageService.getPasswordResetAttempts(email);
    if (!mounted) return;
    if (localAttempts >= StorageService.maxPasswordResetAttempts) {
      const msg = 'Vous avez atteint la limite de 3 demandes de réinitialisation par jour. Veuillez réessayer demain.';
      setState(() {
        _errorMessage = msg;
        _limitReached = true;
      });
      AppSnackBar.error(context, msg);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await AuthService.instance.requestPasswordReset(email);

    setState(() {
      _isLoading = false;
    });

    if (mounted) {
      if (result['success'] == true) {
        await StorageService.recordPasswordResetAttempt(email);
        if (!mounted) return;
        setState(() {
          _codeSent = true;
          _limitReached = false;
          _errorMessage = null;
        });
        AppSnackBar.success(
          context,
          result['message'] ?? 'Code envoyé. Vérifiez votre boîte mail.',
        );
      } else {
        final isLimit = result['attempts_exceeded'] == true ||
            (result['message']?.toString().toLowerCase().contains('maximum') ?? false);
        if (isLimit) {
          await StorageService.markPasswordResetExceeded(email);
        }
        if (!mounted) return;
        final msg = result['message'] ??
            "Impossible d'envoyer le code. Veuillez réessayer.";
        setState(() {
          _errorMessage = msg;
          _limitReached = isLimit;
        });
        AppSnackBar.error(context, msg);
      }
    }
  }

  Future<void> _handleConfirmReset() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final result = await AuthService.instance.confirmPasswordReset(
      email: _emailController.text.trim(),
      code: _codeController.text.trim(),
      newPassword: _passwordController.text,
    );

    setState(() {
      _isLoading = false;
    });

    if (mounted) {
      if (result['success'] == true) {
        AppSnackBar.success(
          context,
          result['message'] ??
              'Mot de passe modifié. Vous pouvez maintenant vous connecter.',
        );
        Navigator.of(context).pop(); // Go back to login screen
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              'Ce code est invalide ou a expiré. Vérifiez-le ou demandez-en un nouveau.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          _codeSent ? 'Confirmer' : 'Mot de passe oublié',
          style: AppTextStyles.h5,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () {
            if (_codeSent) {
              setState(() {
                _codeSent = false;
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: responsiveFormPadding(context),
          child: AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            crossFadeState: _codeSent
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: _buildRequestStep(),
            secondChild: _buildConfirmStep(),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          'Réinitialisation du mot de passe',
          style: AppTextStyles.h3.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Saisissez votre adresse e-mail pour recevoir un code de vérification.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        if (_limitReached || _errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage ?? 'Vous avez atteint la limite de 3 demandes de réinitialisation par jour.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        CustomTextField(
          label: 'Adresse e-mail',
          hint: 'Ex: jean.dupont@gmail.com',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: const Icon(Icons.email_outlined, color: AppColors.textTertiary),
          onChanged: (val) {
            if (_limitReached) {
              setState(() {
                _limitReached = false;
                _errorMessage = null;
              });
            }
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Limite de sécurité : maximum 3 e-mails de réinitialisation par jour.',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textTertiary,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 24),
        CustomButton(
          text: 'Envoyer le code',
          type: ButtonType.primary,
          height: 52,
          isLoading: _isLoading,
          onPressed: _limitReached ? null : _handleRequestReset,
        ),
      ],
    );
  }

  Widget _buildConfirmStep() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'Créer un nouveau mot de passe',
            style: AppTextStyles.h3.copyWith(
              fontWeight: FontWeight.w700,
          ),
          ),
          const SizedBox(height: 12),
          Text(
            'Un code de réinitialisation a été envoyé à ${_emailController.text}. Saisissez-le ci-dessous avec votre nouveau mot de passe.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 32),
          CustomTextField(
            label: 'Code de vérification',
            hint: 'Saisissez le code',
            controller: _codeController,
            keyboardType: TextInputType.number,
            prefixIcon: const Icon(Icons.lock_clock_outlined, color: AppColors.textTertiary),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Veuillez saisir le code reçu par e-mail.';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomTextField(
            label: 'Nouveau mot de passe',
            hint: 'Au moins 6 caractères',
            controller: _passwordController,
            obscureText: true,
            prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textTertiary),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez saisir un mot de passe.';
              }
              if (value.length < 6) {
                return 'Le mot de passe doit contenir au moins 6 caractères.';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomTextField(
            label: 'Confirmer le mot de passe',
            hint: 'Ressaisissez le mot de passe',
            controller: _confirmPasswordController,
            obscureText: true,
            prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textTertiary),
            validator: (value) {
              if (value != _passwordController.text) {
                return 'Les mots de passe ne correspondent pas.';
              }
              return null;
            },
          ),
          const SizedBox(height: 32),
          CustomButton(
            text: 'Mettre à jour le mot de passe',
            type: ButtonType.primary,
            height: 52,
            isLoading: _isLoading,
            onPressed: _handleConfirmReset,
          ),
        ],
      ),
    );
  }
}
