import '../../matchmaking/radar_screen.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/match_card.dart';
import '../../../services/match_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/deep_link_service.dart';
import '../../../shared/models/match_model.dart';
import 'create_match_screen.dart';
import 'match_detail_screen.dart';
import '../../../shared/utils/profile_completion_guard.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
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

  // French day and month names
  static const List<String> _frenchMonths = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ];

  static const List<String> _frenchDays = [
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
  ];

  @override
  void initState() {
    super.initState();
    _loadMatches();
  }

  /// [silent] : tirer pour rafraîchir, la liste reste affichée pendant le chargement.
  Future<void> _loadMatches({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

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

      if (!mounted) return;
      setState(() {
        _createdMatches = results[0];
        _availableMatches = results[1];
        _joinedMatches = results[2];
        _availableClubs = clubs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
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
            icon: Icon(Icons.radar, color: AppColors.textSecondary),
            tooltip: 'Radar des joueurs',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RadarScreen())),
          ),
          IconButton(
            icon: Icon(Icons.qr_code, color: AppColors.textSecondary),
            onPressed: _showJoinByCodeDialog,
            tooltip: 'Rejoindre via code',
          ),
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
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadMatches(silent: true),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Section 1: Mes prochains matchs
                  _buildUpcomingSection(),
                  // Section 2: Matchs à rejoindre
                  _buildAvailableSection(),
                  // Section 3: Matchs passés (collapsible)
                  _buildPastSection(),
                  // Bottom padding for FAB
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          onPressed: () {
            if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
              return;
            }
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
      ),
    );
  }

  // ---- Section 1: Mes prochains matchs ----

  Widget _buildUpcomingSection() {
    final upcomingMatches = _getUpcomingMyMatches();

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Text(
                'Mes prochains matchs',
                style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: upcomingMatches.isEmpty
                ? _buildEmptyUpcomingCard()
                : Column(
                    children: upcomingMatches
                        .map((match) => _buildMyMatchCard(match))
                        .toList(),
                  ),
          ),
          if (upcomingMatches.isNotEmpty) const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<MatchModel> _getUpcomingMyMatches() {
    final now = DateTime.now();
    final allMyMatches = <MatchModel>[];

    // Add created matches
    for (final m in _createdMatches) {
      if (m.dateTime.isAfter(now) &&
          m.status != MatchStatus.cancelled &&
          m.status != MatchStatus.completed) {
        allMyMatches.add(m);
      }
    }

    // Add joined matches (deduplicate by id)
    final seenIds = allMyMatches.map((m) => m.id).toSet();
    for (final m in _joinedMatches) {
      if (!seenIds.contains(m.id) &&
          m.dateTime.isAfter(now) &&
          m.status != MatchStatus.cancelled &&
          m.status != MatchStatus.completed) {
        allMyMatches.add(m);
        seenIds.add(m.id);
      }
    }

    // Sort by date
    allMyMatches.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return allMyMatches;
  }

  Widget _buildMyMatchCard(MatchModel match) {
    final isCreated = _createdMatches.any((m) => m.id == match.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _buildMatchCard(match, isCreatedTab: isCreated),
    );
  }

  Widget _buildEmptyUpcomingCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
      ),
      child: Column(
        children: [
          Icon(Icons.calendar_month_outlined, size: 48, color: AppColors.textTertiary),
          const SizedBox(height: 16),
          Text(
            'Aucun match à venir',
            style: AppTextStyles.h6.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Crée ton premier match ou rejoins-en un ci-dessous',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textTertiary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: 'Créer un match',
            isExpanded: false,
            onPressed: () {
              if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
                return;
              }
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
      ),
    );
  }

  // ---- Section 2: Matchs à rejoindre ----

  Widget _buildAvailableSection() {
    final filteredMatches = _applyFilters(_availableMatches);
    final grouped = _groupByDay(filteredMatches);

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
            child: Text(
              'Matchs à rejoindre',
              style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          _buildFilterChips(),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: filteredMatches.isEmpty
                ? _buildEmptyAvailableCard()
                : Column(
                    children: grouped.entries
                        .map((entry) => _buildDayGroup(entry.key, entry.value))
                        .toList(),
                  ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          // Places libres toggle
          FilterChip(
            label: Text('Places libres', style: AppTextStyles.labelMedium),
            selected: _hasOpenSpotsOnly,
            onSelected: (value) {
              setState(() {
                _hasOpenSpotsOnly = value;
              });
            },
            selectedColor: AppColors.primaryBlue.withValues(alpha: 0.15),
            checkmarkColor: AppColors.primaryBlue,
            labelStyle: AppTextStyles.labelMedium.copyWith(
              color: _hasOpenSpotsOnly ? AppColors.primaryBlue : AppColors.textSecondary,
            ),
            side: BorderSide(
              color: _hasOpenSpotsOnly ? AppColors.primaryBlue : AppColors.border,
            ),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          // Niveau chip (opens filter dialog)
          ActionChip(
            label: Text('Niveau', style: AppTextStyles.labelMedium),
            avatar: const Icon(Icons.tune, size: 16),
            onPressed: _showFilterDialog,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          // Club chip (opens filter dialog)
          ActionChip(
            label: Text('Club', style: AppTextStyles.labelMedium),
            avatar: const Icon(Icons.location_city, size: 16),
            onPressed: _showFilterDialog,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          // Effacer chip (only if active filters)
          if (_hasActiveFilters())
            ActionChip(
              label: Text('Effacer', style: AppTextStyles.labelMedium.copyWith(color: AppColors.error)),
              avatar: Icon(Icons.clear, size: 16, color: AppColors.error),
              onPressed: () {
                setState(() {
                  _selectedMinLevel = null;
                  _selectedMaxLevel = null;
                  _selectedClub = null;
                  _hasOpenSpotsOnly = false;
                });
              },
              backgroundColor: AppColors.error.withValues(alpha: 0.1),
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
        ],
      ),
    );
  }

  Map<String, List<MatchModel>> _groupByDay(List<MatchModel> matches) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final groups = <String, List<MatchModel>>{};

    for (final match in matches) {
      final matchDate = DateTime(match.dateTime.year, match.dateTime.month, match.dateTime.day);
      String label;
      if (matchDate == today) {
        label = 'Aujourd\'hui';
      } else if (matchDate == tomorrow) {
        label = 'Demain';
      } else {
        final dayName = _frenchDays[match.dateTime.weekday - 1];
        final monthName = _frenchMonths[match.dateTime.month - 1];
        label = '${dayName[0].toUpperCase()}${dayName.substring(1)} ${match.dateTime.day} $monthName';
      }
      groups.putIfAbsent(label, () => []).add(match);
    }

    // Sort matches within each day by time
    for (final list in groups.values) {
      list.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    }

    // Sort groups by date (today first, then tomorrow, then future)
    final sortedEntries = groups.entries.toList();
    sortedEntries.sort((a, b) {
      final aDate = a.value.first.dateTime;
      final bDate = b.value.first.dateTime;
      return aDate.compareTo(bDate);
    });

    return {for (final e in sortedEntries) e.key: e.value};
  }

  Widget _buildDayGroup(String dayLabel, List<MatchModel> matches) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
          child: Text(
            dayLabel,
            style: AppTextStyles.h6.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        ...matches.map((match) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildMatchCard(match, isCreatedTab: false),
            )),
      ],
    );
  }

  Widget _buildEmptyAvailableCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 48, color: AppColors.textTertiary),
          const SizedBox(height: 16),
          Text(
            _hasActiveFilters()
                ? 'Aucun match ne correspond à tes filtres'
                : 'Aucun match disponible à rejoindre',
            style: AppTextStyles.h6.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _hasActiveFilters()
                ? 'Essaie d\'élargir tes critères de recherche'
                : 'Reviens plus tard, de nouveaux matchs sont ajoutés régulièrement',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textTertiary),
            textAlign: TextAlign.center,
          ),
          if (_hasActiveFilters()) ...[
            const SizedBox(height: 20),
            CustomButton(
              text: 'Effacer les filtres',
              isExpanded: false,
              type: ButtonType.outline,
              onPressed: () {
                setState(() {
                  _selectedMinLevel = null;
                  _selectedMaxLevel = null;
                  _selectedClub = null;
                  _hasOpenSpotsOnly = false;
                });
              },
            ),
          ],
        ],
      ),
    );
  }

  // ---- Section 3: Matchs passés (collapsible) ----

  Widget _buildPastSection() {
    final pastMatches = _getPastMyMatches();
    if (pastMatches.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

    return SliverToBoxAdapter(
      child: ExpansionTile(
        initiallyExpanded: false,
        tilePadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        title: Text(
          'Matchs passés (${pastMatches.length})',
          style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w600),
        ),
        iconColor: AppColors.textSecondary,
        collapsedIconColor: AppColors.textSecondary,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          ...pastMatches.map((match) {
            final isCreated = _createdMatches.any((m) => m.id == match.id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildMatchCard(match, isCreatedTab: isCreated),
            );
          }),
        ],
      ),
    );
  }

  List<MatchModel> _getPastMyMatches() {
    final now = DateTime.now();
    final allPastMatches = <MatchModel>[];

    // Add created matches
    for (final m in _createdMatches) {
      if (m.dateTime.isBefore(now) ||
          m.status == MatchStatus.cancelled ||
          m.status == MatchStatus.completed) {
        allPastMatches.add(m);
      }
    }

    // Add joined matches (deduplicate by id)
    final seenIds = allPastMatches.map((m) => m.id).toSet();
    for (final m in _joinedMatches) {
      if (!seenIds.contains(m.id) &&
          (m.dateTime.isBefore(now) ||
              m.status == MatchStatus.cancelled ||
              m.status == MatchStatus.completed)) {
        allPastMatches.add(m);
        seenIds.add(m.id);
      }
    }

    // Sort by date descending (most recent first)
    allPastMatches.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return allPastMatches;
  }

  // ---- Existing methods preserved ----

  Widget _buildMatchCard(MatchModel match, {bool isCreatedTab = false}) {
    final currentUserId = AuthService.instance.currentUser?.id ?? '';
    return MatchCard(
      match: match,
      currentUserId: currentUserId,
      onTap: () => _navigateToMatchDetail(match),
      actionButton: _buildActionButton(match, isCreatedTab: isCreatedTab),
    );
  }

  Widget _buildActionButton(MatchModel match, {bool isCreatedTab = false}) {
    final currentUserId = AuthService.instance.currentUser?.id ?? '';
    final isMyMatch = match.organizerId == currentUserId;
    final isJoined = match.players.any((p) => p.userId == currentUserId);

    // If match is completed or cancelled, always show Details button
    if (match.status == MatchStatus.completed ||
        match.status == MatchStatus.cancelled) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Détails',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textOnPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Symbols.arrow_forward_ios_rounded,
              size: 11,
              color: AppColors.textOnPrimary,
            ),
          ],
        ),
      );
    }

    // In "My Matches" - created matches show Manage
    if (isCreatedTab) {
      return CustomButton(
        text: 'Gérer',
        type: ButtonType.outline,
        isExpanded: false,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        onPressed: () => _navigateToMatchDetail(match),
      );
    }

    // In joined matches - show View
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

    // In "Available" - show Join/Full status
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
    if (!ProfileCompletionGuard.check(context, actionName: 'rejoindre un match')) {
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Rejoindre le match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Text(
          match.pricePerPlayer <= 0
              ? 'Es-tu sûr de vouloir rejoindre "${match.title}" ?'
              : 'Es-tu sûr de vouloir rejoindre "${match.title}" ?\n\nTu seras facturé €${match.pricePerPlayer.toStringAsFixed(2)} après confirmation.',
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
                    color: AppColors.ink,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Match rejoint !',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Text(
                'Tu as rejoint le match avec succès. Tu recevras les détails du match et des rappels.',
                style: AppTextStyles.bodyMedium,
              ),
              actions: [
                CustomButton(
                  text: 'Super !',
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                    _loadMatches(); // Refresh matches
                  },
                ),
              ],
            ),
          );
        } else {
          if (result['profile_incomplete'] == true ||
              (result['message'] != null && result['message'].toString().toLowerCase().contains('profil'))) {
            ProfileCompletionGuard.showIncompleteProfileDialog(context, actionName: 'rejoindre un match');
            return;
          }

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
              AppMessages.fromException(
                e,
                'Impossible de rejoindre le match. Veuillez réessayer.',
              ),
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
          decoration: BoxDecoration(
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
                    child: Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      child: CheckboxListTile(
                        title: Text(
                          'Uniquement les matchs avec places disponibles',
                          style: AppTextStyles.bodyMedium,
                        ),
                        value: tempHasOpenSpots,
                        activeColor: AppColors.primaryBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onChanged: (value) {
                          setModalState(() => tempHasOpenSpots = value ?? false);
                        },
                      ),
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

  void _showJoinByCodeDialog() {
    if (!ProfileCompletionGuard.check(context, actionName: 'rejoindre un match')) {
      return;
    }

    final TextEditingController codeController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Rejoindre via code',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Entrez le code de partage à 8 caractères du match.',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: codeController,
              decoration: InputDecoration(
                hintText: 'Ex: WOIHMVXB',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              textCapitalization: TextCapitalization.characters,
            ),
          ],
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
            text: 'Rechercher',
            isExpanded: false,
            height: 36,
            onPressed: () {
              // Accept a pasted share link as well as the bare code.
              final input = codeController.text.trim();
              final code = DeepLinkService.extractShareCode(input) ?? input.toUpperCase();
              if (code.isNotEmpty) {
                Navigator.of(context).pop();
                _findAndOpenMatchByCode(code);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _findAndOpenMatchByCode(String code) async {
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
            Text('Recherche du match...', style: AppTextStyles.bodyMedium),
          ],
        ),
      ),
    );

    try {
      final match = await MatchService.instance.getMatchByShareCode(code);
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog

        if (match != null) {
          _navigateToMatchDetail(match);
        } else {
          // Show error dialog
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Match non trouvé',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              content: Text(
                'Aucun match ne correspond au code "$code". Veuillez vérifier le code et réessayer.',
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
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            'Impossible de rechercher ce match. Veuillez réessayer.',
          ),
        );
      }
    }
  }
}