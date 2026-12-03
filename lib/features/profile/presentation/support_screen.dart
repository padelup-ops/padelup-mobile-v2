import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // FAQ Data List
  final List<Map<String, String>> _faqs = [
    {
      'question': 'Comment réserver un terrain ?',
      'answer': 'Rendez-vous sur l\'onglet "Clubs", choisissez le club de votre choix, puis appuyez sur le bouton "Réserver un terrain". Sélectionnez ensuite le créneau horaire souhaité et complétez les étapes de paiement.',
    },
    {
      'question': 'Comment annuler ou reporter une réservation ?',
      'answer': 'Vous pouvez annuler ou reporter votre réservation directement depuis votre profil, sous l\'onglet "Mes Réservations". Veuillez noter que l\'annulation gratuite est soumise aux conditions du club (généralement jusqu\'à 24h avant le match).',
    },
    {
      'question': 'Comment fonctionne le système de niveau ?',
      'answer': 'Le système de niveau de PadelUp s\'échelonne de 1 à 8. Votre niveau s\'ajuste automatiquement selon vos résultats de matchs déclarés, ainsi que par les évaluations anonymes de vos partenaires de jeu à la fin de chaque partie.',
    },
    {
      'question': 'Comment organiser un match public ?',
      'answer': 'Allez sur l\'onglet "Matchs", appuyez sur le bouton "+" en haut à droite, renseignez le club, le jour, l\'heure, le niveau requis et validez. Le match sera alors visible par toute la communauté PadelUp.',
    },
    {
      'question': 'Puis-je modifier mes informations personnelles ?',
      'answer': 'Oui, accédez à votre "Profil", puis appuyez sur le bouton "Modifier le profil" (ou l\'icône crayon). Vous pourrez y modifier votre nom, votre biographie, votre niveau indicatif ainsi que votre photo de profil.',
    },
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _filteredFaqs {
    if (_searchQuery.isEmpty) return _faqs;
    return _faqs
        .where((faq) =>
            faq['question']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            faq['answer']!.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Aide & Support', style: AppTextStyles.h5),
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
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search Banner
              Text(
                'Comment pouvons-nous vous aider ?',
                style: AppTextStyles.h5.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Rechercher une question, un mot-clé...',
                  hintStyle: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                  prefixIcon: const Icon(Icons.search, color: AppColors.primaryBlue),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: AppColors.textSecondary),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
                  ),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
              const SizedBox(height: 32),

              // Contact Channels
              Text(
                'Canaux de contact',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildContactCard(
                        icon: Icons.chat_bubble_outline,
                        title: 'WhatsApp',
                        subtitle: '+33 7 56 90 24 36',
                        color: Colors.green,
                        onTap: () async {
                          final whatsappUrl = Uri.parse('https://wa.me/33756902436');
                          try {
                            final success = await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
                            if (!success && mounted) {
                              AppSnackBar.error(
                                context,
                                "Impossible d'ouvrir WhatsApp. Vous pouvez nous écrire au +33 7 56 90 24 36.",
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              AppSnackBar.error(
                                context,
                                "Impossible d'ouvrir WhatsApp. Vous pouvez nous écrire au +33 7 56 90 24 36.",
                              );
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildContactCard(
                        icon: Icons.mail_outline,
                        title: 'E-mail Support',
                        subtitle: 'support@padel-up.io',
                        color: AppColors.primaryBlue,
                        onTap: () async {
                          final emailUrl = Uri.parse('mailto:support@padel-up.io?subject=Support%20PadelUp');
                          try {
                            final success = await launchUrl(emailUrl);
                            if (!success && mounted) {
                              AppSnackBar.error(
                                context,
                                "Impossible d'ouvrir votre messagerie. Vous pouvez nous écrire à support@padel-up.io.",
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              AppSnackBar.error(
                                context,
                                "Impossible d'ouvrir votre messagerie. Vous pouvez nous écrire à support@padel-up.io.",
                              );
                            }
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // FAQ Section
              Text(
                'Questions fréquentes',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _filteredFaqs.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32.0),
                        child: Text(
                          'Aucune réponse ne correspond à votre recherche.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _filteredFaqs.length,
                      itemBuilder: (context, index) {
                        return _buildFaqTile(_filteredFaqs[index]);
                      },
                    ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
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
                    color: color == AppColors.primaryBlue ? AppColors.black : color,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFaqTile(Map<String, String> faq) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
          ),
          child: ExpansionTile(
            title: Text(
              faq['question']!,
              style: AppTextStyles.bodyLarge.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            iconColor: AppColors.primaryBlue,
            collapsedIconColor: AppColors.textTertiary,
            childrenPadding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
            children: [
              Text(
                faq['answer']!,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
