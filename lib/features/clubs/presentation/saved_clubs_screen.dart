import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/club_model.dart';
import '../../../services/saved_clubs_service.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/club_card.dart';
import 'club_detail_screen.dart';

class SavedClubsScreen extends StatefulWidget {
  const SavedClubsScreen({super.key});

  @override
  State<SavedClubsScreen> createState() => _SavedClubsScreenState();
}

class _SavedClubsScreenState extends State<SavedClubsScreen> {
  List<ClubModel> _savedClubs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSavedClubs();
  }

  Future<void> _loadSavedClubs() async {
    setState(() {
      _isLoading = true;
    });

    final clubs = await SavedClubsService.instance.getSavedClubs();

    if (mounted) {
      setState(() {
        _savedClubs = clubs;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Clubs enregistrés',
          style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryLime))
          : _savedClubs.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadSavedClubs,
                  color: AppColors.primaryLime,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                    itemCount: _savedClubs.length,
                    itemBuilder: (context, index) {
                      return _buildClubCard(_savedClubs[index]);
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
              Icons.favorite_border,
              size: 80,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 24),
            Text(
              'Aucun club enregistré',
              style: AppTextStyles.h5.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Enregistrez vos clubs favoris pour un accès rapide.\nAppuyez sur l\'icône cœur sur n\'importe quel club pour l\'enregistrer.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            CustomButton(
              text: 'Parcourir les clubs',
              onPressed: () => Navigator.of(context).pop(),
              isExpanded: false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClubCard(ClubModel club) {
    return ClubCard(
      club: club,
      onTap: () => _navigateToClubDetail(club),
    );
  }

  void _navigateToClubDetail(ClubModel club) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ClubDetailScreen(club: club),
      ),
    );

    // Refresh the list when coming back (in case user unsaved a club)
    _loadSavedClubs();
  }
}
