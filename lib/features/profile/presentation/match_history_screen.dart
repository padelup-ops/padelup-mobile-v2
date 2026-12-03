import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../core/services/storage_service.dart';
import '../../matches/presentation/match_detail_screen.dart';
import '../../../shared/widgets/match_card.dart';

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
        // Filter for completed and cancelled matches
        final historyMatches = allMatches
            .where((match) => 
                match.status == MatchStatus.completed || 
                match.status == MatchStatus.cancelled)
            .toList();

        // Sort by date (most recent first)
        historyMatches.sort((a, b) => b.dateTime.compareTo(a.dateTime));

        setState(() {
          _matches = historyMatches;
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
              'Vos matchs terminés ou annulés apparaîtront ici.\nRejoignez ou créez un match pour commencer !',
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
    return MatchCard(
      match: match,
      currentUserId: _currentUserId?.toString(),
      onTap: () => _navigateToMatchDetail(match),
    );
  }

  void _navigateToMatchDetail(MatchModel match) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MatchDetailScreen(match: match),
      ),
    );
  }
}

