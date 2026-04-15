import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/match_service.dart';
import '../../../services/auth_service.dart';
import '../../../shared/models/match_model.dart';
import 'create_match_screen.dart';
import 'match_detail_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<MatchModel> _createdMatches = [];
  List<MatchModel> _availableMatches = [];
  List<MatchModel> _joinedMatches = [];
  bool _isLoading = true;

  // Filter state
  int? _selectedMinLevel;
  int? _selectedMaxLevel;
  String? _selectedClub;
  bool _hasOpenSpotsOnly = false;
  List<String> _availableClubs = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadMatches();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadMatches() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Fetch matches from API in parallel
      final results = await Future.wait([
        MatchService.instance.getMyCreatedMatches(),
        MatchService.instance.getAvailableMatches(),
        MatchService.instance.getJoinedMatches(),
      ]);

      // Extract unique club names from all matches
      final allMatches = [...results[0], ...results[1], ...results[2]];
      final clubs = allMatches
          .map((m) => m.location.clubName)
          .toSet()
          .toList();
      clubs.sort();

      setState(() {
        _createdMatches = results[0];
        _availableMatches = results[1];
        _joinedMatches = results[2];
        _availableClubs = clubs;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading matches: $e');
      setState(() {
        _createdMatches = [];
        _availableMatches = [];
        _joinedMatches = [];
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Matchs', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              Icons.filter_list,
              color: _hasActiveFilters()
                  ? AppColors.primaryBlue
                  : AppColors.textSecondary,
            ),
            onPressed: _showFilterDialog,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryBlue,
          labelColor: AppColors.primaryBlue,
          unselectedLabelColor: AppColors.textSecondary,
          labelStyle: AppTextStyles.labelMedium.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: AppTextStyles.labelMedium,
          tabs: const [
            Tab(text: 'Mes matchs'),
            Tab(text: 'Disponible'),
            Tab(text: 'Rejoints'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildMatchList(
                  _createdMatches,
                  emptyText: 'Vous n\'avez pas encore créé de matchs',
                  isCreatedTab: true,
                ),
                _buildMatchList(
                  _applyFilters(_availableMatches),
                  emptyText: _hasActiveFilters()
                      ? 'Aucun match trouvé correspondant à vos filtres'
                      : 'Aucun match disponible à rejoindre',
                ),
                _buildMatchList(
                  _joinedMatches,
                  emptyText: 'Vous n\'avez pas encore rejoint de matchs',
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context)
              .push(
                MaterialPageRoute(
                  builder: (context) => const CreateMatchScreen(),
                ),
              )
              .then((_) => _loadMatches()); // Refresh matches after creating
        },
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.textOnPrimary,
        icon: const Icon(Icons.add),
        label: Text('Créer un match', style: AppTextStyles.buttonMedium),
      ),
    );
  }

  Widget _buildMatchList(
    List<MatchModel> matches, {
    required String emptyText,
    bool isCreatedTab = false,
  }) {
    if (matches.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadMatches,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height - 200,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sports_tennis, size: 64, color: AppColors.textTertiary),
                  const SizedBox(height: 16),
                  Text(
                    emptyText,
                    style: AppTextStyles.h6.copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (isCreatedTab) ...[
                    CustomButton(
                      text: 'Créez votre premier match',
                      isExpanded: false,
                      onPressed: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (context) => const CreateMatchScreen(),
                              ),
                            )
                            .then((_) => _loadMatches());
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadMatches,
      child: ListView.builder(
        padding: const EdgeInsets.all(24.0),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: matches.length,
        itemBuilder: (context, index) {
          return _buildMatchCard(matches[index], isCreatedTab: isCreatedTab);
        },
      ),
    );
  }

  Widget _buildMatchCard(MatchModel match, {bool isCreatedTab = false}) {
    final currentUserId = AuthService.instance.currentUser?.id ?? '';
    final isMyMatch = match.organizerId == currentUserId;
    final isJoined = match.players.any((p) => p.userId == currentUserId);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _navigateToMatchDetail(match),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _getMatchTypeColor(
                          match.type,
                        ).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        match.type.name.toUpperCase(),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: _getMatchTypeColor(match.type),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (isMyMatch)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'ORGANISATEUR',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    if (!isMyMatch && isJoined)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'REJOINT',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  match.title,
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 16,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        match.location.clubName,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildInfoChip(
                      Icons.schedule,
                      '${match.dateTime.day}/${match.dateTime.month} à ${match.dateTime.hour}:${match.dateTime.minute.toString().padLeft(2, '0')}',
                    ),
                    const SizedBox(width: 8),
                    _buildInfoChip(
                      Icons.people,
                      '${match.players.where((p) => p.status == PlayerStatus.confirmed).length}/${match.maxPlayers}',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Niveau ${match.minSkillLevel}-${match.maxSkillLevel}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '€${match.pricePerPlayer.toStringAsFixed(2)}',
                      style: AppTextStyles.h6.copyWith(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      ' par joueur',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (match.description != null &&
                    match.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    match.description!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildPlayerAvatars(match.players)),
                    const SizedBox(width: 12),
                    _buildActionButton(match, isCreatedTab: isCreatedTab),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textTertiary),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerAvatars(List<PlayerSlot> players) {
    final confirmedPlayers = players
        .where((p) => p.status == PlayerStatus.confirmed)
        .take(3)
        .toList();
    final confirmedCount = players
        .where((p) => p.status == PlayerStatus.confirmed)
        .length;

    print('=== MATCHES SCREEN DISPLAY DEBUG ===');
    print('Total confirmed players: $confirmedCount');
    for (var player in confirmedPlayers) {
      print('Player: ${player.userName}, Avatar: ${player.userAvatar}');
    }
    print('===================================');

    return Row(
      children: [
        SizedBox(
          width: confirmedPlayers.isEmpty
              ? 32
              : (confirmedPlayers.length - 1) * 20.0 + 32,
          height: 32,
          child: Stack(
            children: confirmedPlayers.asMap().entries.map((entry) {
              final index = entry.key;
              final player = entry.value;

              print('=== RENDERING PLAYER AVATAR ===');
              print('Player: ${player.userName}');
              print('Avatar URL: ${player.userAvatar}');
              print('Has avatar: ${player.userAvatar != null}');
              print('==============================');

              return Positioned(
                left: index * 20.0,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 2),
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                  ),
                  child: player.userAvatar != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            player.userAvatar!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              print('=== IMAGE LOAD ERROR ===');
                              print('URL: ${player.userAvatar}');
                              print('Error: $error');
                              print('=======================');
                              return _buildAvatarFallback(
                                player.userName ?? 'U',
                              );
                            },
                          ),
                        )
                      : _buildAvatarFallback(player.userName ?? 'U'),
                ),
              );
            }).toList(),
          ),
        ),
        if (confirmedCount > confirmedPlayers.length) ...[
          const SizedBox(width: 8),
          Text(
            '+${confirmedCount - confirmedPlayers.length} de plus',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAvatarFallback(String name) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryBlue,
      ),
      child: Center(
        child: Text(
          name[0].toUpperCase(),
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(MatchModel match, {bool isCreatedTab = false}) {
    final currentUserId = AuthService.instance.currentUser?.id ?? '';
    final isMyMatch = match.organizerId == currentUserId;
    final isJoined = match.players.any((p) => p.userId == currentUserId);

    // In "My Matches" tab - always show Manage for created matches
    if (isCreatedTab) {
      return CustomButton(
        text: match.status == MatchStatus.completed ? 'Voir' : 'Gérer',
        type: ButtonType.outline,
        isExpanded: false,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        onPressed: () => _navigateToMatchDetail(match),
      );
    }

    // In "Joined" tab - show View/Leave options
    if (isJoined && !isMyMatch) {
      return CustomButton(
        text: 'Voir',
        type: ButtonType.outline,
        isExpanded: false,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        onPressed: () => _navigateToMatchDetail(match),
      );
    }

    // In "Available" tab - show Join/Full status
    if (match.isFull) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.divider,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Complet',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      );
    }

    return CustomButton(
      text: 'Rejoindre',
      isExpanded: false,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      onPressed: () => _handleJoinMatch(match),
    );
  }

  void _navigateToMatchDetail(MatchModel match) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => MatchDetailScreen(match: match),
          ),
        )
        .then((_) => _loadMatches());
  }

  Future<void> _handleJoinMatch(MatchModel match) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Rejoindre le match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir rejoindre "${match.title}"?\n\nVous serez facturé €${match.pricePerPlayer.toStringAsFixed(2)} après confirmation.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Annuler',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          CustomButton(
            text: 'Rejoindre le match',
            isExpanded: false,
            height: 36,
            onPressed: () {
              Navigator.of(context).pop();
              _confirmJoinMatch(match);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmJoinMatch(MatchModel match) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Rejoindre le match...', style: AppTextStyles.bodyMedium),
          ],
        ),
      ),
    );

    try {
      // Call API to join match
      final matchId = int.tryParse(match.id) ?? 0;
      final result = await MatchService.instance.joinMatch(matchId);

      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog

        if (result['success'] == true) {
          // Show success dialog
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    color: AppColors.secondary,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Match rejoint!',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Text(
                'Vous avez rejoint le match avec succès. Vous recevrez les détails du match et des rappels.',
                style: AppTextStyles.bodyMedium,
              ),
              actions: [
                CustomButton(
                  text: 'Super!',
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                    _loadMatches(); // Refresh matches
                  },
                ),
              ],
            ),
          );
        } else {
          // Show error dialog
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Échec de rejoindre',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              content: Text(
                result['message'] ??
                    'Impossible de rejoindre le match. Veuillez réessayer.',
                style: AppTextStyles.bodyMedium,
              ),
              actions: [
                CustomButton(
                  text: 'OK',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog

        // Show error dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Erreur',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            content: Text(
              'Une erreur s\'est produite lors de la tentative de rejoindre le match. Veuillez réessayer.',
              style: AppTextStyles.bodyMedium,
            ),
            actions: [
              CustomButton(
                text: 'OK',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      }
    }
  }

  bool _hasActiveFilters() {
    return _selectedMinLevel != null ||
        _selectedMaxLevel != null ||
        _selectedClub != null ||
        _hasOpenSpotsOnly;
  }

  List<MatchModel> _applyFilters(List<MatchModel> matches) {
    return matches.where((match) {
      // Filter by level
      if (_selectedMinLevel != null && match.maxSkillLevel < _selectedMinLevel!) {
        return false;
      }
      if (_selectedMaxLevel != null && match.minSkillLevel > _selectedMaxLevel!) {
        return false;
      }

      // Filter by club
      if (_selectedClub != null && match.location.clubName != _selectedClub) {
        return false;
      }

      // Filter by open spots
      if (_hasOpenSpotsOnly && match.isFull) {
        return false;
      }

      return true;
    }).toList();
  }

  void _showFilterDialog() {
    int? tempMinLevel = _selectedMinLevel;
    int? tempMaxLevel = _selectedMaxLevel;
    String? tempClub = _selectedClub;
    bool tempHasOpenSpots = _hasOpenSpotsOnly;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Title and Clear button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Filtrer les matchs',
                        style: AppTextStyles.h5.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempMinLevel = null;
                            tempMaxLevel = null;
                            tempClub = null;
                            tempHasOpenSpots = false;
                          });
                        },
                        child: Text(
                          'Tout effacer',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Skill Level Filter
                  Text(
                    'Niveau',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: tempMinLevel,
                          decoration: InputDecoration(
                            labelText: 'Niveau min',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items: List.generate(8, (i) => i + 1)
                              .map((level) => DropdownMenuItem(
                                    value: level,
                                    child: Text('Niveau $level'),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            setModalState(() => tempMinLevel = value);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: tempMaxLevel,
                          decoration: InputDecoration(
                            labelText: 'Niveau max',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items: List.generate(8, (i) => i + 1)
                              .map((level) => DropdownMenuItem(
                                    value: level,
                                    child: Text('Niveau $level'),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            setModalState(() => tempMaxLevel = value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Club Filter
                  Text(
                    'Club',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: tempClub,
                    decoration: InputDecoration(
                      labelText: 'Club',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tous les clubs'),
                      ),
                      ..._availableClubs.map((club) => DropdownMenuItem(
                            value: club,
                            child: Text(club),
                          )),
                    ],
                    onChanged: (value) {
                      setModalState(() => tempClub = value);
                    },
                  ),
                  const SizedBox(height: 24),

                  // Open Spots Filter
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: CheckboxListTile(
                      title: Text(
                        'Uniquement les matchs avec places disponibles',
                        style: AppTextStyles.bodyMedium,
                      ),
                      value: tempHasOpenSpots,
                      activeColor: AppColors.primaryBlue,
                      onChanged: (value) {
                        setModalState(() => tempHasOpenSpots = value ?? false);
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Apply Button
                  CustomButton(
                    text: 'Appliquer les filtres',
                    onPressed: () {
                      setState(() {
                        _selectedMinLevel = tempMinLevel;
                        _selectedMaxLevel = tempMaxLevel;
                        _selectedClub = tempClub;
                        _hasOpenSpotsOnly = tempHasOpenSpots;
                      });
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getMatchTypeColor(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return AppColors.secondary;
      case MatchType.competitive:
        return AppColors.primaryBlue;
      case MatchType.tournament:
        return AppColors.warning;
      case MatchType.training:
        return AppColors.courtGreen;
    }
  }
}
