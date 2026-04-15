import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../core/services/storage_service.dart';
import '../../matches/presentation/match_detail_screen.dart';

class MatchHistoryScreen extends StatefulWidget {
  const MatchHistoryScreen({super.key});

  @override
  State<MatchHistoryScreen> createState() => _MatchHistoryScreenState();
}

class _MatchHistoryScreenState extends State<MatchHistoryScreen> {
  List<MatchModel> _matches = [];
  bool _isLoading = true;
  int? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadMatchHistory();
  }

  Future<void> _loadMatchHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get current user ID
      _currentUserId = StorageService.getUserId();

      // Fetch user's match history (all their matches)
      final allMatches = await MatchService.instance.getMyMatches();

      if (mounted) {
        // Filter for completed matches only
        final completedMatches = allMatches
            .where((match) => match.status == MatchStatus.completed)
            .toList();

        // Sort by date (most recent first)
        completedMatches.sort((a, b) => b.dateTime.compareTo(a.dateTime));

        setState(() {
          _matches = completedMatches;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading match history: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Historique des matchs', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _matches.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadMatchHistory,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(24.0),
                    itemCount: _matches.length,
                    itemBuilder: (context, index) {
                      return _buildMatchCard(_matches[index]);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 80,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 24),
            Text(
              'Aucun historique de match',
              style: AppTextStyles.h5.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Vos matchs terminés apparaîtront ici.\nRejoignez ou créez un match pour commencer!',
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

  Widget _buildMatchCard(MatchModel match) {
    // Determine if user won by checking if user ID is in winners or losers list
    bool? didWin;
    if (_currentUserId != null) {
      if (match.winnerIds.contains(_currentUserId)) {
        didWin = true;
      } else if (match.loserIds.contains(_currentUserId)) {
        didWin = false;
      }
    }

    // If match result is not recorded yet, don't show result badge
    final resultColor = didWin == true
        ? AppColors.secondary
        : didWin == false
            ? AppColors.error
            : AppColors.textTertiary;
    final resultText = didWin == true
        ? 'GAGNÉ'
        : didWin == false
            ? 'PERDU'
            : 'SANS RÉSULTAT';
    final resultIcon = didWin == true
        ? Icons.emoji_events
        : didWin == false
            ? Icons.close
            : Icons.help_outline;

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
                    // Result badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: resultColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: resultColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            resultIcon,
                            size: 16,
                            color: resultColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            resultText,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: resultColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Match type badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getMatchTypeColor(match.type).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        match.type.name.toUpperCase(),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: _getMatchTypeColor(match.type),
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  match.title,
                  style: AppTextStyles.h6.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        match.location.clubName,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('MMM dd, yyyy • hh:mm a').format(match.dateTime),
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.people,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${match.players.length} joueurs',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                  ],
                ),
              ],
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

  void _navigateToMatchDetail(MatchModel match) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MatchDetailScreen(match: match),
      ),
    );
  }
}
