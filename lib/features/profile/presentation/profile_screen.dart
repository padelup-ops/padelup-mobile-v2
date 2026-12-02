import '../../autobook/auto_screens.dart';
import '../../update/update_checker.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../shared/models/user_model.dart';
import '../../auth/presentation/login_screen.dart';
import '../../auth/presentation/level_assessment_screen.dart';
import '../../clubs/presentation/saved_clubs_screen.dart';
import 'friends_screen.dart';
import 'edit_profile_screen.dart';
import 'match_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
    });

    final result = await AuthService.instance.getProfile();
    if (result['success'] == true) {
      setState(() {
        _user = result['user'];
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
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
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppColors.textPrimary),
            onPressed: () {
              // Settings screen
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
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
            backgroundColor: AppColors.primaryBlue,
            backgroundImage: _user!.avatar != null && _user!.avatar!.isNotEmpty
                ? NetworkImage(_user!.avatar!)
                : null,
            child: _user!.avatar == null || _user!.avatar!.isEmpty
                ? Text(
                    firstLetter,
                    style: AppTextStyles.h2.copyWith(
                      color: AppColors.textOnPrimary,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            _user!.name,
            style: AppTextStyles.h4.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _user!.email,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Niveau ${_user!.skillLevel}/8',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    final stats = _user!.stats;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Statistiques',
            style: AppTextStyles.h6.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  'Matchs',
                  '${stats.matchesPlayed}',
                  Icons.sports_tennis,
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  'Gagnés',
                  '${stats.matchesWon}',
                  Icons.emoji_events,
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  'Taux de victoire',
                  '${stats.winRate.toInt()}%',
                  Icons.trending_up,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(
          icon,
          color: AppColors.primaryBlue,
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: AppTextStyles.h6.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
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
          icon: Icons.assessment_outlined,
          title: 'Refaire l\'évaluation de niveau',
          onTap: () async {
            // Navigate to level assessment screen
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const LevelAssessmentScreen(isFromProfile: true),
              ),
            );

            // Reload profile if new level was set
            if (result != null && mounted) {
              _loadProfile();
            }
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
          icon: Icons.notifications_outlined,
          title: 'Notifications',
          onTap: () {
            // Navigate to notifications settings
          },
        ),
        _buildMenuItem(
          icon: Icons.help_outline,
          title: 'Aide et support',
          onTap: () {
            // Navigate to help
          },
        ),
        _buildMenuItem(
          icon: Icons.system_update,
          title: 'Vérifier les mises à jour',
          onTap: () => checkForUpdateManually(context),
        ),
        _buildMenuItem(
          icon: Icons.info_outline,
          title: 'À propos',
          onTap: () {
            // Navigate to about
          },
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
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: AppColors.textSecondary,
                  size: 22,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: AppColors.textTertiary,
                  size: 16,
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