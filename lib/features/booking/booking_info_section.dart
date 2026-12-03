import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/custom_button.dart';
import '../autobook/auto_rule.dart';
import '../autobook/auto_screens.dart';
import '../zone/google_places.dart';
import '../zone/zone_clubs.dart';
import 'booking_info.dart';
import 'booking_models.dart';
import 'club_links.dart';

/// Sur la fiche d'un club qu'aucune plateforme connue ne relie : « Comment réserver ici ? » (ce que les joueurs ont
/// indiqué, et le site ou le numéro du club), la réservation assistée, et « Indiquer comment réserver ».
class BookingHowBlock extends StatefulWidget {
  final ZoneClub club;

  /// Un joueur vient de donner un lien Playtomic ou Anybuddy : la fiche peut lire les créneaux.
  final VoidCallback onLinked;

  const BookingHowBlock({super.key, required this.club, required this.onLinked});

  @override
  State<BookingHowBlock> createState() => _BookingHowBlockState();
}

class _BookingHowBlockState extends State<BookingHowBlock> {
  List<BookingInfo>? _answers;
  GooglePlace? _google;
  bool _loading = true;

  ZoneClub get club => widget.club;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final answers = await BookingInfoService.forClub(club.osmId);
    final google = await GooglePlaces.pendingFor(club.id);
    if (!mounted) return;
    setState(() {
      _answers = answers;
      _google = google;
      _loading = false;
    });
  }

  /// Comment joindre le club : d'abord ce que les joueurs ont indiqué, puis les données du club (OpenStreetMap,
  /// Google Maps si sa fiche a été lue).
  AssistedContact get contact {
    final answers = _answers ?? const <BookingInfo>[];
    String site = answers.where((a) => a.method == BookingMethod.site).firstOrNull?.url ?? '';
    if (site.isEmpty && ClubLinks.fromWebsite(club.website) == null) site = club.website;
    if (site.isEmpty) site = _google?.website ?? '';
    var phone = answers.where((a) => a.method == BookingMethod.phone).firstOrNull?.phone ?? '';
    if (phone.isEmpty) phone = club.phone.isNotEmpty ? club.phone : _google?.phone ?? '';
    final release = answers.where((a) => a.hasRelease).firstOrNull;
    return (url: site, phone: phone, email: club.email, releaseDays: release?.releaseDays, releaseMinutes: release?.releaseMinutes);
  }

  Future<void> _share() async {
    final linked = await showBookingInfoSheet(context, club, phone: contact.phone);
    if (!mounted) return;
    if (linked) {
      widget.onLinked();
    } else {
      setState(() => _loading = true);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Row(children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 10),
        Text('Comment réserver ici ?', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
      ]);
    }
    final answers = _answers ?? const <BookingInfo>[];
    final c = contact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ce club n\'a pas été trouvé sur Anybuddy ni sur Playtomic.',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        Text('Comment réserver ici ?', style: AppTextStyles.labelLarge),
        const SizedBox(height: 6),
        if (answers.isEmpty && c.url.isEmpty && c.phone.isEmpty)
          Text(
              BookingInfoService.unsupported
                  ? 'Ni site ni téléphone connu pour ce club.'
                  : 'Personne ne l\'a encore indiqué. Tu sais comment on réserve ? Dis-le : ça servira à tous les joueurs.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        for (final a in answers.take(2)) _answer(a),
        if (answers.isEmpty && c.url.isNotEmpty) _row(Icons.language, 'Site du club', Uri.tryParse(c.url)?.host ?? c.url, () => _open(c.url)),
        if (answers.isEmpty && c.phone.isNotEmpty) _row(Icons.call, 'Téléphone', c.phone, () => _open('tel:${c.phone.replaceAll(' ', '')}')),
        const SizedBox(height: 12),
        CustomButton(
          text: 'Réservation assistée sur ce club',
          onPressed: () => showRuleEditor(context, club: club, assisted: c),
        ),
        if (!BookingInfoService.unsupported) ...[
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 16, color: AppColors.primaryBlue),
              label: Text(answers.any((a) => a.mine) ? 'Modifier mon info' : 'Indiquer comment réserver',
                  style: AppTextStyles.labelMedium.copyWith(color: AppColors.primaryBlue)),
              onPressed: _share,
            ),
          ),
        ],
      ],
    );
  }

  Widget _answer(BookingInfo a) {
    final sub = [a.votesLabel, if (a.releaseLabel != null) a.releaseLabel!].join(' · ');
    return switch (a.method) {
      BookingMethod.site => _row(Icons.language, a.title, sub, () => _open(a.url)),
      BookingMethod.phone => _row(Icons.call, '${a.title} : ${a.phone}', sub, () => _open('tel:${a.phone.replaceAll(' ', '')}')),
      BookingMethod.members => _row(Icons.lock_outline, a.title, sub, null),
      _ => _row(Icons.link, a.title, sub, () => _open(a.url)),
    };
  }

  Widget _row(IconData icon, String title, String subtitle, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primaryBlue),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                  if (subtitle.isNotEmpty) Text(subtitle, style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url.startsWith('http') || url.startsWith('tel:') ? url : 'https://$url');
    if (uri != null && await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// « Indiquer comment réserver » : true si un lien Playtomic ou Anybuddy a été donné (la fiche est reliée).
Future<bool> showBookingInfoSheet(BuildContext context, ZoneClub club, {String phone = ''}) async {
  final linked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _BookingInfoSheet(club: club, phone: phone),
  );
  return linked ?? false;
}

class _BookingInfoSheet extends StatefulWidget {
  final ZoneClub club;
  final String phone;
  const _BookingInfoSheet({required this.club, required this.phone});

  @override
  State<_BookingInfoSheet> createState() => _BookingInfoSheetState();
}

class _BookingInfoSheetState extends State<_BookingInfoSheet> {
  BookingMethod _method = BookingMethod.site;
  late final TextEditingController _url = TextEditingController();
  late final TextEditingController _phone = TextEditingController(text: widget.phone);
  bool _release = false;
  int _releaseDays = 7;
  int _releaseMinutes = 0;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _needsUrl => _method == BookingMethod.playtomic || _method == BookingMethod.anybuddy || _method == BookingMethod.site;

  String get _urlHint => switch (_method) {
        BookingMethod.playtomic => 'Lien du club dans Playtomic (Partager → copier le lien)',
        BookingMethod.anybuddy => 'Lien de la page du club sur anybuddyapp.com',
        _ => 'Adresse de la page de réservation du club',
      };

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await BookingInfoService.submit(
      widget.club.osmId,
      _method,
      url: _needsUrl ? _url.text.trim() : '',
      phone: _method == BookingMethod.phone ? _phone.text.trim() : '',
      releaseDays: _release ? _releaseDays : null,
      releaseMinutes: _release ? _releaseMinutes : null,
    );
    if (!mounted) return;
    if (r.error != null) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    // Lien Playtomic ou Anybuddy : la fiche se relie tout de suite (créneaux, vraie réservation auto).
    final link = _needsUrl ? ClubLinks.fromWebsite(_url.text) : null;
    if (link != null) await ClubLinks.instance.set(widget.club.id, link);
    if (!mounted) return;
    Navigator.of(context).pop(link != null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(link == null
          ? 'Merci ! Ton info aidera les autres joueurs.'
          : link.pageOnly
              ? 'Merci ! Club indiqué sur Playtomic. Pour ses créneaux ici, il faut le lien de partage du club '
                  '(Playtomic : Partager → copier le lien).'
              : 'Merci ! Club relié à ${link.provider.label} : créneaux et réservation auto disponibles.'),
      backgroundColor: AppColors.secondary,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            Text('Comment réserver ici ?', style: AppTextStyles.h5),
            Text(widget.club.displayName, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in BookingMethod.values)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: _method == m,
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(color: _method == m ? Colors.white : AppColors.textPrimary),
                    onSelected: (_) => setState(() {
                      _method = m;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_needsUrl)
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(labelText: 'Lien', hintText: _urlHint, border: const OutlineInputBorder()),
              ),
            if (_method == BookingMethod.phone)
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Numéro du club', border: OutlineInputBorder()),
              ),
            if (_method == BookingMethod.members)
              Text('Les terrains ne se réservent que pour les adhérents du club.', style: AppTextStyles.bodySmall),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _release,
              activeThumbColor: AppColors.primaryBlue,
              title: Text('Les réservations ouvrent à heure fixe', style: AppTextStyles.bodyMedium),
              subtitle: Text(
                  _release
                      ? 'J-$_releaseDays à ${AutoRule.hhmm(_releaseMinutes)}'
                      : 'Par exemple 7 jours avant, à minuit. Sert aux rappels de la réservation assistée.',
                  style: AppTextStyles.caption),
              onChanged: (v) => setState(() => _release = v),
            ),
            if (_release)
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _releaseDays > 0 ? () => setState(() => _releaseDays--) : null,
                  ),
                  Text('J-$_releaseDays', style: AppTextStyles.labelLarge),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _releaseDays < 60 ? () => setState(() => _releaseDays++) : null,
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
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            CustomButton(text: _sending ? 'Envoi…' : 'Partager avec les joueurs', onPressed: _sending ? null : _send),
            const SizedBox(height: 6),
            Text('Visible par tous les joueurs PadelUp. Pas de mot de passe ni d\'info personnelle.',
                style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary)),
          ],
        ),
      ),
    );
  }
}
