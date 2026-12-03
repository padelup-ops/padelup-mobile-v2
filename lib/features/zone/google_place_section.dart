import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'google_places.dart';
import 'zone_clubs.dart';

/// « Photos et infos » (Google Maps, cité une fois en bas du bloc), sur la fiche d'un club de la zone : photos (avec leurs auteurs), note et nombre d'avis Google,
/// ouvert maintenant, horaires, et les liens qui manquent à la fiche (téléphone, site, Google Maps). Lu en direct par
/// le serveur PadelUp (service payant), jamais gardé. Rien ne s'affiche si Google ne connaît pas le club ou si le
/// serveur n'est pas configuré.
class GooglePlaceSection extends StatefulWidget {
  final ZoneClub club;
  const GooglePlaceSection({super.key, required this.club});

  @override
  State<GooglePlaceSection> createState() => _GooglePlaceSectionState();
}

class _GooglePlaceSectionState extends State<GooglePlaceSection> {
  // Demandé dès l'ouverture de la fiche : les créneaux (Playtomic / Anybuddy) se servent aussi du site lu chez Google.
  late final Future<GooglePlace?> _place = GooglePlaces.forClub(widget.club);
  late final Future<Map<String, String>?> _headers = GooglePlaces.headers();
  bool _hoursOpen = false;

  ZoneClub get club => widget.club;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GooglePlace?>(
      future: _place,
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Photos et infos', style: AppTextStyles.h6),
              const SizedBox(height: 10),
              if (p.photos.isNotEmpty) _photos(p),
              _summary(p),
              if (p.hours.isNotEmpty) _hours(p),
              _links(p),
              const SizedBox(height: 6),
              Text('Infos et photos : Google Maps', style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary)),
            ],
          ),
        );
      },
    );
  }

  Widget _photos(GooglePlace p) {
    return FutureBuilder<Map<String, String>?>(
      future: _headers,
      builder: (context, snap) {
        final headers = snap.data;
        if (headers == null) return const SizedBox.shrink();
        return SizedBox(
          height: 186,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: p.photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _photo(p.photos[i], headers),
          ),
        );
      },
    );
  }

  Widget _photo(GooglePhoto photo, Map<String, String> headers) {
    final author = photo.authors.isNotEmpty ? photo.authors.first : null;
    return SizedBox(
      width: 240,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              GooglePlaces.photoUrl(photo, width: 720),
              headers: headers,
              width: 240,
              height: 160,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : Container(width: 240, height: 160, color: AppColors.chipBackground),
              errorBuilder: (_, __, ___) => Container(
                width: 240,
                height: 160,
                color: AppColors.chipBackground,
                child: const Icon(Icons.image_not_supported_outlined, color: AppColors.textTertiary),
              ),
            ),
          ),
          if (author != null && author.name.isNotEmpty)
            GestureDetector(
              onTap: author.uri.isEmpty ? null : () => _open(author.uri),
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Photo : ${author.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summary(GooglePlace p) {
    final parts = <Widget>[
      if (p.rating != null && p.ratingCount > 0)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFFC107)),
            const SizedBox(width: 4),
            Text(p.rating!.toStringAsFixed(1).replaceAll('.', ','), style: AppTextStyles.labelLarge),
            const SizedBox(width: 4),
            Text('(${p.ratingCount} avis Google)', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          ],
        ),
      if (p.openNow != null)
        Text(
          p.openNow! ? 'Ouvert maintenant' : 'Fermé maintenant',
          style: AppTextStyles.labelMedium.copyWith(color: p.openNow! ? AppColors.success : AppColors.error),
        ),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 16, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: parts),
    );
  }

  Widget _hours(GooglePlace p) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _hoursOpen = !_hoursOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text('Horaires', style: AppTextStyles.labelMedium),
                  Icon(_hoursOpen ? Icons.expand_less : Icons.expand_more, size: 18, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
          if (_hoursOpen)
            for (final line in p.hours)
              Padding(
                padding: const EdgeInsets.only(left: 22, bottom: 2),
                child: Text(_capitalize(line), style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
              ),
        ],
      ),
    );
  }

  Widget _links(GooglePlace p) {
    final links = <Widget>[
      if (club.phone.isEmpty && p.phone.isNotEmpty)
        _link(Icons.phone, 'Appeler', () => _open('tel:${p.phone.replaceAll(' ', '')}')),
      if (club.website.isEmpty && p.website.isNotEmpty) _link(Icons.language, 'Site', () => _open(p.website)),
      if (p.mapsUrl.isNotEmpty) _link(Icons.map_outlined, 'Itinéraire et avis', () => _open(p.mapsUrl)),
    ];
    if (links.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 8, children: links),
    );
  }

  Widget _link(IconData icon, String text, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.textPrimary),
            const SizedBox(width: 6),
            Text(text, style: AppTextStyles.labelMedium),
          ],
        ),
      ),
    );
  }

  static String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
