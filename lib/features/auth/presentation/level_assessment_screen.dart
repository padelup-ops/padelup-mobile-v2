import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../services/auth_service.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

class LevelAssessmentScreen extends StatefulWidget {
  final bool isFromProfile; // true if coming from profile update, false if from registration

  const LevelAssessmentScreen({
    super.key,
    this.isFromProfile = false,
  });

  @override
  State<LevelAssessmentScreen> createState() => _LevelAssessmentScreenState();
}

class _LevelAssessmentScreenState extends State<LevelAssessmentScreen> {
  int? _selectedLevel;
  bool _isLoading = false;

  // Padel level definitions based on Niveaux_de_Padel_2025.csv
  final List<Map<String, dynamic>> _levels = [
    {
      'level': 1,
      'name': 'Débutant',
      'description': 'Je commence à jouer. J\'apprends les coups de base.',
      'criteria': '',
    },
    {
      'level': 2,
      'name': 'Perfectionnement',
      'description': 'Je joue les coups de base. Je joue lentement des échanges courts. Je commence à voler.',
      'criteria': '',
    },
    {
      'level': 3,
      'name': 'Élémentaire',
      'description': 'Je joue en loisir. Je sais servir et je joue des matches avec échanges, en essayant de garder la balle en jeu. Je commence à jouer avec la vitre du fond.',
      'criteria': '',
    },
    {
      'level': 4,
      'name': 'Intermédiaire',
      'description': 'Je joue des matches avec de longs échanges et montées-descentes répétées au filet. Je monte au filet au service et après un lob. Je redescends en défense sur lob adverse pour rejouer la balle. Je joue la balle après rebond sur la vitre. Je maîtrise le placement, notamment en fonction de mon partenaire, que j\'accompagne au filet ou en recul du fond de court.',
      'criteria': 'Matches gagnés en P25 et P100 avec classement en fin de tableau de P100. Moyenne de points par tournoi joué : de 5 à 25 points.',
    },
    {
      'level': 5,
      'name': 'Confirmé',
      'description': 'Je maîtrise mon jeu, avec service-volée, repli sur les lobs, remontée en contre-attaque, coups avec effets, retours de service en lob dans les pieds, et placement en phase avec mon partenaire. Je monte toujours au filet après un lob. Je finis des points à la volée et en smash. Je joue avec les vitres en défense, et remets la balle en jeu sur 360 et doubles vitres.',
      'criteria': 'Joueuse confirmée : top 1.050 française (jusqu\'à 900€). Joueur confirmé : top 10.000 française (jusqu\'à 6.000€). P100 : classement en fin de tableau, 50 % de matches gagnés. P250 : classement en fin de tableau. + de 12 tournois joués — moyenne points/tournoi : 25 à 50 pts.',
    },
    {
      'level': 6,
      'name': 'Avancé',
      'description': 'Je maîtrise le jeu rapide et les effets, au service ou dans le jeu. Je varie les zones et vitesses de mes volées. Je défends les doubles vitres. Je maîtrise parfaitement le 360. Je contre-attaque les smashs de l\'adversaire.',
      'criteria': 'Joueuse avancée : top 900 française (jusqu\'à 450€). Joueur avancé : top 6.000 française (jusqu\'à 3.000€). P100 : à ce titre, tournoi (semi)régulier, 70 % de victoires. P250 : classement en milieu de tableau, 50 % de victoires. P500 : à ce titre, 50 % de victoires et classement en fin de tableau. + de 12 tournois joués — moyenne points/tournoi : 50 pts et +.',
    },
    {
      'level': 7,
      'name': 'Expert',
      'description': 'Je maîtrise tous les aspects du jeu et les tactiques. J\'utilise un jeu avec des effets maîtrisés, comme la bandeja et la vibora. Je maîtrise parfaitement les doubles vitres, et j\'utilise les vitres en contre-attaque.',
      'criteria': 'Joueuse avancée : top 450 française (jusqu\'à 1.500€). Joueur avancé : top 3.000 française (jusqu\'à 3.000€). P250 : à ce titre, tournoi en fin de tableau de série. P500 : matchs gagnés, classement en fin de tableau. + de 12 tournois joués — moyenne points/tournoi : 100 pts et +.',
    },
    {
      'level': 8,
      'name': 'Élite',
      'description': 'Joueuse experte : top 150 française. Joueur expert : top 100 française.',
      'criteria': 'Joueuses et joueurs de P1000, P1500 et P2000.',
    },
  ];

  Future<void> _submitLevel() async {
    if (_selectedLevel == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Update skill level in backend
      final result = await AuthService.instance.updateSkillLevel(_selectedLevel!);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          if (widget.isFromProfile) {
            // Return to profile screen
            Navigator.of(context).pop(_selectedLevel);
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Échec de la mise à jour du niveau'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur : ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedLevelData = _selectedLevel != null
        ? _levels.firstWhere((l) => l['level'] == _selectedLevel)
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: widget.isFromProfile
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
            // Top half - Level details
            Expanded(
              flex: 5,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: selectedLevelData != null
                    ? _buildLevelDetails(selectedLevelData)
                    : _buildEmptyState(),
              ),
            ),

            // Bottom half - Level grid
            Container(
              padding: const EdgeInsets.all(24.0),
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
                  Text(
                    'Choisissez votre niveau',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildLevelGrid(),
                  const SizedBox(height: 24),
                  CustomButton(
                    text: _isLoading ? 'Enregistrement...' : 'Suivant',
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
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.sports_tennis,
              size: 64,
              color: AppColors.primaryBlue,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Sélectionnez un niveau',
            style: AppTextStyles.h5.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Choisissez le niveau qui correspond\nle mieux à votre jeu',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLevelDetails(Map<String, dynamic> levelData) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Level badge
        Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryBlue, AppColors.primaryBlueDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBlue.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  '${levelData['level']}',
                  style: AppTextStyles.h4.copyWith(
                    color: AppColors.textOnPrimary,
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
                    'Niveau ${levelData['level']}',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    levelData['name'],
                    style: AppTextStyles.h5.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Description
        Container(
          padding: const EdgeInsets.all(20),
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
                    size: 20,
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
              const SizedBox(height: 12),
              Text(
                levelData['description'],
                style: AppTextStyles.bodyMedium.copyWith(
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),

        // Competition criteria (if available)
        if (levelData['criteria'] != null && levelData['criteria'].toString().isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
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
                    Icon(
                      Icons.emoji_events,
                      size: 20,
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
                const SizedBox(height: 12),
                Text(
                  levelData['criteria'],
                  style: AppTextStyles.bodySmall.copyWith(
                    height: 1.6,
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

  Widget _buildLevelGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemCount: _levels.length,
      itemBuilder: (context, index) {
        final level = _levels[index];
        final isSelected = _selectedLevel == level['level'];

        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedLevel = level['level'];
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
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? AppColors.primaryBlue : AppColors.border,
                width: isSelected ? 2 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primaryBlue.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${level['level']}',
                  style: AppTextStyles.h4.copyWith(
                    color: isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  level['name'].toString().split(' ').first,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: isSelected
                        ? AppColors.textOnPrimary.withValues(alpha: 0.9)
                        : AppColors.textSecondary,
                    fontSize: 9,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
