import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import 'profile_setup_screen.dart';
import 'register_verification_screen.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/widgets/social_auth_icons.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../../shared/utils/responsive.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _agreedToTerms = false;
  String? _errorMessage;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late TapGestureRecognizer _termsRecognizer;
  late TapGestureRecognizer _privacyRecognizer;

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

    _termsRecognizer = TapGestureRecognizer()..onTap = _showTermsModal;
    _privacyRecognizer = TapGestureRecognizer()..onTap = _showPrivacyModal;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _animationController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreedToTerms) {
      AppSnackBar.error(
        context,
        'Veuillez accepter les Conditions Générales pour créer votre compte.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await AuthService.instance.register(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        password2: _confirmPasswordController.text,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (result['success'] == true) {
        if (result['verification_required'] == true) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => RegisterVerificationScreen(
                email: _emailController.text.trim(),
                username: _usernameController.text.trim(),
              ),
            ),
          );
        } else {
          // Navigate to profile setup with username and email
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => ProfileSetupScreen(
                name: _usernameController.text,
                email: _emailController.text,
              ),
            ),
          );
        }
      } else {
        setState(() {
          _errorMessage = result['message'] ??
              'Impossible de créer votre compte. Veuillez réessayer.';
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
          'Impossible de créer votre compte. Veuillez réessayer.',
        );
      });

      AppSnackBar.error(context, _errorMessage!);
    }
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
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const DashboardScreen(),
            ),
          );
        }
      } else {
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
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const DashboardScreen(),
            ),
          );
        }
      } else {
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
    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        backgroundColor: AppColors.formBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: _isLoading
              ? const SizedBox.shrink()
              : IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios,
                    color: AppColors.textPrimary,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
        ),
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: SingleChildScrollView(
                padding: responsiveFormPadding(context),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 32),
                      _buildRegistrationForm(),
                      const SizedBox(height: 16),
                      _buildTermsCheckbox(),
                      const SizedBox(height: 28),
                      _buildRegisterButton(),
                      const SizedBox(height: 20),
                      _buildDivider(),
                      const SizedBox(height: 20),
                      _buildSocialRegister(),
                      const SizedBox(height: 24),
                      _buildSignInSection(),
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

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Créer un compte',
          style: AppTextStyles.h2.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Rejoignez la communauté padel et commencez à jouer',
          style: AppTextStyles.bodyLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildRegistrationForm() {
    return Column(
      children: [
        CustomTextField(
          label: 'Nom d\'utilisateur',
          hint: 'Choisissez un nom d\'utilisateur unique',
          controller: _usernameController,
          keyboardType: TextInputType.text,
          prefixIcon: const Icon(
            Symbols.person_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return "Veuillez choisir un nom d'utilisateur.";
            }
            if (value.length < 3) {
              return "Le nom d'utilisateur doit contenir au moins 3 caractères.";
            }
            // Validate username format (alphanumeric and underscore only)
            if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
              return "Le nom d'utilisateur ne peut contenir que des lettres, des chiffres et des tirets bas (_).";
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Email',
          hint: 'Entrez votre adresse email',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          prefixIcon: const Icon(
            Symbols.mail_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez saisir votre adresse e-mail.';
            }
            if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
              return 'Veuillez saisir une adresse e-mail valide.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Mot de passe',
          hint: 'Créez un mot de passe fort',
          controller: _passwordController,
          obscureText: true,
          prefixIcon: const Icon(
            Symbols.lock_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez choisir un mot de passe.';
            }
            if (value.length < AppConstants.minPasswordLength) {
              return 'Le mot de passe doit contenir au moins ${AppConstants.minPasswordLength} caractères.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Confirmer le mot de passe',
          hint: 'Confirmez votre mot de passe',
          controller: _confirmPasswordController,
          obscureText: true,
          prefixIcon: const Icon(
            Symbols.lock_rounded,
            color: AppColors.textTertiary,
            size: 22,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez confirmer votre mot de passe.';
            }
            if (value != _passwordController.text) {
              return 'Les mots de passe ne correspondent pas.';
            }
            return null;
          },
        ),
      ],
    );
  }

  void _showTermsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildLegalModal(
        title: 'Conditions Générales d\'Utilisation',
        content: '''
Bienvenue sur PadelUp ! Les présentes Conditions Générales d'Utilisation régissent votre utilisation de notre application mobile de réservation de terrains de padel et de mise en relation de joueurs.

1. ACCEPTATION DES CONDITIONS
En créant un compte sur PadelUp, vous acceptez sans réserve les présentes conditions. Si vous ne les acceptez pas, veuillez ne pas utiliser l'application.

2. INSCRIPTION ET COMPTE
Pour accéder aux fonctionnalités de PadelUp, vous devez créer un compte en fournissant des informations exactes et complètes. Vous êtes responsable du maintien de la confidentialité de vos identifiants.

3. RÉSERVATIONS ET ANNULATIONS
PadelUp facilite la mise en relation avec des clubs partenaires et la création de matchs. Chaque réservation effectuée est soumise aux règles de réservation et d'annulation spécifiques du club hôte concerné.

4. CHARTE DE BONNE CONDUITE
PadelUp encourage la convivialité et le respect mutuel. Les joueurs s'engagent à faire preuve de fair-play sur le terrain et de respect dans tous les échanges au sein de la communauté. Tout comportement inapproprié ou abusif pourra entraîner la suspension immédiate du compte.

5. RESPONSABILITÉ
PadelUp s'efforce de fournir un service de qualité mais ne saurait être tenu responsable des désaccords entre joueurs, des blessures survenues lors d'un match ou des dysfonctionnements imputables aux clubs hôtes.
''',
      ),
    );
  }

  void _showPrivacyModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildLegalModal(
        title: 'Politique de Confidentialité',
        content: '''
Chez PadelUp, la protection de vos données personnelles est notre priorité absolue. Cette politique détaille comment nous collectons, utilisons et protégeons vos informations.

1. COLLECTE DES DONNÉES
Nous collectons les données strictement nécessaires au bon fonctionnement de l'application :
• Informations de profil : Nom d'utilisateur, adresse e-mail, niveau de jeu, photo de profil.
• Données de géolocalisation : Nécessaires uniquement pour vous proposer les clubs et les matchs de padel les plus proches de vous.

2. UTILISATION DES DONNÉES
Vos données personnelles sont utilisées exclusivement pour :
• Gérer votre profil et vos réservations de terrains.
• Faciliter la mise en relation avec d'autres joueurs à proximité.
• Améliorer l'ergonomie et la qualité technique de PadelUp.

3. PARTAGE DES DONNÉES
PadelUp ne vend, ne loue et ne partage jamais vos données personnelles avec des tiers à des fins publicitaires. Vos informations de profil de joueur (comme votre prénom et votre niveau) ne sont visibles que par les autres utilisateurs de la plateforme dans le but de créer des matchs.

4. SÉCURITÉ
Nous mettons en œuvre des mesures de sécurité rigoureuses pour protéger vos données contre tout accès non autorisé, altération ou perte.

5. VOS DROITS (RGPD)
Conformément à la réglementation en vigueur, vous disposez d'un droit d'accès, de rectification et de suppression totale de vos données. Vous pouvez exercer ce droit directement depuis les paramètres de votre compte ou en nous contactant.
''',
      ),
    );
  }

  Widget _buildLegalModal({required String title, required String content}) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Pull Handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.h4.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Scrollable Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      content,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.textPrimary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      text: 'J\'ai lu et compris',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTermsCheckbox() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _agreedToTerms,
          onChanged: (value) {
            setState(() {
              _agreedToTerms = value ?? false;
            });
          },
          activeColor: AppColors.primaryBlue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: RichText(
              text: TextSpan(
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                children: [
                  const TextSpan(text: 'J\'accepte les '),
                  TextSpan(
                    text: 'Conditions Générales',
                    recognizer: _termsRecognizer,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(text: ' et la '),
                  TextSpan(
                    text: 'Politique de Confidentialité',
                    recognizer: _privacyRecognizer,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterButton() {
    return CustomButton(
      text: 'Créer un compte',
      type: ButtonType.primary,
      height: 54,
      leading: const Icon(
        Symbols.mail_rounded,
        color: AppColors.textOnPrimary,
        size: 22,
      ),
      onPressed: _handleRegister,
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

  Widget _buildSocialRegister() {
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

  Widget _buildSignInSection() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Vous avez déjà un compte ? ',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          CustomButton(
            text: 'Se connecter',
            type: ButtonType.text,
            isExpanded: false,
            height: 32,
            foregroundColor: AppColors.textPrimary,
            textStyle: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}