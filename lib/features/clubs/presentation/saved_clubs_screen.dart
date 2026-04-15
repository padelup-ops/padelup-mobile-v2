import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/club_model.dart';
import '../../../services/saved_clubs_service.dart';
import '../../../shared/widgets/custom_button.dart';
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
        title: Text('Clubs enregistrés', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _savedClubs.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadSavedClubs,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(24.0),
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
          onTap: () => _navigateToClubDetail(club),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Club Image/Icon
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        image: (club.images.isNotEmpty || (club.primaryPhoto != null && club.primaryPhoto!.isNotEmpty))
                            ? DecorationImage(
                                image: NetworkImage(club.images.isNotEmpty ? club.images.first : club.primaryPhoto!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: (club.images.isEmpty && (club.primaryPhoto == null || club.primaryPhoto!.isEmpty))
                          ? Icon(
                              Icons.sports_tennis,
                              color: AppColors.primaryBlue,
                              size: 32,
                            )
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  club.name,
                                  style: AppTextStyles.h6.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (club.isPartner) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'PARTENAIRE',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.textOnPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 9,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.star,
                                size: 16,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${club.rating}',
                                style: AppTextStyles.labelMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '(${club.reviewCount})',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                              const Spacer(),
                              if (club.distance > 0)
                                Text(
                                  '${club.distance.toStringAsFixed(1)} km',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            club.address,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildInfoChip(
                      Icons.sports_tennis,
                      '${club.courts.length} terrains',
                    ),
                    const SizedBox(width: 12),
                    _buildInfoChip(
                      Icons.euro,
                      '${club.priceRange.min.toInt()}-${club.priceRange.max.toInt()}€',
                    ),
                    const Spacer(),
                    CustomButton(
                      text: 'Voir les détails',
                      type: ButtonType.outline,
                      isExpanded: false,
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      onPressed: () => _navigateToClubDetail(club),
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
          Icon(
            icon,
            size: 14,
            color: AppColors.textTertiary,
          ),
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
