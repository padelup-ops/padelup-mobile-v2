import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../zone/zone_clubs.dart';
import '../autobook/auto_screens.dart';
import 'booking_flow_screen.dart';
import 'booking_info_section.dart';
import 'booking_models.dart';
import 'club_links.dart';
import 'playtomic_api.dart';

/// « Créneaux libres » sur la fiche d'un club de la zone : le club est retrouvé sur Anybuddy ou Playtomic, puis
/// ses créneaux sont lus en direct pour le jour choisi. Toucher une heure ouvre la réservation. Sinon : « Comment
/// réserver ici ? » et la réservation assistée (voir booking_info_section.dart).
class ZoneSlotsSection extends StatefulWidget {
  final ZoneClub club;
  const ZoneSlotsSection({super.key, required this.club});

  @override
  State<ZoneSlotsSection> createState() => _ZoneSlotsSectionState();
}

class _ZoneSlotsSectionState extends State<ZoneSlotsSection> {
  ClubLink? _link;
  bool _resolving = true;
  bool _loading = false;
  String? _error;
  List<BookingSlot> _slots = const [];
  late DateTime _day;
  int? _duration = 90;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
    _resolve();
  }

  Future<void> _resolve() async {
    final link = await ClubLinks.instance.resolve(widget.club);
    if (!mounted) return;
    setState(() {
      _link = link;
      _resolving = false;
    });
    if (link != null && !link.pageOnly) await _load();
  }

  Future<void> _load() async {
    final link = _link;
    if (link == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final slots = await ClubLinks.instance.slots(widget.club, link, _day);
      if (!mounted) return;
      final durations = slots.map((s) => s.duration).where((d) => d > 0).toSet();
      setState(() {
        _slots = slots.where((s) => s.start.isAfter(DateTime.now())).toList();
        if (_duration != null && !durations.contains(_duration) && durations.isNotEmpty) {
          _duration = durations.contains(90) ? 90 : (durations.toList()..sort()).first;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final link2 = await ClubLinks.instance.get(widget.club.id);
      setState(() {
        _error = e.toString();
        _loading = false;
        if (link2 == null) _link = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Container(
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
                Expanded(child: Text('Créneaux libres', style: AppTextStyles.h6)),
                if (_link != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('sur ${_link!.provider.label}', style: AppTextStyles.labelSmall.copyWith(color: AppColors.primaryBlue)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ..._content(),
          ],
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (_resolving) {
      return [_line(Icons.search, 'Je cherche ce club sur Anybuddy et Playtomic…', spinner: true)];
    }
    if (_link == null) {
      return [
        if (_error != null) ...[_line(Icons.info_outline, _error!), const SizedBox(height: 8)],
        // « Comment réserver ici ? » : ce qu'en disent les joueurs, et la réservation assistée.
        BookingHowBlock(
          club: widget.club,
          onLinked: () {
            setState(() {
              _resolving = true;
              _error = null;
            });
            _resolve();
          },
        ),
      ];
    }
    if (_link!.pageOnly) {
      // Seulement la page Playtomic du club : ses créneaux s'y voient ; le lien de partage relie la fiche.
      return [
        _line(Icons.info_outline,
            'Ce club réserve sur Playtomic. Pour voir ses créneaux ici et la réservation auto, il faut le lien de partage '
            'du club (dans Playtomic : Partager → copier le lien), à donner dans « Comment réserver ici ? ».'),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new, color: AppColors.primaryBlue),
          label: Text('Voir les créneaux sur Playtomic',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.primaryBlue)),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.primaryBlue),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size.fromHeight(44),
          ),
          onPressed: () => launchUrl(Uri.parse(PlaytomicApi.clubUrl(_link!.slug, _day)),
              mode: LaunchMode.externalApplication),
        ),
        const SizedBox(height: 10),
        BookingHowBlock(
          club: widget.club,
          onLinked: () {
            setState(() {
              _resolving = true;
              _error = null;
            });
            _resolve();
          },
        ),
      ];
    }
    final durations = (_slots.map((s) => s.duration).where((d) => d > 0).toSet().toList()..sort());
    final shown = _slots.where((s) => _duration == null || s.duration == _duration || s.duration == 0).toList();
    // Une heure = une case (le meilleur prix si plusieurs terrains).
    final byTime = <String, BookingSlot>{};
    for (final s in shown) {
      final cur = byTime[s.localTime];
      if (cur == null || (s.price ?? 1e9) < (cur.price ?? 1e9)) byTime[s.localTime] = s;
    }
    return [
      _days(),
      if (durations.length > 1) ...[
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final d in durations)
              ChoiceChip(
                label: Text('$d min'),
                selected: _duration == d,
                onSelected: (_) => setState(() => _duration = d),
                selectedColor: AppColors.primaryBlue,
                labelStyle: TextStyle(color: _duration == d ? AppColors.textOnPrimary : AppColors.textPrimary),
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      if (_loading)
        _line(Icons.schedule, 'Lecture des créneaux…', spinner: true)
      else if (_error != null)
        _line(Icons.error_outline, _error!)
      else if (byTime.isEmpty)
        _line(Icons.event_busy, 'Rien de libre ce jour-là.')
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final s in byTime.values) _slotChip(s)],
        ),
      const SizedBox(height: 14),
      // Rien qui convient ? La réservation auto guette ce club et prévient dès qu'un terrain se libère.
      OutlinedButton.icon(
        icon: const Icon(Icons.bolt, color: AppColors.primaryBlue),
        label: Text('Réservation auto sur ce club', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primaryBlue)),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.primaryBlue),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          minimumSize: const Size.fromHeight(44),
        ),
        onPressed: () => showRuleEditor(context, club: widget.club, link: _link),
      ),
    ];
  }

  Widget _days() {
    final fmt = DateFormat('E d', 'fr_FR');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 7,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final d = today.add(Duration(days: i));
          final selected = d == _day;
          final label = i == 0 ? 'Aujourd\'hui' : (i == 1 ? 'Demain' : fmt.format(d));
          return ChoiceChip(
            label: Text(label),
            selected: selected,
            selectedColor: AppColors.primaryBlue,
            labelStyle: TextStyle(color: selected ? AppColors.textOnPrimary : AppColors.textPrimary),
            onSelected: (_) {
              setState(() => _day = d);
              _load();
            },
          );
        },
      ),
    );
  }

  Widget _slotChip(BookingSlot s) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => BookingFlowScreen(
          target: BookingTarget(slot: s, clubName: widget.club.displayName, pageSlug: _link!.slug),
        ),
      )),
      child: Container(
        width: 86,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.courtBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.courtGreen.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            Text(s.localTime, style: AppTextStyles.labelLarge.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
            if (s.priceLabel.isNotEmpty)
              Text(s.priceLabel, style: AppTextStyles.caption.copyWith(color: AppColors.courtGreen)),
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text, {bool spinner = false}) {
    return Row(
      children: [
        spinner
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary))),
      ],
    );
  }
}
