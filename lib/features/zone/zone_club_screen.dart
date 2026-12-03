import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/utils/profile_completion_guard.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/custom_map.dart';
import '../booking/zone_slots_section.dart';
import '../matches/presentation/create_match_screen.dart';
import '../weather/play_weather.dart';
import 'google_place_section.dart';
import 'zone_clubs.dart';
import 'zone_match.dart';

/// Fiche d'un club de la zone (OpenStreetMap), dans le style de la fiche club de l'app : la carte en bandeau,
/// les infos, puis les créneaux et la réservation (Playtomic / Anybuddy) quand le club y est.
class ZoneClubScreen extends StatefulWidget {
  final ZoneClub club;
  final double? distanceKm;

  const ZoneClubScreen({super.key, required this.club, this.distanceKm});

  @override
  State<ZoneClubScreen> createState() => _ZoneClubScreenState();
}

class _ZoneClubScreenState extends State<ZoneClubScreen> {
  ZoneClub get club => widget.club;
  bool _creatingMatch = false;
  late final Future<bool> _matchAvailable = ZoneMatch.available();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                _buildFacts(),
                _buildActions(),
                _buildCreateMatch(),
                // Avant les créneaux : ils se servent aussi du site du club lu chez Google.
                GooglePlaceSection(club: club),
                PlayWeatherSection(
                  latitude: club.latitude,
                  longitude: club.longitude,
                  indoor: club.indoor > 0 && club.outdoor == 0,
                ),
                ZoneSlotsSection(club: club),
                _buildSource(),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      backgroundColor: AppColors.surface,
      leading: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: CustomMap(
          clubs: [club.toClubModel()],
          center: LatLng(club.latitude, club.longitude),
          zoom: 15,
          height: 260,
          enableInteraction: false,
          showUserLocation: false,
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(club.displayName, style: AppTextStyles.h4),
          const SizedBox(height: 6),
          if (club.address.isNotEmpty)
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Expanded(child: Text(club.address, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary))),
              ],
            ),
          if (widget.distanceKm != null) ...[
            const SizedBox(height: 4),
            Text('À ${_km(widget.distanceKm!)}', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textTertiary)),
          ],
        ],
      ),
    );
  }

  Widget _buildFacts() {
    final chips = <Widget>[
      if (club.courts > 0) _chip(Icons.sports_tennis, '${club.courts} terrain${club.courts > 1 ? 's' : ''}'),
      if (club.indoor > 0) _chip(Icons.home_outlined, 'Intérieur'),
      if (club.outdoor > 0) _chip(Icons.wb_sunny_outlined, 'Extérieur'),
      if (club.openingHours.isNotEmpty) _chip(Icons.schedule, club.openingHours),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: AppTextStyles.labelMedium, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: CustomButton(
              text: 'Itinéraire',
              type: ButtonType.outline,
              leading: const Icon(Icons.directions, size: 18, color: AppColors.primaryBlue),
              onPressed: _openDirections,
            ),
          ),
          if (club.phone.isNotEmpty) ...[
            const SizedBox(width: 12),
            Expanded(
              child: CustomButton(
                text: 'Appeler',
                type: ButtonType.outline,
                leading: const Icon(Icons.phone, size: 18, color: AppColors.primaryBlue),
                onPressed: () => _open(Uri.parse('tel:${club.phone.replaceAll(' ', '')}')),
              ),
            ),
          ],
          if (club.website.isNotEmpty) ...[
            const SizedBox(width: 12),
            Expanded(
              child: CustomButton(
                text: 'Site',
                type: ButtonType.outline,
                leading: const Icon(Icons.language, size: 18, color: AppColors.primaryBlue),
                onPressed: () => _open(Uri.parse(club.website.startsWith('http') ? club.website : 'https://${club.website}')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Créer un match dans ce club : il est d'abord ajouté à PadelUp, puis l'écran de création s'ouvre avec ce club.
  Widget _buildCreateMatch() {
    if (club.fromGoogle) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Text(ZoneMatch.googleOnly, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
      );
    }
    // Bouton masqué tant que le serveur n'a pas la route d'ajout des clubs OpenStreetMap.
    return FutureBuilder<bool>(
      future: _matchAvailable,
      builder: (context, snap) => snap.data == true ? _createMatchButton() : const SizedBox.shrink(),
    );
  }

  Widget _createMatchButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: CustomButton(
        text: 'Créer un match ici',
        type: ButtonType.primary,
        isLoading: _creatingMatch,
        leading: const Icon(Icons.add_circle_outline, size: 18, color: AppColors.textOnPrimary),
        onPressed: _createMatch,
      ),
    );
  }

  Future<void> _createMatch() async {
    if (_creatingMatch) return;
    if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) return;
    setState(() => _creatingMatch = true);
    try {
      final serverClub = await ZoneMatch.register(club);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CreateMatchScreen(initialClub: serverClub)),
      );
    } on ZoneMatchException catch (e) {
      if (mounted) AppSnackBar.error(context, e.message);
    } catch (_) {
      if (mounted) AppSnackBar.error(context, 'Impossible d\'ajouter ce club pour le moment.');
    } finally {
      if (mounted) setState(() => _creatingMatch = false);
    }
  }

  Widget _buildSource() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Text(
        '${club.sourceNotice} Ce n\'est pas un club partenaire PadelUp.',
        style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
      ),
    );
  }

  Future<void> _openDirections() async {
    final q = Uri.encodeComponent(club.displayName);
    final apple = Uri.parse('https://maps.apple.com/?q=$q&ll=${club.latitude},${club.longitude}');
    await _open(apple);
  }

  Future<void> _open(Uri uri) async {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static String _km(double km) => km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(km < 10 ? 1 : 0).replaceAll('.', ',')} km';
}
