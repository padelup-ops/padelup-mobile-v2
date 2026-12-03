import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/tier_constants.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../core/constants/app_messages.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

class LevelAssessmentScreen extends StatefulWidget {
  final bool isFromProfile; // true if coming from profile update, false if from registration
  final int? initialLevel;
  final String? initialEvaluationType;

  const LevelAssessmentScreen({
    super.key,
    this.isFromProfile = false,
    this.initialLevel,
    this.initialEvaluationType,
  });

  @override
  State<LevelAssessmentScreen> createState() => _LevelAssessmentScreenState();
}

class _LevelAssessmentScreenState extends State<LevelAssessmentScreen> {
  int? _selectedLevel;
  String _selectedEvaluationType = 'new'; // 'new' for 8 levels (FFT), 'old' for 10 levels
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final currentUser = AuthService.instance.currentUser;
    _selectedEvaluationType = widget.initialEvaluationType ?? currentUser?.evaluationType ?? 'new';
    
    // Level selection is strictly required: do not pre-select level 5 if profile is incomplete or from onboarding
    if (widget.isFromProfile && currentUser != null && currentUser.isCompleted) {
      _selectedLevel = widget.initialLevel ?? currentUser.skillLevel;
    } else {
      _selectedLevel = widget.initialLevel;
    }
    
    // Ensure initial level fits the current evaluation scale
    final maxScale = TierConstants.getMaxScale(_selectedEvaluationType);
    if (_selectedLevel != null && _selectedLevel! > maxScale) {
      _selectedLevel = maxScale;
    }
  }

  List<TierInfo> get _currentLevels =>
      TierConstants.getAllTiers(_selectedEvaluationType);

  Future<void> _submitLevel() async {
    if (_selectedLevel == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Update skill level and evaluation scale in backend
      final result = await AuthService.instance.updateSkillLevel(
        _selectedLevel!,
        evaluationType: _selectedEvaluationType,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          if (widget.isFromProfile) {
            // Return to profile screen with selected data
            Navigator.of(context).pop({
              'skillLevel': _selectedLevel,
              'evaluationType': _selectedEvaluationType,
            });
          } else {
            // Navigate to dashboard
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (context) => const DashboardScreen(),
              ),
              (route) => false,
            );
          }
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible d'enregistrer votre niveau. Veuillez réessayer.",
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible d'enregistrer votre niveau. Veuillez réessayer.",
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final levels = _currentLevels;
    final selectedLevelData = _selectedLevel != null
        ? levels.firstWhere(
            (l) => l.level == _selectedLevel,
            orElse: () => levels.first,
          )
        : null;

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Navigator.of(context).canPop()
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
                  onPressed: () => Navigator.of(context).pop(),
                )
              : null,
        title: Text(
          'Sélectionnez votre niveau',
          style: AppTextStyles.h6,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Scale Selector Toggle
            _buildScaleSelector(),

            // Top half - Level details
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: selectedLevelData != null
                    ? _buildLevelDetails(selectedLevelData)
                    : _buildEmptyState(),
              ),
            ),

            // Bottom half - Level grid
            Container(
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Choisissez votre niveau',
                        style: AppTextStyles.h6.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${_selectedEvaluationType == 'old' ? '10' : '8'} Niveaux',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Keeps level tiles phone-sized on wide screens; no effect
                  // on phones (content is narrower than 400).
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: _buildLevelGrid(levels),
                  ),
                  const SizedBox(height: 20),
                  CustomButton(
                    text: _isLoading ? 'Enregistrement...' : 'Valider mon niveau',
                    onPressed: _selectedLevel != null ? _submitLevel : null,
                    isLoading: _isLoading,
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }

  Widget _buildScaleSelector() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedEvaluationType != 'new') {
                  setState(() {
                    _selectedEvaluationType = 'new';
                    if (_selectedLevel != null && _selectedLevel! > 8) {
                      _selectedLevel = 8;
                    }
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedEvaluationType == 'new'
                      ? AppColors.primaryBlue
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '8 Niveaux (FFT)',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: _selectedEvaluationType == 'new'
                        ? AppColors.textOnPrimary
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedEvaluationType != 'old') {
                  setState(() {
                    _selectedEvaluationType = 'old';
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedEvaluationType == 'old'
                      ? AppColors.primaryBlue
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '10 Niveaux',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: _selectedEvaluationType == 'old'
                        ? AppColors.textOnPrimary
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.sports_tennis,
                size: 56,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Sélectionnez un niveau',
              style: AppTextStyles.h5.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choisissez le niveau qui correspond\nle mieux à votre jeu',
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

  Widget _buildLevelDetails(TierInfo levelData) {
    final maxScale = TierConstants.getMaxScale(_selectedEvaluationType);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Level badge & Title
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [levelData.color, levelData.color.withValues(alpha: 0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: levelData.color.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  '${levelData.level}',
                  style: AppTextStyles.h4.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Niveau ${levelData.level} / $maxScale',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    levelData.name,
                    style: AppTextStyles.h5.copyWith(
                      fontWeight: FontWeight.w700,
                      color: levelData.color,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Description
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.description_outlined,
                    size: 18,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Description',
                    style: AppTextStyles.labelLarge.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                levelData.description,
                style: AppTextStyles.bodyMedium.copyWith(
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),

        // Competition criteria (if available)
        if (levelData.criteria.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.secondary.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      size: 18,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Critères compétition',
                      style: AppTextStyles.labelLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  levelData.criteria,
                  style: AppTextStyles.bodySmall.copyWith(
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLevelGrid(List<TierInfo> levels) {
    final is10 = _selectedEvaluationType == 'old';
    final crossAxisCount = is10 ? 5 : 4;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.95,
      ),
      itemCount: levels.length,
      itemBuilder: (context, index) {
        final level = levels[index];
        final isSelected = _selectedLevel == level.level;

        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedLevel = level.level;
            });
          },
          child: Container(
            decoration: BoxDecoration(
              gradient: isSelected
                  ? LinearGradient(
                      colors: [AppColors.primaryBlue, AppColors.primaryBlueDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: isSelected ? null : AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? AppColors.primaryBlue : AppColors.border,
                width: isSelected ? 2 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primaryBlue.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${level.level}',
                  style: AppTextStyles.h5.copyWith(
                    color: isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: Text(
                    level.name.split(' ').first,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isSelected
                          ? AppColors.textOnPrimary.withValues(alpha: 0.9)
                          : AppColors.textSecondary,
                      fontSize: 8.5,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
