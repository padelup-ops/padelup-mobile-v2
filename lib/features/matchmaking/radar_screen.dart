import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../shared/services/location_service.dart';
import '../profile/presentation/player_profile_view_screen.dart';
import 'matchmaking_service.dart';

/// Radar des joueurs : qui joue près de vous, à votre niveau, et quand. On n'y apparaît que si on l'active.
class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key, this.demo});

  /// Captures d'écran des tests : données fixes, sans localisation ni serveur.
  @visibleForTesting
  final RadarDemo? demo;

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  final _service = MatchmakingService.instance;

  LatLng? _position;
  bool _locating = true;
  bool _loading = false;
  String? _error;

  bool _visible = false;
  bool _switching = false;
  int _radius = 15;
  bool _levelBand = true;
  String? _slot;

  List<RadarPlayer> _players = [];
  Proposals _proposals = Proposals(sent: [], received: []);
  List<Availability> _availabilities = [];

  int get _myLevel => AuthService.instance.currentUser?.skillLevel ?? 5;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final demo = widget.demo;
    if (demo != null) {
      setState(() {
        _position = const LatLng(50.63, 3.06);
        _locating = false;
        _visible = true;
        _players = demo.players;
        _proposals = demo.proposals;
        _availabilities = demo.availabilities;
      });
      return;
    }
    _visible = await _service.isVisible();
    await _locate();
    await _load();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final p = await LocationService().getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _position = p;
      _locating = false;
    });
  }

  Future<void> _load() async {
    final p = _position;
    if (p == null || widget.demo != null) return;
    setState(() => _loading = true);
    try {
      if (_visible) {
        // Position à jour pour les autres (arrondie à ~1 km par le serveur).
        await _service.setVisible(true, lat: p.latitude, lng: p.longitude);
      }
      final r = await _service.radar(
        lat: p.latitude,
        lng: p.longitude,
        radiusKm: _radius,
        minSkill: _levelBand ? math.max(1, _myLevel - 1) : 1,
        maxSkill: _levelBand ? math.min(10, _myLevel + 1) : 10,
        timeSlot: _slot,
      );
      _players = r.players;
      _error = null;
    } on MatchmakingError catch (e) {
      _error = e.message;
    }
    try {
      _proposals = await _service.proposals();
      _availabilities = await _service.availabilities();
    } on MatchmakingError catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleVisible(bool v) async {
    setState(() => _switching = true);
    try {
      await _service.setVisible(v, lat: _position?.latitude, lng: _position?.longitude);
      _visible = v;
      await _load();
    } on MatchmakingError catch (e) {
      _snack(e.message);
    }
    if (mounted) setState(() => _switching = false);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (done != null) _snack(done);
    } on MatchmakingError catch (e) {
      _snack(e.message);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Radar des joueurs', style: AppTextStyles.h5),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await _locate();
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: [
            _visibilityCard(),
            const SizedBox(height: 18),
            _filters(),
            const SizedBox(height: 18),
            _scope(),
            const SizedBox(height: 22),
            _playersBlock(),
            ..._proposalsBlock(),
            const SizedBox(height: 26),
            _availabilityBlock(),
          ],
        ),
      ),
    );
  }

  // ── Consentement ─────────────────────────────────────────────────────────────

  Widget _visibilityCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Me montrer sur le radar', style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(
                  'Votre position est arrondie à 1 km et n\'est jamais affichée : les autres voient seulement une distance.',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          _switching
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                )
              : Switch.adaptive(
                  value: _visible,
                  activeTrackColor: AppColors.primary,
                  onChanged: _position == null && !_visible ? null : _toggleVisible,
                ),
        ],
      ),
    );
  }

  // ── Filtres ──────────────────────────────────────────────────────────────────

  Widget _filters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final km in const [5, 15, 30, 50])
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: km == 50 ? 0 : 8),
                  child: _segment('$km km', _radius == km, () {
                    setState(() => _radius = km);
                    _load();
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _chip(_levelBand ? 'Niveau ${math.max(1, _myLevel - 1)}–${math.min(10, _myLevel + 1)}' : 'Tous niveaux', _levelBand, () {
                setState(() => _levelBand = !_levelBand);
                _load();
              }),
              _chip('Tout moment', _slot == null, () {
                setState(() => _slot = null);
                _load();
              }),
              for (final s in MatchmakingService.slots)
                _chip(s.$2, _slot == s.$1, () {
                  setState(() => _slot = s.$1);
                  _load();
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _segment(String text, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.ink : AppColors.chipBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: AppTextStyles.labelMedium.copyWith(
            color: active ? AppColors.background : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _chip(String text, bool active, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.chipBackground,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            text,
            style: AppTextStyles.labelMedium.copyWith(
              color: active ? AppColors.textOnPrimary : AppColors.textSecondary,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // ── Radar ────────────────────────────────────────────────────────────────────

  Widget _scope() {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final size = box.maxWidth;
        final center = size / 2;
        final r = size / 2 - 16;
        return Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _ScopePainter(radiusKm: _radius))),
            Positioned(
              left: center - 9,
              top: center - 9,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.background, width: 3),
                ),
              ),
            ),
            for (final p in _players)
              () {
                // L'angle est arbitraire (stable par joueur) : seule la distance est réelle.
                final angle = (p.userId * 137.508) * math.pi / 180;
                final d = (0.2 + 0.8 * (p.distanceKm / _radius)).clamp(0.2, 1.0) * r;
                final x = center + d * math.cos(angle);
                final y = center + d * math.sin(angle);
                return Positioned(
                  left: x - 17,
                  top: y - 17,
                  child: GestureDetector(
                    onTap: () => _openPlayer(p),
                    child: _Avatar(player: p, size: 34),
                  ),
                );
              }(),
            if (_position == null && !_locating)
              Positioned.fill(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_off_outlined, size: 36, color: AppColors.textSecondary),
                        const SizedBox(height: 10),
                        Text('Activez la localisation', style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Le radar a besoin de savoir où vous jouez.',
                            textAlign: TextAlign.center, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () async {
                            await _locate();
                            await _load();
                          },
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_locating || _loading)
              const Positioned(
                right: 6,
                top: 6,
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
              ),
          ],
        );
      }),
    );
  }

  // ── Joueurs ──────────────────────────────────────────────────────────────────

  Widget _playersBlock() {
    final count = _players.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Autour de vous', _loading ? 'recherche…' : '$count joueur${count > 1 ? 's' : ''}'),
        const SizedBox(height: 8),
        if (_error != null)
          _note('Radar indisponible', _error!)
        else if (_position != null && _players.isEmpty && !_loading)
          _note('Personne pour l\'instant',
              'Élargissez le rayon ou le niveau. Plus il y a de joueurs visibles, plus le radar est utile : invitez vos partenaires.')
        else
          for (final p in _players) _playerRow(p),
      ],
    );
  }

  Widget _playerRow(RadarPlayer p) {
    final next = p.availability.isNotEmpty ? p.availability.first.label : null;
    return InkWell(
      onTap: () => _openPlayer(p),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _Avatar(player: p, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      if (p.isFriend) ...[
                        const SizedBox(width: 6),
                        Text('· ami', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      'Niveau ${p.level}',
                      '${_km(p.distanceKm)} km',
                      if (next != null) next,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            p.hasPendingProposal
                ? Text('proposé', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary))
                : TextButton(
                    onPressed: () => _propose(p.userId, p.name),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textOnPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                    ),
                    child: const Text('Proposer', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
          ],
        ),
      ),
    );
  }

  static String _km(double km) => km == km.roundToDouble() ? km.toInt().toString() : km.toStringAsFixed(1).replaceAll('.', ',');

  void _openPlayer(RadarPlayer p) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerProfileViewScreen(userId: '${p.userId}')));
  }

  Future<void> _propose(int userId, String name) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ProposalSheet(userId: userId, name: name),
    );
    if (sent == true) {
      _snack('Proposition envoyée à $name.');
      await _load();
    }
  }

  // ── Propositions ─────────────────────────────────────────────────────────────

  List<Widget> _proposalsBlock() {
    final received = _proposals.received.where((p) => p.status == 'pending').toList();
    final accepted = [
      ..._proposals.received.where((p) => p.status == 'accepted'),
      ..._proposals.sent.where((p) => p.status == 'accepted'),
    ]..sort((a, b) => a.date.compareTo(b.date));
    final today = DateTime.now();
    final upcoming = accepted.where((p) => !p.date.isBefore(DateTime(today.year, today.month, today.day))).take(4).toList();
    final sent = _proposals.sent.where((p) => p.status == 'pending' || p.status == 'declined').take(6).toList();
    if (received.isEmpty && sent.isEmpty && upcoming.isEmpty) return const [];
    return [
      const SizedBox(height: 26),
      _title('Propositions', received.isEmpty ? null : '${received.length} à traiter'),
      const SizedBox(height: 6),
      for (final p in received)
        _proposalRow(
          '${p.senderName} vous propose',
          p,
          Row(mainAxisSize: MainAxisSize.min, children: [
            _roundButton(Icons.close, false, () => _run(() => _service.answer(p.id, accept: false))),
            const SizedBox(width: 8),
            _roundButton(Icons.check, true,
                () => _run(() => _service.answer(p.id, accept: true), done: 'Match accepté : réservez un terrain !')),
          ]),
        ),
      for (final p in upcoming)
        _proposalRow(
          '${p.senderId}' == AuthService.instance.currentUser?.id ? 'Avec ${p.receiverName}' : 'Avec ${p.senderName}',
          p,
          _stamp('Accepté', true),
        ),
      for (final p in sent)
        _proposalRow(
          'Pour ${p.receiverName}',
          p,
          p.status == 'pending'
              ? GestureDetector(
                  onTap: () => _confirmCancel(p),
                  child: _stamp('En attente', false),
                )
              : _stamp('Refusé', false),
        ),
    ];
  }

  Future<void> _confirmCancel(Proposal p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Annuler la proposition ?'),
        content: Text('${p.receiverName} ne la verra plus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Annuler', style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok == true) await _run(() => _service.cancel(p.id));
  }

  Widget _proposalRow(String title, Proposal p, Widget trailing) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  [p.when, if (p.location.isNotEmpty) p.location].join(' · '),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
                if (p.message.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text('« ${p.message} »', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }

  Widget _roundButton(IconData icon, bool primary, VoidCallback onTap) {
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: primary ? AppColors.primary : Colors.transparent,
          shape: BoxShape.circle,
          border: primary ? null : Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 18, color: primary ? AppColors.textOnPrimary : AppColors.textSecondary),
      ),
    );
  }

  Widget _stamp(String text, bool filled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: filled ? null : Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelSmall.copyWith(
          color: filled ? AppColors.textOnPrimary : AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ── Disponibilités ───────────────────────────────────────────────────────────

  Widget _availabilityBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _title('Mes disponibilités', null)),
            TextButton.icon(
              onPressed: _addAvailability,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Ajouter'),
              style: TextButton.styleFrom(foregroundColor: AppColors.textPrimary),
            ),
          ],
        ),
        if (_availabilities.isEmpty)
          _note('Dites quand vous jouez',
              'Vos créneaux habituels (ex. mardi soir) aident les autres joueurs à vous proposer un match au bon moment.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in _availabilities)
                InputChip(
                  label: Text(a.label),
                  labelStyle: AppTextStyles.labelMedium.copyWith(color: AppColors.textPrimary),
                  backgroundColor: AppColors.chipBackground,
                  side: BorderSide.none,
                  deleteIconColor: AppColors.textSecondary,
                  onDeleted: () => _run(() => _service.deleteAvailability(a.id)),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _addAvailability() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _AvailabilitySheet(),
    );
    if (added == true) await _load();
  }

  // ── Petits éléments ──────────────────────────────────────────────────────────

  Widget _title(String text, String? meta) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(text, style: AppTextStyles.h6),
        if (meta != null) ...[
          const SizedBox(width: 8),
          Text(meta, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        ],
      ],
    );
  }

  Widget _note(String title, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(message, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class RadarDemo {
  const RadarDemo({required this.players, required this.proposals, required this.availabilities});
  final List<RadarPlayer> players;
  final Proposals proposals;
  final List<Availability> availabilities;
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.player, required this.size});
  final RadarPlayer player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = player.name.isNotEmpty ? player.name.characters.first.toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.ink,
        border: Border.all(color: AppColors.background, width: 2),
        image: player.avatar != null ? DecorationImage(image: NetworkImage(player.avatar!), fit: BoxFit.cover) : null,
      ),
      alignment: Alignment.center,
      child: player.avatar == null
          ? Text(initial, style: TextStyle(color: AppColors.background, fontWeight: FontWeight.w700, fontSize: size * 0.4))
          : null,
    );
  }
}

/// Cercles de distance, vous au centre.
class _ScopePainter extends CustomPainter {
  _ScopePainter({required this.radiusKm});
  final int radiusKm;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 16;
    canvas.drawCircle(c, r, Paint()..color = AppColors.primary.withValues(alpha: AppColors.isDark ? 0.07 : 0.10));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.border;
    for (final f in const [1 / 3, 2 / 3, 1.0]) {
      canvas.drawCircle(c, r * f, ring);
    }
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    for (final f in const [1 / 3, 2 / 3, 1.0]) {
      final km = (radiusKm * f).round();
      final tp = TextPainter(
        text: TextSpan(text: '$km km', style: TextStyle(fontSize: 10, color: AppColors.textTertiary)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx + 6, c.dy - r * f + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _ScopePainter old) => old.radiusKm != radiusKm;
}

// ── Proposer un match ──────────────────────────────────────────────────────────

class _ProposalSheet extends StatefulWidget {
  const _ProposalSheet({required this.userId, required this.name});
  final int userId;
  final String name;

  @override
  State<_ProposalSheet> createState() => _ProposalSheetState();
}

class _ProposalSheetState extends State<_ProposalSheet> {
  late DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _slot = 'evening';
  final _message = TextEditingController();
  final _place = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await MatchmakingService.instance.propose(
        receiverId: widget.userId,
        date: _date,
        timeSlot: _slot,
        message: _message.text.trim(),
        location: _place.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on MatchmakingError catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = List.generate(14, (i) => DateTime(now.year, now.month, now.day).add(Duration(days: i)));
    return _Sheet(
      title: 'Proposer un match à ${widget.name}',
      children: [
        Text('Quel jour ?', style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        SizedBox(
          height: 64,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final d in days)
                _DayTile(
                  date: d,
                  selected: d.year == _date.year && d.month == _date.month && d.day == _date.day,
                  onTap: () => setState(() => _date = d),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Quand ?', style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        _SlotPicker(value: _slot, onChanged: (s) => setState(() => _slot = s)),
        const SizedBox(height: 16),
        _field(_place, 'Où ? (club, ville… facultatif)', 1),
        const SizedBox(height: 10),
        _field(_message, 'Un mot ? (facultatif)', 3),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
        ],
        const SizedBox(height: 18),
        _PrimaryButton(label: 'Envoyer la proposition', busy: _busy, onPressed: _send),
      ],
    );
  }

  Widget _field(TextEditingController c, String hint, int lines) {
    return TextField(
      controller: c,
      maxLines: lines,
      maxLength: lines == 1 ? 120 : 500,
      style: AppTextStyles.bodyMedium,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        filled: true,
        fillColor: AppColors.inputFill,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

// ── Ajouter une disponibilité ──────────────────────────────────────────────────

class _AvailabilitySheet extends StatefulWidget {
  const _AvailabilitySheet();

  @override
  State<_AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<_AvailabilitySheet> {
  final Set<int> _days = {DateTime.now().weekday - 1};
  String _slot = 'evening';
  double _radius = 10;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_days.isEmpty) {
      setState(() => _error = 'Choisissez au moins un jour.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      for (final d in _days.toList()..sort()) {
        await MatchmakingService.instance.addAvailability(dayOfWeek: d, timeSlot: _slot, radiusKm: _radius.round());
      }
      if (mounted) Navigator.pop(context, true);
    } on MatchmakingError catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      title: 'Quand jouez-vous ?',
      children: [
        Text('Les jours', style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 7; i++)
              _Pill(
                label: MatchmakingService.days[i].substring(0, 3),
                selected: _days.contains(i),
                onTap: () => setState(() => _days.contains(i) ? _days.remove(i) : _days.add(i)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Le moment', style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        _SlotPicker(value: _slot, onChanged: (s) => setState(() => _slot = s)),
        const SizedBox(height: 16),
        Text('Jusqu\'à ${_radius.round()} km de chez vous', style: AppTextStyles.labelLarge),
        Slider(
          value: _radius,
          min: 2,
          max: 50,
          divisions: 24,
          activeColor: AppColors.primary,
          onChanged: (v) => setState(() => _radius = v),
        ),
        if (_error != null) ...[
          Text(_error!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        _PrimaryButton(label: 'Enregistrer', busy: _busy, onPressed: _save),
      ],
    );
  }
}

// ── Éléments communs des feuilles ──────────────────────────────────────────────

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(title, style: AppTextStyles.h5),
              const SizedBox(height: 18),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotPicker extends StatelessWidget {
  const _SlotPicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in MatchmakingService.slots) _Pill(label: s.$2, selected: value == s.$1, onTap: () => onChanged(s.$1)),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.chipBackground,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: selected ? AppColors.textOnPrimary : AppColors.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.date, required this.selected, required this.onTap});
  final DateTime date;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.chipBackground,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isToday ? 'Auj.' : MatchmakingService.days[date.weekday - 1].substring(0, 3),
              style: AppTextStyles.labelSmall.copyWith(color: selected ? AppColors.textOnPrimary : AppColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              '${date.day}',
              style: AppTextStyles.h6.copyWith(color: selected ? AppColors.textOnPrimary : AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          elevation: 0,
        ),
        child: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
            : Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ),
    );
  }
}
