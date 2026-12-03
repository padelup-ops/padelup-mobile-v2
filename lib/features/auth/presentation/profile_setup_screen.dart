import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';
import 'handedness_selection_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String name;
  final String email;

  const ProfileSetupScreen({
    super.key,
    required this.name,
    required this.email,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _bioController = TextEditingController();
  final _locationController = TextEditingController();
  String? _avatarPath;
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
    _bioController.dispose();
    _locationController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      setState(() {
        _avatarPath = image.path;
      });
    }
  }

  Future<void> _handleComplete() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authService = AuthService.instance;
      final result = await authService.setupProfile(
        bio: _bioController.text.trim().isEmpty ? null : _bioController.text.trim(),
        location: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
        avatarPath: _avatarPath,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          // Profile setup successful, navigate to handedness selection
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (context) => const HandednessSelectionScreen(isFromProfile: false),
            ),
            (route) => false,
          );
        } else {
          // Show error message
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible d'enregistrer votre profil. Veuillez réessayer.",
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
            "Impossible d'enregistrer votre profil. Veuillez réessayer.",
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
        title: Text(
          'Configurer le profil',
          style: AppTextStyles.h6,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 32),
                  _buildAvatarSection(),
                  const SizedBox(height: 32),
                  _buildProfileForm(),
                  const SizedBox(height: 40),
                  _buildCompleteButton(),
                  const SizedBox(height: 16),
                  _buildSkipButton(),
                ],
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
          'Complétez votre profil',
          style: AppTextStyles.h3.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Aidez les autres joueurs à mieux vous connaître',
          style: AppTextStyles.bodyLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarSection() {
    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: AppColors.divider,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primaryBlue,
                  width: 3,
                ),
                image: _avatarPath != null
                    ? DecorationImage(
                        image: FileImage(File(_avatarPath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: _avatarPath == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 32,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Ajouter une photo',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          CustomButton(
            text: 'Choisir une photo',
            type: ButtonType.outline,
            isExpanded: false,
            height: 40,
            onPressed: _pickImage,
          ),
        ],
      ),
    );
  }

  Widget _buildProfileForm() {
    return Column(
      children: [
        CustomTextField(
          label: 'Localisation',
          hint: 'Ville, Pays',
          controller: _locationController,
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.words,
          prefixIcon: const Icon(
            Icons.location_on_outlined,
            color: AppColors.textTertiary,
            size: 20,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez indiquer votre localisation.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Bio (Optionnel)',
          hint: 'Parlez-nous de vous et de votre style de jeu',
          controller: _bioController,
          maxLines: 3,
          maxLength: AppConstants.maxBioLength,
          showCounter: true,
          prefixIcon: const Padding(
            padding: EdgeInsets.only(bottom: 48),
            child: Icon(
              Icons.edit_outlined,
              color: AppColors.textTertiary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompleteButton() {
    return CustomButton(
      text: 'Compléter le profil',
      onPressed: _handleComplete,
      isLoading: _isLoading,
    );
  }

  Widget _buildSkipButton() {
    return CustomButton(
      text: 'Passer pour le moment',
      type: ButtonType.text,
      onPressed: () {
        // Skip profile setup and go directly to handedness selection
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => const HandednessSelectionScreen(isFromProfile: false),
          ),
          (route) => false,
        );
      },
    );
  }
}