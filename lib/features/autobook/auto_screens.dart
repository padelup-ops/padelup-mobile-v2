import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/custom_button.dart';
import '../booking/booking_models.dart';
import '../booking/club_links.dart';
import '../booking/session_keeper.dart';
import '../zone/zone_clubs.dart';
import 'auto_engine.dart';
import 'auto_rule.dart';
import '../plus/padelup_plus.dart';
import '../plus/plus_screen.dart';

/// « Réservation auto » : les règles en veille, leur état, les comptes Playtomic / Anybuddy et les parties réservées.
class AutoBookingScreen extends StatelessWidget {
  const AutoBookingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final engine = AutoBookingEngine.instance;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Réservation auto', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Vérifier maintenant',
            onPressed: () => engine.runAll(force: true),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: engine,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Choisis un club, tes jours et ton moment : je surveille ses créneaux et je te préviens dès qu\'un terrain se '
              'libère. Je peux aussi ouvrir la réservation tout seul : tu n\'as plus qu\'à payer.',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            const PlusStatusTile(),
            if (engine.snipe != null) _SnipeCard(snipe: engine.snipe!),
            if (engine.nextMatch != null) _NextMatchCard(match: engine.nextMatch!),
            Text('En veille', style: AppTextStyles.h6),
            const SizedBox(height: 8),
            if (engine.rules.isEmpty) _Empty() else for (final r in engine.rules) _RuleCard(rule: r),
            const SizedBox(height: 24),
            Text('Tes comptes', style: AppTextStyles.h6),
            const SizedBox(height: 8),
            _AccountTile(provider: BookingProvider.playtomic),
            _AccountTile(provider: BookingProvider.anybuddy),
            const SizedBox(height: 8),
            Text(
              'Tu te connectes sur leur site, dans l\'app : ton mot de passe ne passe jamais par PadelUp. Ta connexion reste '
              'gardée sur ton téléphone (ce que le site a posé, chiffré). App fermée, iOS réveille PadelUp de temps en temps '
              'pour guetter et te prévenir (sauf si tu fermes l\'app en la balayant). Pour un club qui ouvre ses créneaux à '
              'heure fixe, une alarme sonne une minute avant : ouvre l\'app, je lis à la seconde près.',
              style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(Icons.bolt, color: AppColors.primaryBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Aucune règle pour l\'instant. Ouvre un club sur la carte (onglet Explorer), puis « Réservation auto ».',
              style: AppTextStyles.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ouverture des réservations dans les 3 minutes : compte à rebours, puis lecture à la seconde.
class _SnipeCard extends StatefulWidget {
  final Snipe snipe;
  const _SnipeCard({required this.snipe});

  @override
  State<_SnipeCard> createState() => _SnipeCardState();
}

class _SnipeCardState extends State<_SnipeCard> {
  late final Stream<int> _tick = Stream.periodic(const Duration(seconds: 1), (i) => i);

  @override
  Widget build(BuildContext context) {
    final s = widget.snipe;
    return StreamBuilder<int>(
      stream: _tick,
      builder: (context, _) {
        final left = s.release.difference(DateTime.now());
        final (icon, title, line) = switch (s.phase) {
          SnipePhase.waiting => (
            Icons.timer_outlined,
            'Ouverture dans ${left.isNegative ? '0:00' : '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'}',
            'Les créneaux du ${DateFormat('EEEE d MMM', 'fr_FR').format(s.day)} ouvrent à ${DateFormat('HH:mm').format(s.release)}. '
                'Garde l\'app ouverte : je lis à l\'heure pile.',
          ),
          SnipePhase.scanning => (
            Icons.radar,
            'C\'est l\'heure : je lis… (${s.attempt})',
            'Je cherche ton créneau à la seconde près.',
          ),
          SnipePhase.found => (
            Icons.check_circle,
            'Trouvé : ${s.found}',
            'Je t\'ouvre la réservation : tu n\'as plus qu\'à payer.',
          ),
          SnipePhase.missed => (
            Icons.hourglass_empty,
            'Rien à l\'ouverture',
            'Je continue de guetter et je te préviens.',
          ),
          SnipePhase.blocked => (
            Icons.pause_circle_outline,
            'Arrêté',
            'La plateforme limite les lectures : je ne force pas.',
          ),
        };
        return Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primaryBlue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.clubName, style: AppTextStyles.labelMedium.copyWith(color: AppColors.primaryBlue)),
                    Text(title, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                    Text(line, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: AutoBookingEngine.instance.cancelSnipe),
            ],
          ),
        );
      },
    );
  }
}

class _NextMatchCard extends StatelessWidget {
  final BookedMatch match;
  const _NextMatchCard({required this.match});

  @override
  Widget build(BuildContext context) {
    final when = DateFormat("EEEE d MMMM 'à' HH:mm", 'fr_FR').format(match.start.toLocal());
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.courtBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.courtGreen.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available, color: AppColors.courtGreen),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Prochaine partie', style: AppTextStyles.labelMedium.copyWith(color: AppColors.courtGreen)),
                Text(match.clubName, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  '$when${match.duration > 0 ? ' · ${match.duration} min' : ''}${match.price.isEmpty ? '' : ' · ${match.price}'}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
                if (match.splitLabel != null)
                  Text(match.splitLabel!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.courtGreen)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  final AutoRule rule;
  const _RuleCard({required this.rule});

  @override
  Widget build(BuildContext context) {
    final engine = AutoBookingEngine.instance;
    final paused = !rule.active || rule.isExhausted;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showRuleEditor(context, existing: rule),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt, color: paused ? AppColors.textTertiary : AppColors.primaryBlue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(rule.clubName, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    Switch(
                      value: rule.active && !rule.isExhausted,
                      activeThumbColor: AppColors.primaryBlue,
                      onChanged: (v) {
                        rule.active = v;
                        if (v && rule.isExhausted) rule.bookingsMade = 0;
                        engine.updateRule(rule);
                      },
                    ),
                  ],
                ),
                Text(
                  rule.assisted
                      ? '${rule.summary} · réservation assistée · rappel ${rule.releaseLabel ?? ''}'
                      : '${rule.summary} · sur ${rule.provider!.label}${rule.hasRelease ? ' · ouverture ${rule.releaseLabel}' : ''}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Text(
                  rule.isExhausted ? 'Réservé : règle terminée.' : rule.lastStatus,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary),
                ),
                if (rule.assisted && rule.active && !rule.isExhausted && rule.upcomingReleases(limit: 1).isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      icon: const Icon(Icons.call_made, size: 16, color: AppColors.primaryBlue),
                      label: Text(
                        'Réserver maintenant',
                        style: AppTextStyles.labelMedium.copyWith(color: AppColors.primaryBlue),
                      ),
                      onPressed: () => engine.openAssisted(rule, rule.upcomingReleases(limit: 1).first.day),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Comment joindre un club sans Playtomic ni Anybuddy (réservation assistée), et quand il ouvre ses réservations.
typedef AssistedContact = ({String url, String phone, String email, int? releaseDays, int? releaseMinutes});

/// Crée (depuis la fiche d'un club relié, ou en réservation assistée avec [assisted]) ou modifie une règle.
Future<void> showRuleEditor(
  BuildContext context, {
  AutoRule? existing,
  ZoneClub? club,
  ClubLink? link,
  AssistedContact? assisted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _RuleEditor(existing: existing, club: club, link: link, assisted: assisted),
  );
}

class _RuleEditor extends StatefulWidget {
  final AutoRule? existing;
  final ZoneClub? club;
  final ClubLink? link;
  final AssistedContact? assisted;
  const _RuleEditor({this.existing, this.club, this.link, this.assisted});

  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  late Set<int> _days;
  late PlayMoment _moment;
  late int _duration;
  late bool _autoOpen;
  late bool _everyWeek;
  double? _maxPrice;
  late bool _release;
  late int _releaseDays;
  late int _releaseMinutes;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _days = r?.weekdays.toSet() ?? {1, 2, 3, 4, 5};
    _moment = r == null
        ? PlayMoment.evening
        : PlayMoment.values.firstWhere((m) => m.range == (r.timeFrom, r.timeTo), orElse: () => PlayMoment.evening);
    _duration = (r?.durations.isNotEmpty ?? false) ? r!.durations.first : 90;
    _autoOpen = r?.autoOpen ?? true;
    _everyWeek = (r?.maxBookings ?? 1) == 0;
    _maxPrice = r?.maxPrice;
    _release = r?.hasRelease ?? false;
    _releaseDays = r?.releaseDays ?? 7;
    _releaseMinutes = r?.releaseMinutes ?? 0;
    if (_assisted) {
      // Rappel : à l'ouverture des réservations du club si un joueur l'a indiquée, sinon 2 jours avant à 10:00.
      final a = widget.assisted;
      _release = true;
      _releaseDays = r?.releaseDays ?? a?.releaseDays ?? 2;
      _releaseMinutes = r?.releaseMinutes ?? a?.releaseMinutes ?? 10 * 60;
      if (_releaseDays < 1) _releaseDays = 1;
    }
  }

  bool get _assisted => widget.existing?.assisted ?? (widget.link == null && widget.assisted != null);

  String get _clubName => widget.existing?.clubName ?? widget.club?.displayName ?? '';

  Future<void> _save() async {
    final engine = AutoBookingEngine.instance;
    final (from, to) = _moment.range;
    final r = widget.existing;
    if (r != null) {
      r
        ..weekdays = _days
        ..timeFrom = from
        ..timeTo = to
        ..durations = [_duration]
        ..autoOpen = _autoOpen
        ..maxBookings = _everyWeek ? 0 : 1
        ..maxPrice = _maxPrice
        ..releaseDays = _release ? _releaseDays : null
        ..releaseMinutes = _release ? _releaseMinutes : null
        ..daysAhead = _release && _releaseDays > 7 ? _releaseDays : 7
        ..active = true;
      await engine.updateRule(r);
    } else {
      final link = widget.link;
      final contact = widget.assisted;
      // Réservation auto (pas assistée) : abonnement PadelUp+ ou réservations offertes restantes.
      if (link != null && !await ensureAutobook(context)) return;
      await engine.addRule(
        AutoRule(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          clubId: widget.club!.id,
          clubName: widget.club!.displayName,
          provider: link?.provider,
          clubKey: link?.key ?? '',
          pageSlug: link?.slug ?? '',
          contactUrl: link == null ? contact?.url ?? '' : '',
          contactPhone: link == null ? contact?.phone ?? '' : '',
          contactEmail: link == null ? contact?.email ?? '' : '',
          weekdays: _days,
          timeFrom: from,
          timeTo: to,
          durations: [_duration],
          autoOpen: _autoOpen,
          maxBookings: _everyWeek ? 0 : 1,
          maxPrice: _maxPrice,
          releaseDays: _release ? _releaseDays : null,
          releaseMinutes: _release ? _releaseMinutes : null,
          daysAhead: _release && _releaseDays > 7 ? _releaseDays : 7,
        ),
      );
    }
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _assisted
                ? 'Réservation assistée : je te préviens J-$_releaseDays à ${AutoRule.hhmm(_releaseMinutes)} pour $_clubName.'
                : 'Réservation auto en veille pour $_clubName.',
          ),
          backgroundColor: AppColors.secondary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const names = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(_assisted ? 'Réservation assistée' : 'Réservation auto', style: AppTextStyles.h5),
            Text(_clubName, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
            if (_assisted) ...[
              const SizedBox(height: 8),
              Text(
                'Ce club n\'est ni sur Playtomic ni sur Anybuddy : je ne peux pas lire ses créneaux. Je te préviens au '
                'bon moment avec son site, son numéro ou un message déjà rédigé ; tu réserves en quelques secondes.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 20),
            Text('Quels jours ?', style: AppTextStyles.labelLarge),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var d = 1; d <= 7; d++)
                  GestureDetector(
                    onTap: () =>
                        setState(() => _days.contains(d) ? (_days.length > 1 ? _days.remove(d) : null) : _days.add(d)),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: _days.contains(d) ? AppColors.primaryBlue : AppColors.divider,
                      child: Text(
                        names[d - 1],
                        style: TextStyle(
                          color: _days.contains(d) ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Quel moment ?', style: AppTextStyles.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in PlayMoment.values)
                  ChoiceChip(
                    label: Text('${m.label} (${AutoRule.hhmm(m.range.$1)}–${AutoRule.hhmm(m.range.$2)})'),
                    selected: _moment == m,
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(color: _moment == m ? Colors.white : AppColors.textPrimary),
                    onSelected: (_) => setState(() => _moment = m),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Combien de temps ?', style: AppTextStyles.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final d in const [60, 90, 120])
                  ChoiceChip(
                    label: Text('$d min'),
                    selected: _duration == d,
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(color: _duration == d ? Colors.white : AppColors.textPrimary),
                    onSelected: (_) => setState(() => _duration = d),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_assisted)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Quand te prévenir ?', style: AppTextStyles.labelLarge),
              )
            else
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _release,
                activeThumbColor: AppColors.primaryBlue,
                title: Text('Le club ouvre ses créneaux à heure fixe', style: AppTextStyles.bodyMedium),
                subtitle: Text(
                  _release
                      ? 'J-$_releaseDays à ${AutoRule.hhmm(_releaseMinutes)} : alarme une minute avant, je lis à l\'heure pile.'
                      : 'Par exemple 7 jours avant, à minuit : je mets une alarme et je suis prêt à la seconde.',
                  style: AppTextStyles.caption,
                ),
                onChanged: (v) => setState(() => _release = v),
              ),
            if (_release)
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _releaseDays > 1 ? () => setState(() => _releaseDays--) : null,
                  ),
                  Text('J-$_releaseDays', style: AppTextStyles.labelLarge),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _releaseDays < 21 ? () => setState(() => _releaseDays++) : null,
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('à ${AutoRule.hhmm(_releaseMinutes)}'),
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: _releaseMinutes ~/ 60, minute: _releaseMinutes % 60),
                      );
                      if (t != null) setState(() => _releaseMinutes = t.hour * 60 + t.minute);
                    },
                  ),
                ],
              ),
            if (!_assisted)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoOpen,
                activeThumbColor: AppColors.primaryBlue,
                title: Text('Ouvrir la réservation tout seul', style: AppTextStyles.bodyMedium),
                subtitle: Text(
                  'Quand l\'app est ouverte : j\'amène la page jusqu\'au paiement.',
                  style: AppTextStyles.caption,
                ),
                onChanged: (v) => setState(() => _autoOpen = v),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _everyWeek,
              activeThumbColor: AppColors.primaryBlue,
              title: Text('Toutes les semaines', style: AppTextStyles.bodyMedium),
              subtitle: Text(
                _everyWeek ? 'Je continue après chaque réservation.' : 'Je m\'arrête après une réservation.',
                style: AppTextStyles.caption,
              ),
              onChanged: (v) => setState(() => _everyWeek = v),
            ),
            const SizedBox(height: 12),
            CustomButton(text: widget.existing == null ? 'Mettre en veille' : 'Enregistrer', onPressed: _save),
            if (widget.existing != null) ...[
              const SizedBox(height: 8),
              CustomButton(
                text: 'Supprimer la règle',
                type: ButtonType.text,
                onPressed: () async {
                  await AutoBookingEngine.instance.removeRule(widget.existing!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccountTile extends StatefulWidget {
  final BookingProvider provider;
  const _AccountTile({required this.provider});

  @override
  State<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends State<_AccountTile> {
  BookingProvider get provider => widget.provider;

  String get _url => provider == BookingProvider.playtomic
      ? 'https://app.playtomic.com/login'
      : 'https://www.anybuddyapp.com/fr/login';

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AccountWebScreen(title: 'Connexion ${provider.label}', url: _url, provider: provider),
              ),
            );
            if (mounted) setState(() {});
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                  child: Text(
                    provider.label[0],
                    style: const TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(provider.label, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        SessionKeeper.has(provider)
                            ? 'Connecté : la réservation s\'ouvre déjà connectée'
                            : 'Se connecter une fois : la réservation s\'ouvre ensuite déjà connectée',
                        style: AppTextStyles.caption.copyWith(
                          color: SessionKeeper.has(provider) ? AppColors.courtGreen : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  SessionKeeper.has(provider) ? Icons.check_circle : Icons.arrow_forward_ios,
                  color: SessionKeeper.has(provider) ? AppColors.courtGreen : AppColors.textTertiary,
                  size: SessionKeeper.has(provider) ? 20 : 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le site de la plateforme ouvert dans l'app, pour s'y connecter (même stockage que les pages de réservation).
/// « Continuer avec Apple » et autres fenêtres s'ouvrent par-dessus, reliées à la page.
class AccountWebScreen extends StatefulWidget {
  final String title;
  final String url;
  final BookingProvider? provider;
  const AccountWebScreen({super.key, required this.title, required this.url, this.provider});

  @override
  State<AccountWebScreen> createState() => _AccountWebScreenState();
}

class _AccountWebScreenState extends State<AccountWebScreen> {
  InAppWebViewController? _web;

  /// Connexion repérée sur la page : on garde la session (cookies et stockage posés par le site, jamais le mot de passe).
  Future<void> _keepSession() async {
    final p = widget.provider;
    if (p == null) return;
    if (await SessionKeeper.detect(p, _web)) await SessionKeeper.save(p, _web);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: AppTextStyles.h6),
        backgroundColor: AppColors.surface,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () async {
              await _keepSession();
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Terminé'),
          ),
        ],
      ),
      body: InAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(widget.url)),
        initialUserScripts: UnmodifiableListView([if (SessionKeeper.storageScript() case final keep?) keep]),
        onWebViewCreated: (c) => _web = c,
        onLoadStop: (c, url) => _keepSession(),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          javaScriptCanOpenWindowsAutomatically: true,
          supportMultipleWindows: true,
          sharedCookiesEnabled: true,
        ),
        onCreateWindow: (c, action) async {
          await showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (sheet) => SizedBox(
              height: MediaQuery.of(context).size.height * 0.85,
              child: Column(
                children: [
                  if (action.request.url?.host.contains('google.') ?? false)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Google refuse souvent sa connexion à l\'intérieur d\'une autre app. Si ça bloque, ferme cette fenêtre '
                        'et choisis Apple ou ton e-mail.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  Expanded(
                    child: InAppWebView(
                      windowId: action.windowId,
                      onCloseWindow: (w) => Navigator.of(sheet).maybePop(),
                    ),
                  ),
                ],
              ),
            ),
          );
          return true;
        },
      ),
    );
  }
}

/// Accueil : carte « Réservation auto », faite pour se voir (fond noir, éclair vert citron).
/// Animée : halo qui pulse autour de l'éclair, reflet qui traverse la carte, lueur verte, point « en veille » qui
/// clignote, flèche qui invite à toucher. Tout s'arrête quand le téléphone demande moins de mouvements.
class AutoBookingHomeCard extends StatefulWidget {
  const AutoBookingHomeCard({super.key});

  @override
  State<AutoBookingHomeCard> createState() => _AutoBookingHomeCardState();
}

class _AutoBookingHomeCardState extends State<AutoBookingHomeCard> with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  /// Petite pulsation (0 → 1 → 0) au début de chaque demi-cycle, quand un halo part de l'éclair.
  static double bump(double v) {
    final p = (v * 2) % 1;
    return p < 0.16 ? math.sin(math.pi * p / 0.16) : 0;
  }

  void _open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AutoBookingScreen()));

  @override
  Widget build(BuildContext context) {
    final engine = AutoBookingEngine.instance;
    final plus = PadelUpPlus.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([engine, plus]),
      builder: (context, _) {
        final active = engine.rules.where((r) => r.active && !r.isExhausted).length;
        final next = engine.nextMatch;
        final snipe = engine.snipe;
        final ready = snipe != null && snipe.phase == SnipePhase.waiting;
        final idle = !ready && next == null && active == 0;
        final (String badge, String line) = ready
            ? (
                'PRÊT',
                'Ouverture à ${DateFormat('HH:mm').format(snipe.release)} chez ${snipe.clubName} : je suis prêt.',
              )
            : next != null
            ? (
                'RÉSERVÉ',
                'Prochaine partie : ${next.clubName}, ${DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(next.start.toLocal())}',
              )
            : active > 0
            ? (
                'EN VEILLE',
                '$active règle${active > 1 ? 's' : ''} en veille : je te préviens dès qu\'un terrain se libère.',
              )
            : ('NOUVEAU', 'Choisis un club et ton créneau : je surveille et je réserve pour toi.');
        final access = plus.access;
        final free = plus.enforced && access != null && !access.subscribed ? access.freeLeft : 0;
        final watching = active > 0 || ready;

        final content = Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _BoltBeacon(beat: _beat, still: _still),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Réservation auto',
                              style: AppTextStyles.bodyLarge.copyWith(
                                color: AppColors.textOnDark,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            _StateBadge(label: badge, live: watching, beat: _beat, still: _still),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          line,
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textOnDark.withValues(alpha: 0.75)),
                        ),
                      ],
                    ),
                  ),
                  if (!idle) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(color: AppColors.primaryLime, shape: BoxShape.circle),
                      child: _Nudge(
                        beat: _beat,
                        still: _still,
                        child: const Icon(Icons.arrow_forward, color: AppColors.textOnPrimary, size: 20),
                      ),
                    ),
                  ],
                ],
              ),
              if (idle) ...[
                const SizedBox(height: 14),
                Container(
                  height: 46,
                  decoration: BoxDecoration(color: AppColors.primaryLime, borderRadius: BorderRadius.circular(23)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'Activer la réservation auto',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Nudge(
                        beat: _beat,
                        still: _still,
                        child: const Icon(Icons.arrow_forward, color: AppColors.textOnPrimary, size: 20),
                      ),
                    ],
                  ),
                ),
              ],
              if (free > 0) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.card_giftcard, color: AppColors.primaryLime, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        free == 1 ? '1 réservation auto offerte' : '$free réservations auto offertes',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.primaryLime,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );

        final card = RepaintBoundary(
          child: Material(
            color: AppColors.black,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _open,
              splashColor: AppColors.primaryLime.withValues(alpha: 0.18),
              highlightColor: AppColors.primaryLime.withValues(alpha: 0.06),
              child: Stack(
                children: [
                  // Grand éclair en filigrane dans le coin.
                  Positioned(
                    right: -18,
                    bottom: -36,
                    child: Transform.rotate(
                      angle: -0.25,
                      child: Icon(Icons.bolt, size: 150, color: AppColors.primaryLime.withValues(alpha: 0.12)),
                    ),
                  ),
                  content,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _SheenPainter(_beat, still: _still)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Semantics(
            button: true,
            label: 'Réservation auto, $badge. $line',
            excludeSemantics: true,
            child: AnimatedBuilder(
              animation: _beat,
              builder: (context, child) {
                final glow = _still ? 0.5 : 0.5 + 0.5 * math.sin(2 * math.pi * _beat.value);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.primaryLime.withValues(alpha: 0.35 + 0.35 * glow)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryLime.withValues(alpha: 0.16 + 0.22 * glow),
                        blurRadius: 14 + 10 * glow,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: card,
            ),
          ),
        );
      },
    );
  }
}

/// Éclair vert citron dans un rond, avec deux halos qui partent en continu (comme un radar) et un petit battement.
class _BoltBeacon extends StatelessWidget {
  const _BoltBeacon({required this.beat, required this.still});

  final Animation<double> beat;
  final bool still;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      height: 60,
      child: CustomPaint(
        painter: _HaloPainter(beat, still: still),
        child: Center(
          child: AnimatedBuilder(
            animation: beat,
            builder: (context, child) =>
                Transform.scale(scale: still ? 1 : 1 + 0.12 * _AutoBookingHomeCardState.bump(beat.value), child: child),
            child: Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(color: AppColors.primaryLime, shape: BoxShape.circle),
              child: const Icon(Icons.bolt, color: AppColors.textOnPrimary, size: 30),
            ),
          ),
        ),
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter(this.beat, {required this.still}) : super(repaint: beat);

  final Animation<double> beat;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()..style = PaintingStyle.stroke;
    if (still) {
      paint
        ..strokeWidth = 2
        ..color = AppColors.primaryLime.withValues(alpha: 0.35);
      canvas.drawCircle(c, 27, paint);
      return;
    }
    for (final shift in const [0.0, 0.5]) {
      final p = Curves.easeOut.transform((beat.value + shift) % 1);
      paint
        ..strokeWidth = 3 - 2 * p
        ..color = AppColors.primaryLime.withValues(alpha: 0.6 * (1 - p));
      canvas.drawCircle(c, 23 + 9 * p, paint);
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.still != still || old.beat != beat;
}

/// Reflet clair qui traverse la carte en diagonale au début de chaque cycle.
class _SheenPainter extends CustomPainter {
  _SheenPainter(this.beat, {required this.still}) : super(repaint: beat);

  final Animation<double> beat;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    if (still || beat.value > 0.4) return;
    final t = Curves.easeInOut.transform(beat.value / 0.4);
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0),
        ],
        stops: const [0.4, 0.5, 0.6],
        transform: _SlideGradient(-1.2 + 2.4 * t),
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_SheenPainter old) => old.still != still || old.beat != beat;
}

/// Décale le dégradé du reflet sur la largeur de la carte.
class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.dx);

  final double dx;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * dx, 0, 0);
}

/// Pastille d'état (NOUVEAU, EN VEILLE, PRÊT, RÉSERVÉ), avec un point qui clignote quand une surveillance tourne.
class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.label, required this.live, required this.beat, required this.still});

  final String label;
  final bool live;
  final Animation<double> beat;
  final bool still;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: AppColors.primaryLime, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live) ...[
            AnimatedBuilder(
              animation: beat,
              builder: (context, child) => Opacity(
                opacity: still ? 1 : 0.3 + 0.7 * (0.5 + 0.5 * math.cos(4 * math.pi * beat.value)),
                child: child,
              ),
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(color: AppColors.textOnPrimary, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textOnPrimary,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flèche qui avance un peu à chaque battement (« touche-moi »).
class _Nudge extends StatelessWidget {
  const _Nudge({required this.beat, required this.still, required this.child});

  final Animation<double> beat;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (still) return child;
    return AnimatedBuilder(
      animation: beat,
      builder: (context, child) =>
          Transform.translate(offset: Offset(4 * _AutoBookingHomeCardState.bump(beat.value), 0), child: child),
      child: child,
    );
  }
}
