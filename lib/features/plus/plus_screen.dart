import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../features/profile/presentation/about_screen.dart';
import '../../shared/widgets/custom_button.dart';
import 'padelup_plus.dart';

/// Ouvre l'écran PadelUp+. Renvoie vrai si la réservation auto est permise en sortant (abonné, ou réservations
/// offertes restantes).
Future<bool> showPlusScreen(BuildContext context, {String? reason}) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlusScreen(reason: reason)));
  return PadelUpPlus.instance.canAutobook;
}

/// Vérifie qu'une réservation auto est permise ; sinon montre PadelUp+. Vrai si on peut continuer.
Future<bool> ensureAutobook(BuildContext context) async {
  final plus = PadelUpPlus.instance;
  if (plus.enforced && plus.access == null) await plus.refresh();
  if (plus.canAutobook) return true;
  if (!context.mounted) return false;
  return showPlusScreen(context, reason: plus.access?.freeLabel);
}

/// PadelUp+ : la réservation auto sans limite, au mois ou à l'année. Les 3 premières réservations auto sont offertes ;
/// le reste de l'app reste gratuit.
class PlusScreen extends StatefulWidget {
  final String? reason;
  const PlusScreen({super.key, this.reason});

  @override
  State<PlusScreen> createState() => _PlusScreenState();
}

class _PlusScreenState extends State<PlusScreen> {
  final plus = PadelUpPlus.instance;
  String? _selected;
  bool _loading = true;

  static final _eula = Uri.parse('https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');
  static final _manage = Uri.parse('https://apps.apple.com/account/subscriptions');

  @override
  void initState() {
    super.initState();
    plus.lastError = null;
    Future.wait([plus.refresh(), plus.loadProducts()]).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // L'annuel est proposé d'abord : c'est le moins cher par mois.
        _selected ??= plus.products.where((p) => p.id.endsWith('annuel')).firstOrNull?.id ?? plus.products.firstOrNull?.id;
      });
    });
  }

  ProductDetails? _product(String suffix) => plus.products.where((p) => p.id.endsWith(suffix)).firstOrNull;

  /// « -33 % » : l'annuel comparé à 12 mois.
  String? get _yearlySaving {
    final m = _product('mensuel'), y = _product('annuel');
    if (m == null || y == null || m.rawPrice <= 0) return null;
    final saving = (1 - y.rawPrice / (12 * m.rawPrice)) * 100;
    return saving >= 5 ? '-${saving.round()} %' : null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: plus,
      builder: (context, _) {
        final access = plus.access;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            children: [
              Row(children: [
                Text('PadelUp', style: AppTextStyles.h3),
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                  child: Text('+', style: AppTextStyles.h4.copyWith(color: AppColors.textOnPrimary)),
                ),
              ]),
              const SizedBox(height: 6),
              Text('La réservation auto, sans limite.', style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              if (widget.reason != null && access?.subscribed != true) ...[
                _note(widget.reason!),
                const SizedBox(height: 16),
              ],
              _benefit(Icons.radar, 'Je guette les créneaux de tes clubs', 'Jour et nuit, et je te préviens dès qu\'un terrain se libère.'),
              _benefit(Icons.timer_outlined, 'Ouverture des réservations à la seconde', 'Pour les clubs qui ouvrent à heure fixe (J-7 à minuit…).'),
              _benefit(Icons.bolt, 'Réservation prête jusqu\'au paiement', 'Tu n\'as plus qu\'à payer, sur Playtomic ou Anybuddy.'),
              _benefit(Icons.favorite_border, 'Le reste reste gratuit',
                  'Créneaux libres, réservation assistée, « Comment réserver ici ? », matchs.'),
              const SizedBox(height: 8),
              if (access != null && !access.subscribed && widget.reason == null) ...[
                Text(access.freeLabel, style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 16),
              ],
              if (access?.subscribed == true) _subscribed(access!) else _offer(),
            ],
          ),
        );
      },
    );
  }

  Widget _subscribed(PlusAccess a) {
    final end = a.expiresAt == null ? '' : ' jusqu\'au ${DateFormat('d MMMM y', 'fr_FR').format(a.expiresAt!)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note('Tu es abonné à PadelUp+ (${a.yearly ? 'à l\'année' : 'au mois'})$end. Renouvelé automatiquement, '
            'sauf résiliation.'),
        const SizedBox(height: 16),
        CustomButton(text: 'Gérer mon abonnement', type: ButtonType.outline, onPressed: () => launchUrl(_manage, mode: LaunchMode.externalApplication)),
      ],
    );
  }

  Widget _offer() {
    if (_loading) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    if (plus.products.isEmpty) {
      return _note(plus.storeAvailable
          ? 'L\'abonnement n\'est pas encore en vente sur l\'App Store. Réessaie un peu plus tard.'
          : 'L\'App Store n\'est pas joignable pour le moment.');
    }
    final monthly = _product('mensuel'), yearly = _product('annuel');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (yearly != null)
          _plan(yearly, 'À l\'année', '${yearly.price} par an · soit ${_perMonth(yearly)} par mois', badge: _yearlySaving),
        if (monthly != null) _plan(monthly, 'Au mois', '${monthly.price} par mois'),
        const SizedBox(height: 8),
        if (plus.lastError != null) ...[
          Text(plus.lastError!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
          const SizedBox(height: 8),
        ],
        CustomButton(
          text: 'S\'abonner',
          isLoading: plus.purchasing,
          onPressed: plus.purchasing || _selected == null
              ? null
              : () => plus.buy(plus.products.firstWhere((p) => p.id == _selected)),
        ),
        const SizedBox(height: 4),
        CustomButton(text: 'Restaurer mes achats', type: ButtonType.text, onPressed: plus.purchasing ? null : plus.restore),
        const SizedBox(height: 12),
        Text(
          'Abonnement renouvelé automatiquement au même prix, sauf résiliation au moins 24 h avant la fin de la période, '
          'dans les réglages de ton compte Apple. Le paiement est débité sur ton compte Apple à la confirmation de l\'achat.',
          style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 16, children: [
          TextButton(
            onPressed: () => launchUrl(_eula, mode: LaunchMode.externalApplication),
            child: Text('Conditions d\'utilisation', style: AppTextStyles.caption),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
            child: Text('Confidentialité', style: AppTextStyles.caption),
          ),
        ]),
      ],
    );
  }

  String _perMonth(ProductDetails p) {
    final perMonth = p.rawPrice / 12;
    try {
      return NumberFormat.simpleCurrency(locale: 'fr_FR', name: p.currencyCode).format(perMonth);
    } catch (_) {
      return perMonth.toStringAsFixed(2);
    }
  }

  Widget _plan(ProductDetails p, String title, String subtitle, {String? badge}) {
    final selected = _selected == p.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _selected = p.id),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected ? AppColors.primary.withValues(alpha: 0.12) : AppColors.surface,
            border: Border.all(color: selected ? AppColors.textPrimary : AppColors.border, width: selected ? 2 : 1),
          ),
          child: Row(children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.textPrimary : AppColors.textTertiary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppTextStyles.labelLarge),
                Text(subtitle, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
              ]),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                child: Text(badge, style: AppTextStyles.labelSmall.copyWith(color: AppColors.textOnPrimary)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _benefit(IconData icon, String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.chipBackground, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 20, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppTextStyles.labelLarge),
              Text(subtitle, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
            ]),
          ),
        ]),
      );

  Widget _note(String text) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: AppTextStyles.bodyMedium),
      );
}

/// Ligne « PadelUp+ » de l'écran Réservation auto : réservations offertes restantes, ou abonnement en cours.
class PlusStatusTile extends StatelessWidget {
  const PlusStatusTile({super.key});

  @override
  Widget build(BuildContext context) {
    final plus = PadelUpPlus.instance;
    return ListenableBuilder(
      listenable: plus,
      builder: (context, _) {
        final a = plus.access;
        if (!plus.enforced || a == null) return const SizedBox.shrink();
        final text = a.subscribed ? 'PadelUp+ actif : réservation auto sans limite' : a.freeLabel;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Material(
            color: a.subscribed ? AppColors.primary.withValues(alpha: 0.15) : AppColors.inputFill,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => showPlusScreen(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Icon(a.subscribed ? Icons.verified : Icons.bolt, size: 20, color: AppColors.textPrimary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: AppTextStyles.labelMedium)),
                  if (!a.subscribed) Text('PadelUp+', style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w800)),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
