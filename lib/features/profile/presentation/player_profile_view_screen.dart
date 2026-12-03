import 'package:flutter/material.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/models/friend_request_model.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/constants/tier_constants.dart';
import '../../../core/services/http_service.dart';
import '../../../core/config/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/friend_service.dart';
import '../../../shared/widgets/app_snackbar.dart';

class PlayerProfileViewScreen extends StatefulWidget {
  final String userId;

  const PlayerProfileViewScreen({super.key, required this.userId});

  @override
  State<PlayerProfileViewScreen> createState() =>
      _PlayerProfileViewScreenState();
}

class _PlayerProfileViewScreenState extends State<PlayerProfileViewScreen> {
  UserModel? _user;
  bool _isLoading = true;
  String? _error;

  // Friend request state
  bool _isFriend = false;
  bool _hasPendingRequest = false;
  bool _isOwnProfile = false;
  int? _pendingRequestId;
  bool _requestSentByMe = false;
  bool _isProcessingFriendAction = false;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await HttpService.get(
        '${ApiConfig.publicProfile}${widget.userId}/',
        requireAuth: true,
      );

      print('=== PUBLIC PROFILE RESPONSE ===');
      print('User data: ${response['user']}');
      print('Profile data: ${response['profile']}');
      print('Stats data: ${response['stats']}');
      print('==============================');

      if (response.containsKey('error')) {
        setState(() {
          _error = response['error'];
          _isLoading = false;
        });
        return;
      }

      // Merge user, profile, and stats data for proper parsing
      final userData = Map<String, dynamic>.from(response['user'] ?? response);

      // Add profile data
      if (response.containsKey('profile') && response['profile'] != null) {
        userData['profile'] = response['profile'];
      }

      // Add stats data
      if (response.containsKey('stats') && response['stats'] != null) {
        userData['stats'] = response['stats'];
      }

      final user = UserModel.fromJson(userData);

      print('=== PARSED USER STATS ===');
      print('Matches played: ${user.stats.matchesPlayed}');
      print('Win rate: ${user.stats.winRate}');
      print('Skill level: ${user.skillLevel}');
      print('========================');

      setState(() {
        _user = user;
        _isFriend = response['is_friend'] ?? false;
        _isOwnProfile = response['is_own_profile'] ?? false;

        // Check for pending friend request
        if (response['friend_request'] != null) {
          final friendRequest = FriendRequest.fromJson(response['friend_request']);
          _hasPendingRequest = friendRequest.isPending;
          _pendingRequestId = friendRequest.id;
          _requestSentByMe = friendRequest.senderId.toString() != widget.userId;
        }

        _isLoading = false;
      });
    } catch (e) {
      print('Error loading user profile: $e');
      setState(() {
        _error = AppMessages.fromException(
          e,
          "Nous n'avons pas pu récupérer les informations de ce joueur. Veuillez réessayer.",
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _sendFriendRequest() async {
    setState(() => _isProcessingFriendAction = true);

    final result = await FriendService.instance.sendFriendRequest(
      receiverId: int.parse(widget.userId),
    );

    setState(() => _isProcessingFriendAction = false);

    if (mounted) {
      if (result['success']) {
        setState(() {
          _hasPendingRequest = true;
          _requestSentByMe = true;
          _pendingRequestId = result['friend_request']?.id;
        });
        AppSnackBar.success(
          context,
          result['message'] ?? "Demande d'ami envoyée.",
        );
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'envoyer la demande d'ami. Veuillez réessayer.",
        );
      }
    }
  }

  Future<void> _acceptFriendRequest() async {
    if (_pendingRequestId == null) return;

    setState(() => _isProcessingFriendAction = true);

    final result = await FriendService.instance.acceptFriendRequest(_pendingRequestId!);

    setState(() => _isProcessingFriendAction = false);

    if (mounted) {
      if (result['success']) {
        setState(() {
          _isFriend = true;
          _hasPendingRequest = false;
          _pendingRequestId = null;
        });
        AppSnackBar.success(
          context,
          result['message'] ?? "Demande d'ami acceptée.",
        );
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'accepter cette demande d'ami. Veuillez réessayer.",
        );
      }
    }
  }

  Future<void> _removeFriend() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Retirer l\'ami ?'),
        content: const Text('Êtes-vous sûr de vouloir retirer cet ami ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessingFriendAction = true);

    final result = await FriendService.instance.removeFriend(int.parse(widget.userId));

    setState(() => _isProcessingFriendAction = false);

    if (mounted) {
      if (result['success']) {
        setState(() {
          _isFriend = false;
        });
        AppSnackBar.success(
          context,
          result['message'] ?? 'Ce joueur ne fait plus partie de vos amis.',
        );
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              'Impossible de retirer ce joueur de vos amis. Veuillez réessayer.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Profil du joueur', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            )
          : _error != null
          ? _buildErrorState()
          : _user == null
          ? _buildNotFoundState()
          : _buildProfileContent(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                color: AppColors.error,
                size: 48,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Impossible de charger le profil',
              style: AppTextStyles.h5,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadUserProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.textOnPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text('Réessayer', style: AppTextStyles.buttonMedium),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotFoundState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.textTertiary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_off_outlined,
                color: AppColors.textTertiary,
                size: 48,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Utilisateur introuvable',
              style: AppTextStyles.h5,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Ce profil de joueur n\'est pas disponible',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent() {
    final user = _user!;
    final createdTier = TierConstants.getTierInfo(user.skillLevel, user.evaluationType);
    final communityTier = user.publicSkillLevel != null
        ? TierConstants.getTierFromRating(user.publicSkillLevel!, user.evaluationType)
        : null;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with avatar and basic info
          _buildHeader(user, createdTier, communityTier),

          const SizedBox(height: 24),

          // Bio section
          if (user.bio != null && user.bio!.isNotEmpty) _buildBioSection(user),

          // Skill levels section
          _buildSkillLevelsSection(user, createdTier, communityTier),

          // Statistics section
          _buildStatisticsSection(user),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildHeader(
    UserModel user,
    TierInfo createdTier,
    TierInfo? communityTier,
  ) {
    final displayTier = communityTier ?? createdTier;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 0),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Avatar with tier border
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  displayTier.color,
                  displayTier.color.withValues(alpha: 0.6),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surface,
              ),
              child: CircleAvatar(
                radius: 48,
                backgroundColor: displayTier.color.withValues(alpha: 0.1),
                backgroundImage: user.avatar != null
                    ? NetworkImage(user.avatar!)
                    : null,
                child: user.avatar == null
                    ? Text(
                        user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                        style: AppTextStyles.h2.copyWith(
                          color: displayTier.color,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Name
          Text(
            user.name,
            style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 8),

          // Location
          if (user.location.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.location_on,
                  color: AppColors.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  user.location,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),

          const SizedBox(height: 16),

          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              // Level Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: displayTier.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: displayTier.color.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  'Niveau ${user.skillLevel}/${user.maxScale}',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: displayTier.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              // Handedness Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: (user.rightHanded ? AppColors.primaryBlue : AppColors.secondary).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (user.rightHanded ? AppColors.primaryBlue : AppColors.secondary).withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sports_tennis_outlined,
                      color: user.rightHanded ? AppColors.primaryBlue : AppColors.secondary,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      user.rightHanded ? 'À droite' : 'À gauche',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: user.rightHanded ? AppColors.primaryBlue : AppColors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // Verified Badge
              if (user.isVerified)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primaryBlue.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified,
                        color: AppColors.primaryBlue,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Joueur vérifié',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          // Friend button
          if (!_isOwnProfile) ...[
            const SizedBox(height: 16),
            _buildFriendButton(),
          ],
        ],
      ),
    );
  }

  Widget _buildFriendButton() {
    if (_isProcessingFriendAction) {
      return const SizedBox(
        height: 44,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primaryBlue,
            ),
          ),
        ),
      );
    }

    if (_isFriend) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _removeFriend,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.success,
            side: const BorderSide(color: AppColors.success),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.check_circle, size: 20),
          label: Text(
            'Amis',
            style: AppTextStyles.buttonMedium.copyWith(
              color: AppColors.success,
            ),
          ),
        ),
      );
    }

    if (_hasPendingRequest) {
      if (_requestSentByMe) {
        // User sent the request, show "Request Sent"
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.schedule, size: 20),
            label: Text(
              'Demande envoyée',
              style: AppTextStyles.buttonMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        );
      } else {
        // User received the request, show "Accept Request"
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _acceptFriendRequest,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.textOnPrimary,
              padding: const EdgeInsets.symmetric(vertical: 12),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.person_add, size: 20),
            label: Text(
              'Accepter la demande',
              style: AppTextStyles.buttonMedium,
            ),
          ),
        );
      }
    }

    // No friendship or pending request, show "Add Friend"
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _sendFriendRequest,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: AppColors.textOnPrimary,
          padding: const EdgeInsets.symmetric(vertical: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.person_add, size: 20),
        label: Text(
          'Ajouter un ami',
          style: AppTextStyles.buttonMedium,
        ),
      ),
    );
  }

  Widget _buildBioSection(UserModel user) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24.0),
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
            'À propos',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Text(
            user.bio!,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillLevelsSection(
    UserModel user,
    TierInfo createdTier,
    TierInfo? communityTier,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Niveaux de compétence',
            style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),

          // Self-selected level
          _buildLevelCard(
            title: 'Niveau auto-sélectionné',
            level: user.skillLevel,
            tierInfo: createdTier,
            description: 'Choisi lors de la création du compte',
          ),

          const SizedBox(height: 12),

          // Community rating
          if (communityTier != null && user.totalSkillRatings > 0)
            _buildLevelCard(
              title: 'Évaluation communautaire',
              level: user.publicSkillLevel!.toDouble(),
              tierInfo: communityTier,
              description:
                  'Basé sur ${user.totalSkillRatings} évaluation${user.totalSkillRatings > 1 ? "s" : ""}',
              showAverage: true,
            )
          else
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.cardBorder, width: 1.2),
                boxShadow: AppShadows.cardShadow,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.textTertiary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.info_outline,
                      color: AppColors.textTertiary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pas encore d\'évaluation communautaire',
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ce joueur n\'a pas encore été évalué',
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLevelCard({
    required String title,
    required num level,
    required TierInfo tierInfo,
    required String description,
    bool showAverage = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tierInfo.color.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: tierInfo.color.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(description, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: tierInfo.color,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: tierInfo.color.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  showAverage ? level.toStringAsFixed(1) : level.toString(),
                  style: AppTextStyles.h4.copyWith(
                    color: AppColors.textOnPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tierInfo.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: tierInfo.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(tierInfo.icon, color: tierInfo.color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tierInfo.displayName,
                        style: AppTextStyles.labelLarge.copyWith(
                          color: tierInfo.color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tierInfo.description,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: tierInfo.color.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsSection(UserModel user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(
            'Statistiques',
            style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),

          // Stats grid
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Matchs',
                  user.stats.matchesPlayed.toString(),
                  Icons.sports_tennis,
                  AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Victoires',
                  user.stats.matchesWon.toString(),
                  Icons.emoji_events,
                  AppColors.success,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Taux de victoire',
                  '${user.stats.winRate.toStringAsFixed(0)}%',
                  Icons.trending_up,
                  AppColors.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Heures',
                  '${user.stats.totalHours % 1 == 0 ? user.stats.totalHours.toInt() : user.stats.totalHours.toStringAsFixed(1)}h',
                  Icons.access_time,
                  AppColors.courtGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.black, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: AppTextStyles.h4.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
