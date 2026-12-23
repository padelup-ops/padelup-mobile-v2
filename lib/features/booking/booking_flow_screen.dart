import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/padel_court_3d.dart';
import '../autobook/auto_engine.dart';
import 'anybuddy_api.dart';
import 'assistant_js.dart';
import 'booking_models.dart';
import 'playtomic_api.dart';
import 'session_keeper.dart';

/// Ce que l'assistant doit choisir sur la page, et de quoi afficher la réservation une fois payée.
class BookingTarget {
  final BookingSlot slot;
  final String clubName;

  /// Page du club : Playtomic playtomic.com/clubs/<slug>, Anybuddy /fr/club/<slug>.
  final String pageSlug;

  /// La règle de réservation auto qui a trouvé ce créneau (elle comptera la réservation une fois payée).
  final String? ruleId;
  const BookingTarget({required this.slot, required this.clubName, required this.pageSlug, this.ruleId});

  String get time => slot.localTime;
}

/// Réserver un créneau Playtomic ou Anybuddy : la page de la plateforme est préparée en coulisses (créneau, durée,
/// terrain, « Valider »…) puis s'affiche directement sur le paiement. L'assistant ne touche jamais « Payer » : c'est
/// le joueur qui paie. S'il coince, la page s'affiche là où il en est, avec un journal à copier.
class BookingFlowScreen extends StatefulWidget {
  final BookingTarget target;
  const BookingFlowScreen({super.key, required this.target});

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  InAppWebViewController? _web;
  bool _revealed = false;
  bool _reachedPayment = false;
  bool _needsLogin = false;
  bool _failed = false;
  bool _confirmed = false;
  int _stage = 0; // 0 page · 1 créneau · 2 durée · 3 étapes · 4 paiement
  String _status = 'Je prépare ta réservation…';
  final List<String> _trace = [];
  final DateTime _t0 = DateTime.now();
  bool _cancelled = false;
  bool _sawPayment = false;
  bool _started = false;

  /// Anybuddy : l'assistant a choisi « Payer ma part » (chacun paie la sienne sur Anybuddy).
  bool _paidShare = false;

  /// Montant du bouton de paiement (« Payer 36 € »), pour le partage des frais.
  double? _payAmount;

  /// Après confirmation, retour sur la page Anybuddy pour inviter les partenaires (chacun y paie sa part).
  bool _backToPage = false;

  /// Partage des frais, sur l'écran « réservation confirmée » (quand l'organisateur a tout payé).
  int _players = 4;
  final TextEditingController _total = TextEditingController();

  BookingSlot get slot => widget.target.slot;
  bool get _playtomic => slot.provider == BookingProvider.playtomic;

  /// Page de paiement directe (Playtomic, créneau exact) ; sinon la page du club.
  String? get _payUrl => _playtomic && slot.resourceId.isNotEmpty && slot.duration > 0 ? PlaytomicApi.paymentUrl(slot) : null;
  String get _clubUrl => _playtomic ? PlaytomicApi.clubUrl(_playtomicSlug, slot.start.toLocal()) : AnybuddyApi.bookingUrl(slot);
  String get _playtomicSlug => widget.target.pageSlug;

  List<String> get _steps => _payUrl != null
      ? const ['J\'ouvre ta page de paiement', 'Je vérifie ton créneau', 'Je prépare le paiement', 'Paiement prêt']
      : const ['J\'ouvre la page du club', 'Je touche ton créneau', 'Je choisis la durée', 'J\'avance jusqu\'au paiement'];

  List<DateTime> _reminders = const [];

  @override
  void initState() {
    super.initState();
    // Pendant la réservation, la réservation auto ne rouvre pas d'autre page par-dessus.
    AutoBookingEngine.instance.bookingScreen(true);
  }

  @override
  void dispose() {
    _cancelled = true;
    _total.dispose();
    AutoBookingEngine.instance.bookingScreen(false);
    super.dispose();
  }

  // ── Déroulé ────────────────────────────────────────────────────────────────

  Future<void> _run() async {
    if (_started) return;
    _started = true;
    // La connexion gardée (cookies que iOS efface à la fermeture de l'app) est remise avant la première page.
    await SessionKeeper.restoreCookies();
    final pay = _payUrl;
    if (pay != null) {
      _log('lien direct : ${Uri.parse(pay).host}${Uri.parse(pay).path}');
      await _load(pay);
      _set(stage: 1);
      final state = await _waitState(const Duration(seconds: 15));
      _log('lien direct → ${state.$1}');
      if (_cancelled) return;
      if (state.$1 == 'payment') return _paid(state.$2);
      if (state.$1 == 'login') return _loginNeeded(reload: pay);
      _set(stage: 0, status: 'Je passe par la page du club…');
    }
    await _load(_clubUrl);
    if (_cancelled) return;
    _set(stage: 1);
    await _walk();
  }

  Future<void> _walk() async {
    _set(status: 'Je cherche ${widget.target.time} sur la page…');
    _log('cible : ${widget.target.time}${slot.duration > 0 ? ' · ${slot.duration} min' : ''}');
    final end = DateTime.now().add(const Duration(seconds: 40));
    var attempt = 0;
    while (DateTime.now().isBefore(end) && !_cancelled) {
      attempt++;
      final r = await _js(stepScript, {
        'time': widget.target.time,
        'duration': slot.duration,
        'resource': _playtomic ? slot.resourceId : '',
        'attempt': attempt,
        'price': slot.price ?? 0,
        'share': true,
      });
      final state = (r['state'] ?? '').toString(), did = (r['did'] ?? '').toString(), note = (r['note'] ?? '').toString();
      if (note.isNotEmpty) _log('${did.isEmpty ? state : did} · $note');
      if (state == 'payment') return _paid(note);
      if (state == 'login') return _loginNeeded();
      if (state == 'missing') {
        _log(await _snapshot());
        return _fail('${widget.target.time} n\'apparaît plus sur la page : il vient sans doute d\'être pris. Choisis un autre créneau ici.');
      }
      switch (did) {
        case 'row':
          _set(status: 'J\'ouvre le terrain…');
        case 'time':
          _set(stage: 2, status: 'Je touche ${widget.target.time}…');
        case 'duration':
          _set(stage: 3, status: 'Je choisis ${slot.duration} min…');
        case 'next':
          _set(stage: 3, status: 'J\'avance vers le paiement…');
        case 'share':
          _paidShare = true;
          _set(stage: 3, status: 'Je choisis « Payer ma part »…');
      }
      final acted = did.isNotEmpty && did != 'scroll';
      await Future.delayed(Duration(milliseconds: acted ? 450 : 200));
    }
    if (_cancelled) return;
    _log(await _snapshot());
    _fail('Je n\'arrive pas au paiement tout seul : termine ici. Le journal est prêt (menu ⋯).');
  }

  void _paid(String label) {
    _sawPayment = true;
    _payAmount ??= _amountIn(label);
    // Arrivé au paiement : le joueur est connecté. On garde cette session pour les prochaines fois.
    unawaited(SessionKeeper.save(slot.provider, _web));
    setState(() {
      _stage = 4;
      _reachedPayment = true;
      _needsLogin = false;
      _failed = false;
      _status = 'Tout est prêt : vérifie puis touche « ${label.isEmpty ? 'Payer' : label} ».';
      _revealed = true;
    });
    HapticFeedback.mediumImpact();
    _watchConfirmation();
  }

  void _loginNeeded({String? reload}) {
    _log('connexion demandée');
    setState(() {
      _needsLogin = true;
      _stage = _stage < 1 ? 1 : _stage;
      _status = 'Connecte-toi une fois ici (Apple ou e-mail) : ensuite j\'arrive direct au paiement.';
      _revealed = true;
    });
    // Une fois connecté : retour au paiement du créneau, puis on guette le paiement.
    () async {
      var reloads = 0;
      for (var i = 0; i < 600 && !_cancelled; i++) {
        await Future.delayed(const Duration(seconds: 1));
        if (_reachedPayment) return;
        final s = await _state();
        if (s.$1 == 'payment') return _paid(s.$2);
        final url = (await _web?.getUrl())?.toString() ?? '';
        if (s.$1 == 'page' && reload != null && reloads < 2 && url.contains('playtomic') && !url.contains('/login')) {
          reloads++;
          _log('connecté → retour au paiement');
          _set(status: 'Connecté ! J\'ouvre ta page de paiement…');
          await _load(reload);
        }
      }
    }();
  }

  void _fail(String text) {
    setState(() {
      _failed = true;
      _status = text;
      _revealed = true;
    });
    _watchConfirmation();
  }

  /// Après le paiement (par l'assistant ou à la main) : la plateforme confirme-t-elle ?
  void _watchConfirmation() {
    () async {
      for (var i = 0; i < 1800 && !_cancelled && !_confirmed; i++) {
        await Future.delayed(const Duration(seconds: 1));
        final r = await _js(confirmScript, const {});
        if (r['pay'] == true) _sawPayment = true;
        if (r['confirmed'] == true && (_sawPayment || r['api'] == true)) {
          _log('réservation confirmée (${r['how'] ?? ''})');
          unawaited(SessionKeeper.save(slot.provider, _web));
          final reminders = await AutoBookingEngine.instance.bookingConfirmed(widget.target);
          // « Payer ma part » (Anybuddy) : le bouton montrait la part, pas le total ; le partage se fait sur Anybuddy.
          final total = _paidShare ? slot.price : (_payAmount ?? slot.price);
          if (mounted) {
            setState(() {
              _confirmed = true;
              _reminders = reminders;
              if (total != null && _total.text.isEmpty) _total.text = _plain(total);
            });
          }
          if (total != null && !_paidShare) {
            unawaited(AutoBookingEngine.instance.updateSplit(widget.target, players: _players, amount: total));
          }
          HapticFeedback.heavyImpact();
          return;
        }
      }
    }();
  }

  // ── Outils ─────────────────────────────────────────────────────────────────

  Future<void> _load(String url) async {
    final c = _web;
    if (c == null) return;
    await c.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    await Future.delayed(const Duration(milliseconds: 300));
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (await c.isLoading() && DateTime.now().isBefore(end) && !_cancelled) {
      await Future.delayed(const Duration(milliseconds: 150));
    }
  }

  Future<Map<String, dynamic>> _js(String body, Map<String, dynamic> args) async {
    try {
      final r = await _web?.callAsyncJavaScript(functionBody: body, arguments: args);
      final v = r?.value;
      if (v is Map) return v.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {}
    return const {};
  }

  Future<(String, String)> _state() async {
    final r = await _js(stateJS, const {});
    return ((r['state'] ?? 'loading').toString(), (r['label'] ?? '').toString());
  }

  /// La page se décide : paiement, connexion, erreur, ou une page ordinaire stable 5 s.
  Future<(String, String)> _waitState(Duration max) async {
    final end = DateTime.now().add(max);
    var last = ('loading', '');
    var errors = 0;
    DateTime? pageSince;
    while (DateTime.now().isBefore(end) && !_cancelled) {
      last = await _state();
      switch (last.$1) {
        case 'payment':
        case 'login':
          return last;
        case 'error':
          if (++errors >= 3) return last;
        case 'page':
          pageSince ??= DateTime.now();
          if (DateTime.now().difference(pageSince).inSeconds > 5) return last;
        default:
          pageSince = null;
      }
      await Future.delayed(const Duration(milliseconds: 400));
    }
    return last;
  }

  Future<String> _snapshot() async {
    try {
      final r = await _web?.callAsyncJavaScript(functionBody: snapshotScript, arguments: const {});
      return (r?.value ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  void _log(String line) {
    final s = (DateTime.now().difference(_t0).inMilliseconds / 1000).toStringAsFixed(1);
    _trace.add('${s}s $line');
    if (_trace.length > 200) _trace.removeAt(0);
  }

  void _set({int? stage, String? status}) {
    if (!mounted) return;
    setState(() {
      if (stage != null && stage > _stage || stage == 0) _stage = stage ?? _stage;
      if (status != null) _status = status;
    });
  }

  Future<void> _copyJournal() async {
    final net = await _web?.evaluateJavascript(source: "(window.__padelupNet || []).join('\\n')");
    final url = (await _web?.getUrl())?.toString() ?? '';
    final text = 'PadelUp · journal de réservation\nPage : $url\n\nAssistant :\n${_trace.join('\n')}\n\n${net ?? ''}';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Journal copié : colle-le à l\'équipe PadelUp.')));
    }
  }

  // ── Écran ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_revealed ? slot.provider.label : 'Réservation', style: AppTextStyles.h6),
        backgroundColor: AppColors.surface,
        elevation: 0,
        actions: [
          if (_revealed)
            IconButton(icon: const Icon(Icons.more_horiz), tooltip: 'Copier le journal', onPressed: _copyJournal),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(_revealed ? 'Terminé' : 'Annuler')),
        ],
      ),
      body: Stack(
        children: [
          // La page de la plateforme : invisible pendant la préparation (rendue quand même, comme dans un navigateur).
          Opacity(
            opacity: _revealed ? 1 : 0.01,
            child: IgnorePointer(
              ignoring: !_revealed,
              child: InAppWebView(
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  javaScriptCanOpenWindowsAutomatically: true,
                  supportMultipleWindows: true,
                  sharedCookiesEnabled: true,
                ),
                initialUserScripts: UnmodifiableListView([
                  UserScript(source: netRecorderJS, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
                  if (SessionKeeper.storageScript() case final keep?) keep,
                ]),
                onWebViewCreated: (c) {
                  _web = c;
                  _run();
                },
                onCreateWindow: (c, action) async {
                  // « Continuer avec Apple », 3-D Secure : une vraie fenêtre fille, par-dessus.
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => SizedBox(
                      height: MediaQuery.of(context).size.height * 0.85,
                      child: InAppWebView(
                        windowId: action.windowId,
                        onCloseWindow: (w) => Navigator.of(context).maybePop(),
                      ),
                    ),
                  );
                  return true;
                },
              ),
            ),
          ),
          if (!_revealed && !_confirmed) _preparing(),
          if (_revealed && !_confirmed) Positioned(top: 8, left: 12, right: 12, child: _banner()),
          if (_confirmed && !_backToPage) _confirmedView(),
          if (_confirmed && _backToPage) Positioned(top: 8, left: 12, right: 12, child: _inviteBanner()),
        ],
      ),
    );
  }

  Widget _preparing() {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${slot.provider.label} · ${widget.target.clubName}', style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Text('Je prépare ta réservation.', style: AppTextStyles.h4),
          const SizedBox(height: 16),
          Text('${widget.target.time}${slot.duration > 0 ? ' · ${slot.duration} min' : ''}', style: AppTextStyles.h2.copyWith(color: AppColors.primaryBlue)),
          const SizedBox(height: 24),
          for (var i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: i < _stage
                        ? CircleAvatar(backgroundColor: AppColors.secondary, child: Icon(Icons.check, size: 16, color: Colors.white))
                        : i == _stage
                            ? const CircularProgressIndicator(strokeWidth: 2.5)
                            : CircleAvatar(backgroundColor: AppColors.divider),
                  ),
                  const SizedBox(width: 14),
                  Text(_steps[i], style: AppTextStyles.bodyLarge.copyWith(
                    color: i <= _stage ? AppColors.textPrimary : AppColors.textTertiary,
                    fontWeight: i == _stage ? FontWeight.w600 : FontWeight.w400,
                  )),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(_status, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          // Le terrain du club, s'il reste de la place à l'écran.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => box.maxHeight < 170
                  ? const SizedBox.shrink()
                  : Center(
                      child: SizedBox(
                        width: math.min(box.maxWidth, (box.maxHeight - 16) * PadelCourt3D.aspectRatio),
                        child: _court(),
                      ),
                    ),
            ),
          ),
          Text('Rien n\'est payé sans toi : je m\'arrête au paiement et tu confirmes.',
              style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          CustomButton(text: 'Voir la page maintenant', type: ButtonType.outline, onPressed: () => setState(() => _revealed = true)),
        ],
      ),
    );
  }

  /// Le terrain réservé, en 3D : le club sur les bandeaux, toi en place, trois partenaires à trouver.
  Widget _court() {
    final me = AuthService.instance.currentUser;
    return PadelCourt3D(
      clubName: widget.target.clubName,
      players: [CourtPlayer(name: me?.name ?? 'Vous', avatarUrl: me?.avatar, isMe: true)],
    );
  }

  Widget _banner() {
    final ok = _reachedPayment;
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(14),
      color: ok ? AppColors.secondary : AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(ok ? Icons.credit_card : (_needsLogin ? Icons.person : Icons.touch_app), color: ok ? Colors.white : AppColors.primaryBlue),
            const SizedBox(width: 10),
            Expanded(
              child: Text(ok ? 'C\'est prêt : vérifie et paie.' : _status,
                  style: AppTextStyles.labelLarge.copyWith(color: ok ? Colors.white : AppColors.textPrimary)),
            ),
            if (_failed && !ok) TextButton(onPressed: _copyJournal, child: const Text('Journal')),
          ],
        ),
      ),
    );
  }

  Widget _confirmedView() {
    return Container(
      color: AppColors.background,
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: CircleAvatar(radius: 36, backgroundColor: AppColors.secondary, child: Icon(Icons.check, size: 40, color: Colors.white)),
            ),
            const SizedBox(height: 20),
            Text('Ta réservation est confirmée.', style: AppTextStyles.h3),
            const SizedBox(height: 8),
            Text('${widget.target.clubName} · ${_longWhen()}${slot.duration > 0 ? ' · ${slot.duration} min' : ''}'
                '${slot.priceLabel.isEmpty ? '' : ' · ${slot.priceLabel}'}',
                style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            _court(),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.notifications_active_outlined, size: 18, color: AppColors.primaryBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _reminders.isEmpty
                        ? 'Le match est trop proche pour un rappel : file sur le terrain !'
                        : 'Rappel${_reminders.length > 1 ? 's' : ''} : ${_reminders.map((d) => '${_two(d.day)}/${_two(d.month)} à ${_two(d.hour)}:${_two(d.minute)}').join(' et ')}.',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _splitBlock(),
            const SizedBox(height: 12),
            Text('Elle t\'attend dans « Réservation auto », en « Prochaine partie ».',
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            CustomButton(text: 'Super', onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }

  // ── Partage des frais ──────────────────────────────────────────────────────

  double? get _totalValue => parseAmount(_total.text);
  double? get _share => _totalValue == null ? null : shareOf(_totalValue!, _players);
  String _money(double v) => formatMoney(v, slot.currency);

  String _longWhen() => DateFormat("EEEE d MMMM 'à' HH:mm", 'fr_FR').format(slot.start.toLocal());

  /// Le message à envoyer aux autres joueurs.
  String _message() {
    final details = [slot.courtName, if (slot.duration > 0) '${slot.duration} min'].where((x) => x.isNotEmpty).join(', ');
    final parts = <String>[
      'Padel réservé : ${_longWhen()}, ${widget.target.clubName.isEmpty ? 'au club' : widget.target.clubName}'
          '${details.isEmpty ? '.' : ' ($details).'}',
    ];
    final total = _totalValue, share = _share;
    if (total != null && share != null) {
      final name = StorageService.getUsername();
      final who = (name == null || name.isEmpty) ? 'à l\'organisateur du match' : 'à $name, l\'organisateur du match';
      parts.add('Total ${_money(total)} pour $_players joueurs : vous devez ${_money(share)} chacun $who.');
    }
    return parts.join(' ');
  }

  void _saveSplit() {
    unawaited(AutoBookingEngine.instance.updateSplit(widget.target, players: _players, amount: _totalValue));
  }

  /// Anybuddy, « Payer ma part » : chacun paie la sienne sur Anybuddy, rien à calculer ni à réclamer.
  Widget _anybuddyShareBlock() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Chacun paie sa part sur Anybuddy', style: AppTextStyles.h6),
          const SizedBox(height: 8),
          Text(
            'Tu as payé ta part${_payAmount == null ? '' : ' (${_money(_payAmount!)})'}. Anybuddy gère le reste : invite tes '
            'partenaires depuis leur page, chacun y paie la sienne. Le match est confirmé une fois toutes les parts payées.',
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: 14),
          CustomButton(
            text: 'Inviter mes partenaires sur Anybuddy',
            type: ButtonType.outline,
            leading: const Icon(Icons.group_add_outlined, size: 18, color: AppColors.primaryBlue),
            onPressed: () => setState(() {
              _backToPage = true;
              _revealed = true;
            }),
          ),
        ],
      ),
    );
  }

  Widget _inviteBanner() {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(14),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.group_add_outlined, color: AppColors.primaryBlue),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Invite tes partenaires depuis cette page Anybuddy.',
                  style: AppTextStyles.labelLarge.copyWith(color: AppColors.textPrimary)),
            ),
            TextButton(onPressed: () => setState(() => _backToPage = false), child: const Text('Récap')),
          ],
        ),
      ),
    );
  }

  Widget _splitBlock() {
    if (_paidShare) return _anybuddyShareBlock();
    final share = _share;
    Widget round(IconData icon, bool enabled, VoidCallback onTap) => IconButton.outlined(
          onPressed: enabled ? onTap : null,
          icon: Icon(icon, size: 18),
          style: IconButton.styleFrom(side: BorderSide(color: AppColors.border)),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Partage des frais', style: AppTextStyles.h6),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(share == null ? '–' : _money(share), style: AppTextStyles.h2.copyWith(color: AppColors.primaryBlue)),
                    Text('par joueur', style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              round(Icons.remove, _players > 2, () {
                setState(() => _players--);
                _saveSplit();
              }),
              SizedBox(
                width: 56,
                child: Column(
                  children: [
                    Text('$_players', style: AppTextStyles.h5),
                    Text('joueurs', style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              round(Icons.add, _players < 8, () {
                setState(() => _players++);
                _saveSplit();
              }),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(child: Text('Total payé', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary))),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _total,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  style: AppTextStyles.h6,
                  decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: '0'),
                  onChanged: (_) {
                    setState(() {});
                    _saveSplit();
                  },
                ),
              ),
              const SizedBox(width: 4),
              Text(slot.currency == 'EUR' ? '€' : slot.currency, style: AppTextStyles.h6),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            share == null
                ? 'Indique le total payé pour calculer la part de chacun.'
                : 'Chacun des ${_players - 1} autres joueurs te doit ${_money(share)}.',
            style: AppTextStyles.bodyMedium.copyWith(color: share == null ? AppColors.textSecondary : AppColors.textPrimary),
          ),
          const SizedBox(height: 14),
          CustomButton(
            text: 'Envoyer aux joueurs',
            type: ButtonType.outline,
            leading: const Icon(Icons.ios_share, size: 18, color: AppColors.primaryBlue),
            onPressed: share == null ? null : () => SharePlus.instance.share(ShareParams(text: _message())),
          ),
        ],
      ),
    );
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceAll('.', ',');

  /// « Payer 36 € », « Payer 36,50 € » → 36.5
  static double? _amountIn(String label) {
    final m = RegExp(r'(\d+(?:[.,]\d{1,2})?)\s*(?:€|eur|chf|mad|dh)', caseSensitive: false).firstMatch(label);
    return m == null ? null : parseAmount(m.group(1)!);
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Le journal partagé par la page (appels réseau, sans valeurs) : utile pour corriger si une page change.
String decodeJsonList(String raw) {
  try {
    return (jsonDecode(raw) as List).join('\n');
  } catch (_) {
    return raw;
  }
}
