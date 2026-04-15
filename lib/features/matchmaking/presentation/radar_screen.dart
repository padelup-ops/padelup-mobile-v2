import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/matchmaking_service.dart';
import 'availability_sheet.dart';
import 'proposal_sheet.dart';
import 'proposals_screen.dart';

class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key});

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  List<dynamic> _players = [];
  bool _isLoading = false;
  String? _error;
  double? _userLat;
  double? _userLng;

  double _radiusKm = 15;
  String? _selectedTimeSlot;
  int _minSkill = 1;
  int _maxSkill = 10;

  static const _timeSlots = [
    ('morning', '🌅 Matin'),
    ('noon', '☀️ Midi'),
    ('afternoon', '🌤 Après-midi'),
    ('evening', '🌆 Soir'),
    ('night', '🌙 Nuit'),
  ];

  @override
  void initState() {
    super.initState();
    _loadRadar();
  }

  Future<void> _loadRadar() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() { _error = 'Activez la localisation pour trouver des joueurs.'; _isLoading = false; });
        return;
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) {
        setState(() { _error = 'Permission de localisation refusée.'; _isLoading = false; });
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      _userLat = pos.latitude;
      _userLng = pos.longitude;
      final result = await MatchmakingService.instance.getRadar(
        lat: _userLat!, lng: _userLng!,
        radiusKm: _radiusKm, timeSlot: _selectedTimeSlot,
        minSkill: _minSkill, maxSkill: _maxSkill,
      );
      if (result['success']) {
        setState(() { _players = result['data']['results'] ?? []; });
      } else {
        setState(() { _error = result['error'] ?? 'Erreur de chargement'; });
      }
    } catch (e) {
      setState(() { _error = 'Impossible de charger les joueurs : $e'; });
    } finally {
      setState(() { _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Radar Joueurs', style: AppTextStyles.h5),
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outline, color: AppColors.primary),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProposalsScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined, color: AppColors.primary),
            onPressed: () => showModalBottomSheet(
              context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
              builder: (_) => const AvailabilitySheet(),
            ),
          ),
        ],
      ),
      body: Column(children: [_buildFilters(), Expanded(child: _buildBody())]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadRadar,
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.radar, color: Colors.white),
        label: const Text('Actualiser', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.radar, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text('Rayon : ${_radiusKm.toInt()} km', style: AppTextStyles.bodySmall),
          Expanded(child: Slider(
            value: _radiusKm, min: 2, max: 50, divisions: 24,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _radiusKm = v),
            onChangeEnd: (_) => _loadRadar(),
          )),
        ]),
        SizedBox(height: 34, child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _chip('Tous', null),
            ..._timeSlots.map((ts) => _chip(ts.$2, ts.$1)),
          ],
        )),
        const SizedBox(height: 6),
        Row(children: [
          Text('Niveau ', style: AppTextStyles.bodySmall),
          Text('$_minSkill–$_maxSkill', style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary)),
          const SizedBox(width: 8),
          Expanded(child: RangeSlider(
            values: RangeValues(_minSkill.toDouble(), _maxSkill.toDouble()),
            min: 1, max: 10, divisions: 9,
            activeColor: AppColors.primary,
            onChanged: (r) => setState(() { _minSkill = r.start.toInt(); _maxSkill = r.end.toInt(); }),
            onChangeEnd: (_) => _loadRadar(),
          )),
        ]),
      ]),
    );
  }

  Widget _chip(String label, String? value) {
    final selected = _selectedTimeSlot == value;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: TextStyle(fontSize: 12, color: selected ? Colors.white : AppColors.textSecondary)),
        selected: selected,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        onSelected: (_) { setState(() => _selectedTimeSlot = value); _loadRadar(); },
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [CircularProgressIndicator(color: AppColors.primary), SizedBox(height: 16), Text('Recherche...')],
    ));
    if (_error != null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.location_off, size: 64, color: AppColors.textSecondary),
        const SizedBox(height: 16),
        Text(_error!, textAlign: TextAlign.center, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: _loadRadar, child: const Text('Réessayer')),
      ],
    )));
    if (_players.isEmpty) return Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.people_outline, size: 64, color: AppColors.textSecondary),
        const SizedBox(height: 16),
        Text('Aucun joueur dans ce rayon', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Text('Élargissez le rayon ou ajoutez vos disponibilités', textAlign: TextAlign.center,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true,
            backgroundColor: Colors.transparent, builder: (_) => const AvailabilitySheet()),
          icon: const Icon(Icons.add), label: const Text('Mes disponibilités'),
        ),
      ],
    ));
    return RefreshIndicator(
      onRefresh: _loadRadar, color: AppColors.primary,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        itemCount: _players.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _PlayerCard(player: _players[i], onProposalSent: _loadRadar),
      ),
    );
  }
}

// ---- PlayerCard ----
class _PlayerCard extends StatelessWidget {
  final Map<String, dynamic> player;
  final VoidCallback onProposalSent;
  const _PlayerCard({required this.player, required this.onProposalSent});

  static const _dayMap = {0:'Lun',1:'Mar',2:'Mer',3:'Jeu',4:'Ven',5:'Sam',6:'Dim'};
  static const _slotMap = {'morning':'Matin','noon':'Midi','afternoon':'Après-midi','evening':'Soir','night':'Nuit'};

  String _availLabel(Map avail) {
    if (avail['specific_date'] != null) return 'Le ${avail['specific_date']} • ${_slotMap[avail['time_slot']] ?? ''}';
    final d = _dayMap[avail['day_of_week']] ?? '';
    final s = _slotMap[avail['time_slot']] ?? '';
    return '$d $s'.trim().isNotEmpty ? '$d $s' : 'Disponible';
  }

  @override
  Widget build(BuildContext context) {
    final avail = (player['availability'] as Map?) ?? {};
    final stats = (player['stats'] as Map?) ?? {};
    final hasPending = player['has_pending_proposal'] == true;
    final isFriend = player['is_friend'] == true;
    final tierColors = [Colors.grey,Colors.brown,Colors.orange.shade300,Colors.green.shade400,
      Colors.teal,Colors.blue,Colors.indigo,Colors.purple,Colors.deepOrange,Colors.amber];
    final tier = (player['tier_level'] ?? 1) as int;
    final tierColor = tierColors[(tier - 1).clamp(0, 9)];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            backgroundImage: player['avatar'] != null ? NetworkImage(player['avatar']) : null,
            child: player['avatar'] == null ? Text(
              (player['first_name'] ?? player['username'] ?? '?')[0].toUpperCase(),
              style: TextStyle(fontSize: 22, color: AppColors.primary, fontWeight: FontWeight.bold),
            ) : null,
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(player['first_name'] ?? player['username'] ?? '',
                style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
              if (isFriend) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text('Ami', style: TextStyle(fontSize: 11, color: Colors.green.shade700, fontWeight: FontWeight.w600)),
                ),
              ],
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tierColor.withOpacity(0.4)),
                ),
                child: Text(player['tier_name'] ?? '', style: TextStyle(fontSize: 11, color: tierColor, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              if (player['distance_km'] != null) Row(children: [
                const Icon(Icons.location_on, size: 13, color: AppColors.textSecondary),
                Text('${player['distance_km']} km', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
              ]),
            ]),
          ])),
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${player['skill_level'] ?? '?'}',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primary)),
              Text('/10', style: TextStyle(fontSize: 9, color: AppColors.primary.withOpacity(0.7))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.06), borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            const Icon(Icons.schedule, size: 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(child: Text(_availLabel(avail), style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary))),
            if (avail['radius_km'] != null)
              Text('• rayon ${avail['radius_km']} km',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary.withOpacity(0.7))),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          _chip(Icons.sports_tennis, '${stats['matches_played'] ?? 0} matchs'),
          const SizedBox(width: 8),
          _chip(Icons.emoji_events, '${stats['win_rate'] ?? 0}% victoires'),
        ]),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: hasPending
          ? OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.hourglass_empty, size: 16),
              label: const Text('Proposition envoyée'),
            )
          : ElevatedButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
                builder: (_) => ProposalSheet(player: player, onSent: onProposalSent),
              ),
              icon: const Icon(Icons.send, size: 16, color: Colors.white),
              label: const Text('Proposer un match', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
        ),
      ]),
    );
  }

  Widget _chip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: AppColors.textSecondary),
      const SizedBox(width: 4),
      Text(label, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
    ]),
  );
}
