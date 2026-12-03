import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import 'support_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('À propos', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              // App Logo / Icon representation
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryBlue, AppColors.primaryBlueDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.sports_tennis,
                    color: Colors.white,
                    size: 56,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'PadelUp',
                style: AppTextStyles.h3.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Version 1.0.0 (Build 100)',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),
              // App Description
              Text(
                'PadelUp est la plateforme ultime pour les passionnés de Padel. Rejoignez une communauté grandissante de joueurs, réservez des terrains dans les meilleurs clubs partenaires et trouvez instantanément des partenaires de votre niveau pour des parties mémorables.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),
              
              // Features list
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Fonctionnalités clés',
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 16),
              _buildFeatureCard(
                icon: Icons.people_alt_outlined,
                title: 'Matchmaking intelligent',
                description: 'Rejoignez des parties publiques créées par d\'autres joueurs ou organisez les vôtres selon votre niveau.',
              ),
              _buildFeatureCard(
                icon: Icons.trending_up_outlined,
                title: 'Progression de niveau',
                description: 'Suivez vos statistiques détaillées de match, évaluez vos compétences et passez aux divisions supérieures.',
              ),
              _buildFeatureCard(
                icon: Icons.emoji_events_outlined,
                title: 'Défis & Succès',
                description: 'Débloquez des badges uniques, remportez des défis communautaires et devenez la légende locale.',
              ),
              
              const SizedBox(height: 24),
              const Divider(color: AppColors.divider),
              const SizedBox(height: 24),
              
              // Links section
              _buildLinkTile(
                context,
                title: 'Conditions Générales d\'Utilisation',
                onTap: () => _showTermsModal(context),
              ),
              _buildLinkTile(
                context,
                title: 'Politique de Confidentialité',
                onTap: () => _showPrivacyModal(context),
              ),
              _buildLinkTile(
                context,
                title: 'Nous contacter',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const SupportScreen(),
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 40),
              // Footer text
              Text(
                '© 2026 PadelUp SAS. Tous droits réservés.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              Text(
                'Fait avec 🎾 pour les passionnés de Padel.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: AppColors.black,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkTile(
    BuildContext context, {
    required String title,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          title: Text(
            title,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios,
            size: 14,
            color: AppColors.textTertiary,
          ),
          onTap: onTap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  void _showTermsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildLegalModal(
        title: 'Conditions Générales d\'Utilisation',
        content: '''
Bienvenue sur PadelUp ! Les présentes Conditions Générales d'Utilisation régissent votre utilisation de notre application mobile de réservation de terrains de padel et de mise en relation de joueurs.

1. ACCEPTATION DES CONDITIONS
En créant un compte sur PadelUp, vous acceptez sans réserve les présentes conditions. Si vous ne les acceptez pas, veuillez ne pas utiliser l'application.

2. INSCRIPTION ET COMPTE
Pour accéder aux fonctionnalités de PadelUp, vous devez créer un compte en fournissant des informations exactes et complètes. Vous êtes responsable du maintien de la confidentialité de vos identifiants.

3. RÉSERVATIONS ET ANNULATIONS
PadelUp facilite la mise en relation avec des clubs partenaires et la création de matchs. Chaque réservation effectuée est soumise aux règles de réservation et d'annulation spécifiques du club hôte concerné.

4. CHARTE DE BONNE CONDUITE
PadelUp encourage la convivialité et le respect mutuel. Les joueurs s'engagent à faire preuve de fair-play sur le terrain et de respect dans tous les échanges au sein de la communauté. Tout comportement inapproprié ou abusif pourra entraîner la suspension immédiate du compte.

5. RESPONSABILITÉ
PadelUp s'efforce de fournir un service de qualité mais ne saurait être tenu responsable des désaccords entre joueurs, des blessures survenues lors d'un match ou des dysfonctionnements imputables aux clubs hôtes.
''',
      ),
    );
  }

  void _showPrivacyModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildLegalModal(
        title: 'Politique de Confidentialité',
        content: '''
Chez PadelUp, la protection de vos données personnelles est notre priorité absolue. Cette politique détaille comment nous collectons, utilisons et protégeons vos informations.

1. COLLECTE DES DONNÉES
Nous collectons les données strictement nécessaires au bon fonctionnement de l'application :
• Informations de profil : Nom d'utilisateur, adresse e-mail, niveau de jeu, photo de profil.
• Données de géolocalisation : Nécessaires uniquement pour vous proposer les clubs et les matchs de padel les plus proches de vous.

2. UTILISATION DES DONNÉES
Vos données personnelles sont utilisées exclusivement pour :
• Gérer votre profil et vos réservations de terrains.
• Faciliter la mise en relation avec d'autres joueurs à proximité.
• Améliorer l'ergonomie et la qualité technique de PadelUp.

3. PARTAGE DES DONNÉES
PadelUp ne vend, ne loue et ne partage jamais vos données personnelles avec des tiers à des fins publicitaires. Vos informations de profil de joueur (comme votre prénom et votre niveau) ne sont visibles que par les autres utilisateurs de la plateforme dans le but de créer des matchs.

4. SÉCURITÉ
Nous mettons en œuvre des mesures de sécurité rigoureuses pour protéger vos données contre tout accès non autorisé, altération ou perte.

5. VOS DROITS (RGPD)
Conformément à la réglementation en vigueur, vous disposez d'un droit d'accès, de rectification et de suppression totale de vos données. Vous pouvez exercer ce droit directement depuis les paramètres de votre compte ou en nous contactant.
''',
      ),
    );
  }

  Widget _buildLegalModal({required String title, required String content}) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Pull Handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.h4.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Scrollable Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      content,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.textPrimary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    CustomButton(
                      text: 'J\'ai lu et compris',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
