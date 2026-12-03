import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/auth_service.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/utils/responsive.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _bioController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  UserModel? _user;
  File? _selectedImage;
  String? _selectedAvatarUrl;

  // DiceBear avatar styles
  final List<String> _avatarStyles = [
    'avataaars',
    'adventurer',
    'bottts',
    'fun-emoji',
    'lorelei',
    'micah',
    'miniavs',
    'open-peeps',
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);

    final result = await AuthService.instance.getProfile();
    if (result['success'] && result['user'] != null) {
      final user = result['user'] as UserModel;
      setState(() {
        _user = user;
        _nameController.text = user.name;
        _emailController.text = user.displayEmail;
        _bioController.text = user.bio ?? '';
        _selectedAvatarUrl = user.avatar;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
      if (mounted) {
        AppSnackBar.error(
          context,
          result['message'] ??
              'Impossible de charger votre profil. Veuillez réessayer.',
        );
      }
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final profileData = {
        'username': _nameController.text.trim(),
        'full_name': _nameController.text.trim(),
        'bio': _bioController.text.trim(),
      };

      // If there's a selected avatar URL (DiceBear), include it
      if (_selectedAvatarUrl != null && _selectedImage == null) {
        final encodedUrl = Uri.encodeFull(_selectedAvatarUrl!.trim());
        profileData['avatar_url'] = encodedUrl;
        profileData['external_avatar_url'] = encodedUrl;
      }

      final result = await AuthService.instance.updateProfile(
        profileData: profileData,
        avatarPath: _selectedImage?.path, // Pass the file path if an image was selected
      );

      setState(() => _isSaving = false);

      if (mounted) {
        if (result['success']) {
          AppSnackBar.success(context, result['message'] ?? 'Profil mis à jour !');
          Navigator.of(context).pop(true); // Return true to indicate success
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                'Impossible de mettre à jour votre profil. Veuillez réessayer.',
          );
        }
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            'Impossible de mettre à jour votre profil. Veuillez réessayer.',
          ),
        );
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          _selectedAvatarUrl = null; // Clear DiceBear avatar when custom image is selected
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible d'ouvrir votre galerie. Vérifiez l'accès à vos photos et réessayez.",
          ),
        );
      }
    }
  }

  Future<void> _takePhoto() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          _selectedAvatarUrl = null;
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible d'ouvrir l'appareil photo. Vérifiez l'accès à la caméra et réessayez.",
          ),
        );
      }
    }
  }

  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                'Choisir l\'avatar',
                style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
              ),
            ),

            // Options
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  // Upload photo
                  _buildAvatarOption(
                    icon: Icons.photo_library,
                    title: 'Télécharger une photo',
                    subtitle: 'Choisir dans la galerie',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage();
                    },
                  ),

                  const SizedBox(height: 12),

                  // Take photo
                  _buildAvatarOption(
                    icon: Icons.camera_alt,
                    title: 'Prendre une photo',
                    subtitle: 'Utiliser l\'appareil photo',
                    onTap: () {
                      Navigator.pop(context);
                      _takePhoto();
                    },
                  ),

                  const SizedBox(height: 20),

                  // Divider
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'OU CHOISIR UN AVATAR IA',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),

                  const SizedBox(height: 20),

                  ..._avatarStyles.map((style) {
                    final rawSeed = _nameController.text.trim().isNotEmpty
                        ? _nameController.text.trim()
                        : (_user?.name.isNotEmpty == true ? _user!.name : 'player');
                    final seed = Uri.encodeComponent(rawSeed);
                    final previewUrl =
                        'https://api.dicebear.com/7.x/$style/png?seed=$seed';
                    final isStyleActive = _selectedAvatarUrl != null &&
                        _selectedAvatarUrl!.contains('/$style/') &&
                        _selectedImage == null;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildAvatarStyleOption(
                        style: style,
                        avatarUrl: previewUrl,
                        isSelected: isStyleActive,
                        onTap: () {
                          Navigator.pop(context);
                          _showAvatarVariantsModal(style);
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAvatarVariantsModal(String style) {
    final styleName = style
        .replaceAll('-', ' ')
        .split(' ')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');

    final rawSeed = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (_user?.name.isNotEmpty == true ? _user!.name : 'player');

    final random = Random();

    List<String> seeds = [
      rawSeed,
      '${rawSeed}_alt1',
      '${rawSeed}_alt2',
      'Felix',
      'Luna',
      'Alex',
      'Sam',
      'Jordan',
      'Taylor',
      'Morgan',
      'Casey',
      'Riley',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary, size: 20),
                      onPressed: () {
                        Navigator.pop(context);
                        _showAvatarOptions();
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            styleName,
                            style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Choisissez votre avatar préféré',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setModalState(() {
                          final batchId = random.nextInt(99999);
                          seeds = List.generate(
                            12,
                            (index) => '${rawSeed}_${batchId}_$index',
                          );
                        });
                      },
                      icon: const Icon(Icons.shuffle, size: 18, color: AppColors.primaryBlue),
                      label: Text(
                        'Mélanger',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Grid of avatar variants
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: seeds.length,
                  itemBuilder: (context, index) {
                    final seed = Uri.encodeComponent(seeds[index]);
                    final avatarUrl =
                        'https://api.dicebear.com/7.x/$style/png?seed=$seed';
                    final isSelected = _selectedAvatarUrl == avatarUrl && _selectedImage == null;

                    return Material(
                      color: isSelected
                          ? AppColors.primaryBlue.withValues(alpha: 0.12)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedAvatarUrl = avatarUrl;
                            _selectedImage = null;
                          });
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primaryBlue
                                  : AppColors.border,
                              width: isSelected ? 2.5 : 1,
                            ),
                          ),
                          child: Stack(
                            children: [
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: ClipOval(
                                    child: Image.network(
                                      avatarUrl,
                                      fit: BoxFit.cover,
                                      width: 64,
                                      height: 64,
                                      loadingBuilder: (context, child, loadingProgress) {
                                        if (loadingProgress == null) return child;
                                        return const Center(
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.primaryBlue,
                                            ),
                                          ),
                                        );
                                      },
                                      errorBuilder: (context, error, stackTrace) {
                                        return const Icon(
                                          Icons.person,
                                          color: AppColors.textTertiary,
                                          size: 32,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: AppColors.primaryBlue,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primaryBlue, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    )),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                color: AppColors.textTertiary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarStyleOption({
    required String style,
    required String avatarUrl,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final styleName = style
        .replaceAll('-', ' ')
        .split(' ')
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');

    return Material(
      color: isSelected ? AppColors.primaryBlue.withValues(alpha: 0.08) : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primaryBlue : AppColors.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Preview
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.network(
                    avatarUrl,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.person, color: AppColors.textTertiary);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      styleName,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Voir les variations',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle,
                  color: AppColors.primaryBlue,
                  size: 20,
                )
              else
                const Icon(
                  Icons.arrow_forward_ios,
                  color: AppColors.textTertiary,
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text('Modifier le profil', style: AppTextStyles.h5),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryBlue),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Modifier le profil', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: responsiveFormPadding(context),
          children: [
            // Avatar section
            Center(
              child: GestureDetector(
                onTap: _showAvatarOptions,
                child: Stack(
                  children: [
                    // Avatar
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primaryBlue,
                          width: 3,
                        ),
                      ),
                      child: ClipOval(
                        child: _selectedImage != null
                            ? Image.file(
                                _selectedImage!,
                                fit: BoxFit.cover,
                                width: 120,
                                height: 120,
                              )
                            : (_selectedAvatarUrl != null && _selectedAvatarUrl!.isNotEmpty)
                                ? Image.network(
                                    _selectedAvatarUrl!,
                                    fit: BoxFit.cover,
                                    width: 120,
                                    height: 120,
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            value: loadingProgress.expectedTotalBytes != null
                                                ? loadingProgress.cumulativeBytesLoaded /
                                                    loadingProgress.expectedTotalBytes!
                                                : null,
                                            strokeWidth: 2,
                                            color: AppColors.primaryBlue,
                                          ),
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) {
                                      return _buildDefaultAvatar();
                                    },
                                  )
                                : _buildDefaultAvatar(),
                      ),
                    ),

                    // Edit button
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.background,
                            width: 3,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: AppColors.textOnPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            Center(
              child: TextButton(
                onPressed: _showAvatarOptions,
                child: Text(
                  'Changer l\'avatar',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Name field
            CustomTextField(
              controller: _nameController,
              label: 'Nom',
              hint: 'Entrez votre nom',
              prefixIcon: const Icon(Icons.person_outline, color: AppColors.textSecondary),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Veuillez saisir votre nom.';
                }
                if (value.trim().length < 2) {
                  return 'Le nom doit contenir au moins 2 caractères.';
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            // Email field (read-only)
            CustomTextField(
              controller: _emailController,
              label: 'Email',
              hint: 'Entrez votre email',
              helperText: (_user?.isApplePrivateRelay == true)
                  ? 'Compte Apple : votre adresse est masquée par Apple. Tous les emails de l\'application sont automatiquement transférés vers votre boîte de réception.'
                  : null,
              prefixIcon: Icon(
                (_user?.isApplePrivateRelay == true) ? Icons.apple : Icons.email_outlined,
                color: AppColors.textSecondary,
              ),
              keyboardType: TextInputType.emailAddress,
              enabled: false,
            ),

            const SizedBox(height: 16),

            // Bio field
            CustomTextField(
              controller: _bioController,
              label: 'Bio',
              hint: 'Parlez-nous de vous',
              prefixIcon: const Icon(Icons.info_outline, color: AppColors.textSecondary),
              maxLines: 4,
              maxLength: 500,
              showCounter: true,
            ),

            const SizedBox(height: 32),

            // Save button
            CustomButton(
              text: 'Enregistrer les modifications',
              onPressed: _isSaving ? null : _handleSave,
              isLoading: _isSaving,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    final firstLetter = _nameController.text.isNotEmpty
        ? _nameController.text[0].toUpperCase()
        : _user?.name.isNotEmpty == true
            ? _user!.name[0].toUpperCase()
            : 'U';

    return Container(
      color: AppColors.primaryBlue.withValues(alpha: 0.1),
      child: Center(
        child: Text(
          firstLetter,
          style: AppTextStyles.h1.copyWith(
            color: AppColors.primaryBlue,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
