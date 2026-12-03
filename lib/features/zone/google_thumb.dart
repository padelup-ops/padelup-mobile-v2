import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/models/club_model.dart';
import 'google_places.dart';
import 'zone_clubs.dart';

/// Photo Google d'un club sans photo, en vignette de sa carte (« Trouver des clubs »). Le nom de l'auteur est écrit
/// sur la photo et la liste cite une seule fois « Google Maps » en bas (conditions de Google, voir [GoogleAttribution]).
///
/// Coût : une fiche Google et une photo, facturées par Google, la première fois que la carte s'affiche (ensuite en
/// mémoire 15 minutes, comme la fiche du club). Rien n'est demandé pendant un défilement rapide.
class GoogleThumb extends StatefulWidget {
  final ClubModel club;
  final Widget fallback;
  const GoogleThumb({super.key, required this.club, required this.fallback});

  /// Une photo Google est affichée dans la liste : la mention « Google Maps » doit l'être aussi.
  static final ValueNotifier<bool> shown = ValueNotifier(false);

  /// Le même club, tel que le client Google le connaît (`osm:way/1` → `way/1`, club PadelUp → `club/<id>`).
  static ZoneClub? zoneOf(ClubModel club) {
    if (club.latitude == 0 && club.longitude == 0) return null;
    final osmId = ZoneClub.isZoneId(club.id) ? club.id.substring(ZoneClub.idPrefix.length) : 'club/${club.id}';
    return ZoneClub(osmId: osmId, name: club.name, latitude: club.latitude, longitude: club.longitude);
  }

  @override
  State<GoogleThumb> createState() => _GoogleThumbState();
}

class _GoogleThumbState extends State<GoogleThumb> {
  Timer? _wait;
  GooglePhoto? _photo;
  Map<String, String>? _headers;

  @override
  void initState() {
    super.initState();
    // Petite attente : une carte qui ne fait que passer pendant un défilement ne coûte rien.
    _wait = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _load() async {
    final zone = GoogleThumb.zoneOf(widget.club);
    if (zone == null || !GooglePlaces.enabled) return;
    final place = await GooglePlaces.forClub(zone);
    final photo = place?.photos.firstOrNull;
    if (photo == null || !mounted) return;
    final headers = await GooglePlaces.headers();
    if (!mounted || headers == null) return;
    setState(() {
      _photo = photo;
      _headers = headers;
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) return widget.fallback;
    final author = photo.authors.map((a) => a.name).where((n) => n.isNotEmpty).join(', ');
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          GooglePlaces.photoUrl(photo, width: 240),
          headers: _headers,
          fit: BoxFit.cover,
          frameBuilder: (context, child, frame, _) {
            if (frame != null && !GoogleThumb.shown.value) {
              WidgetsBinding.instance.addPostFrameCallback((_) => GoogleThumb.shown.value = true);
            }
            return child;
          },
          errorBuilder: (context, error, stack) => widget.fallback,
        ),
        if (author.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x99000000)],
                ),
              ),
              child: Text(
                author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w500),
              ),
            ),
          ),
      ],
    );
  }
}

/// « Photos : Google Maps », une seule fois sous la liste, dès qu'une photo Google y est affichée.
class GoogleAttribution extends StatelessWidget {
  const GoogleAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: GoogleThumb.shown,
      builder: (context, shown, _) => shown
          ? Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Center(
                child: Text('Photos : Google Maps',
                    style: TextStyle(color: AppColors.textTertiary, fontSize: 11, fontWeight: FontWeight.w500)),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
