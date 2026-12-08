import '../../../core/theme/app_appearance.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../shared/models/user_model.dart';
import '../../../core/constants/tier_constants.dart';
import '../../auth/presentation/login_screen.dart';
import '../../auth/presentation/level_assessment_screen.dart';
import '../../auth/presentation/handedness_selection_screen.dart';
import '../../clubs/presentation/saved_clubs_screen.dart';
import 'friends_screen.dart';
import 'edit_profile_screen.dart';
import 'match_history_screen.dart';
import 'about_screen.dart';
import 'support_screen.dart';
import 'change_password_screen.dart';
import '../../../services/match_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/quick_stats_card.dart';
import '../../../shared/utils/responsive.dart';
import '../../../core/config/api_config.dart';
import '../../autobook/auto_screens.dart';
import '../../update/update_checker.dart';
import '../../season/seasons.dart';
import '../../plus/padelup_plus.dart';
import '../../plus/plus_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _user;
  bool _isLoading = true;
  int _matchesPlayed = 0;
  int _matchesWon = 0;
  double _winRate = 0.0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final result = await AuthService.instance.getProfile();
      if (result['success'] == true) {
        final user = result['user'] as UserModel;
        final currentUserId = int.tryParse(user.id);

        // Fetch matches to calculate stats dynamically
        final allMatches = await MatchService.instance.getMyMatches();

        print('=== Profile Stats Debug ===');
        print('Found ${allMatches.length} total matches for user ID: $currentUserId');

        int completedCount = 0;
        int wonCount = 0;

        try {
          final allMatches = await MatchService.instance.getMyMatches();

          if (currentUserId != null) {
            for (final match in allMatches) {
              if (match.status == MatchStatus.completed) {
                completedCount++;
                if (match.winnerIds.contains(currentUserId)) {
                  wonCount++;
                }
              }
            }
          }
        } catch (e) {
          print('Error calculating match stats in profile: $e');
        }

        final computedWinRate = completedCount > 0 ? (wonCount / completedCount) * 100 : 0.0;

        final finalMatchesPlayed = completedCount > 0
            ? completedCount
            : user.stats.matchesPlayed;
        final finalMatchesWon = wonCount > 0
            ? wonCount
            : user.stats.matchesWon;
        final finalWinRate = (completedCount > 0 && wonCount > 0)
            ? computedWinRate
            : user.stats.winRate;

        if (mounted) {
          setState(() {
            _user = user;
            _matchesPlayed = finalMatchesPlayed;
            _matchesWon = finalMatchesWon;
            _winRate = finalWinRate;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    // Show confirmation dialog
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Déconnexion',
          style: AppTextStyles.h6.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir vous déconnecter ?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Annuler',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Déconnexion',
            type: ButtonType.destructive,
            isExpanded: false,
            height: 36,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Perform logout
      await AuthService.instance.logout();

      if (mounted) {
        // Navigate to login screen and remove all previous routes
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  void _handleChangePassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ChangePasswordScreen(),
      ),
    );
  }

  Future<void> _handleDeleteAccount() async {
    // Show confirmation dialog
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Supprimer le compte',
          style: AppTextStyles.h6.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.error,
          ),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer définitivement votre compte ? Cette action est irréversible et supprimera toutes vos données.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Annuler',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Supprimer',
            type: ButtonType.destructive,
            isExpanded: false,
            height: 36,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (shouldDelete == true && mounted) {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Perform account delete
      final result = await AuthService.instance.deleteAccount();

      if (mounted) {
        if (result['success'] == true) {
          AppSnackBar.success(
            context,
            result['message'] ?? 'Votre compte a été supprimé.',
          );
          // Navigate to login screen and remove all previous routes
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        } else {
          Navigator.of(context).pop(); // dismiss loading dialog
          AppSnackBar.error(
            context,
            result['message'] ??
                'Impossible de supprimer votre compte. Veuillez réessayer.',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Impossible de charger le profil',
              style: AppTextStyles.h6,
            ),
            const SizedBox(height: 16),
            CustomButton(
              text: 'Réessayer',
              isExpanded: false,
              onPressed: _loadProfile,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Profil', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.settings_outlined, color: AppColors.textPrimary),
            onSelected: (value) {
              if (value == 'logout') {
                _handleLogout();
              } else if (value == 'change_password') {
                _handleChangePassword();
              } else if (value == 'delete_account') {
                _handleDeleteAccount();
              }
            },
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.textPrimary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Déconnexion',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'change_password',
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, color: AppColors.textPrimary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Changer le mot de passe',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete_account',
                child: Row(
                  children: [
                    const Icon(Icons.delete_forever_outlined, color: AppColors.error, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Supprimer le compte',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: responsiveFormPadding(context, maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileHeader(),
                const SizedBox(height: 32),
                _buildStatsSection(),
                const SizedBox(height: 32),
                _buildMenuSection(),
                const SizedBox(height: 32),
                _buildLogoutButton(),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final firstLetter = _user!.name.isNotEmpty
        ? _user!.name[0].toUpperCase()
        : 'U';

    return Center(
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: AppColors.primary,
            backgroundImage: _user!.avatar != null && _user!.avatar!.isNotEmpty
                ? NetworkImage(_user!.avatar!)
                : null,
            child: _user!.avatar == null || _user!.avatar!.isEmpty
                ? Text(
                    firstLetter,
                    style: AppTextStyles.h2.copyWith(
                      color: AppColors.textOnPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            _user!.name,
            style: AppTextStyles.h4.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          if (_user!.isApplePrivateRelay)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.apple,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Email masqué (Apple ID)',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            )
          else
            Text(
              _user!.email,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Niveau ${_user!.skillLevel}/${_user!.maxScale} • ${TierConstants.getTierName(_user!.skillLevel, _user!.evaluationType)}',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textOnPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.inputFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _user!.rightHanded ? 'À droite' : 'À gauche',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    if (_user == null) {
      return const SizedBox.shrink();
    }

    final matchesPlayed = _matchesPlayed > 0
        ? _matchesPlayed
        : _user!.stats.matchesPlayed;
    final matchesWon = _matchesWon > 0
        ? _matchesWon
        : _user!.stats.matchesWon;
    final winRate = _winRate > 0.0
        ? _winRate
        : _user!.stats.winRate;

    return QuickStatsCard(
      matchesPlayed: matchesPlayed,
      matchesWon: matchesWon,
      winRate: winRate,
    );
  }

  Widget _buildMenuSection() {
    return Column(
      children: [
        _buildMenuItem(
          icon: Icons.people_outline,
          title: 'Amis',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const FriendsScreen(),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.person_outline,
          title: 'Modifier le profil',
          onTap: () async {
            // Navigate to edit profile
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const EditProfileScreen(),
              ),
            );

            // Reload profile if changes were saved
            if (result == true && mounted) {
              _loadProfile();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.sports_tennis_outlined,
          title: 'Côté de jeu de prédilection',
          onTap: () async {
            // Navigate to handedness selection screen
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const HandednessSelectionScreen(isFromProfile: true),
              ),
            );

            // Reload profile if changed
            if (result != null && mounted) {
              _loadProfile();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.assessment_outlined,
          title: 'Refaire l\'évaluation de niveau',
          onTap: () async {
            // Navigate to level assessment screen with current user values
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => LevelAssessmentScreen(
                  isFromProfile: true,
                  initialLevel: _user?.skillLevel,
                  initialEvaluationType: _user?.evaluationType,
                ),
              ),
            );

            // Reload profile if new level was set
            if (result != null && mounted) {
              _loadProfile();
            }
          },
        ),
        _buildMenuItem(
          icon: Icons.history,
          title: 'Historique des matchs',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const MatchHistoryScreen(),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.bookmark_outline,
          title: 'Clubs enregistrés',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const SavedClubsScreen(),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.bolt_outlined,
          title: 'Réservation auto',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AutoBookingScreen(),
              ),
            );
          },
        ),
        // PadelUp+ (réservation auto payante) : seulement là où l'abonnement est vendu (iPhone, serveur à jour).
        if (PadelUpPlus.instance.enforced)
          _buildMenuItem(
            icon: Icons.workspace_premium_outlined,
            title: 'PadelUp+',
            onTap: () => showPlusScreen(context),
          ),
        _buildMenuItem(
          icon: Icons.dark_mode_outlined,
          title: 'Apparence',
          onTap: () => showAppearancePicker(context),
        ),
        _buildMenuItem(
          icon: Icons.eco_outlined,
          title: 'Ambiance de saison',
          onTap: () => showSeasonPicker(context),
        ),
        // _buildMenuItem(
        //   icon: Icons.notifications_outlined,
        //   title: 'Notifications',
        //   onTap: () {
        //     // Navigate to notifications settings
        //   },
        // ),
        _buildMenuItem(
          icon: Icons.help_outline,
          title: 'Aide et support',
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const SupportScreen(),
              ),
            );
          },
        ),
        _buildMenuItem(
          icon: Icons.info_outline,
          title: 'À propos',
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const AboutScreen(),
              ),
            );
          },
        ),
        // App de test seulement : nouveau build sur TestFlight ?
        if (ApiConfig.isTest)
          _buildMenuItem(
            icon: Icons.system_update,
            title: 'Vérifier les mises à jour',
            onTap: () => checkForUpdateManually(context),
          ),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: AppColors.ink,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  Symbols.arrow_forward_ios_rounded,
                  color: AppColors.textTertiary,
                  size: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return CustomButton(
      text: 'Déconnexion',
      type: ButtonType.destructive,
      onPressed: _handleLogout,
    );
  }
}