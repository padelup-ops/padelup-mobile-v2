import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/matchmaking_service.dart';

class AvailabilitySheet extends StatefulWidget {
  const AvailabilitySheet({super.key});
  @override
  State<AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<AvailabilitySheet> {
  List<dynamic> _availabilities = [];
  bool _loading = true;
  bool _saving = false;

  int? _selectedDay;
  String? _selectedSlot;
  int _radius = 10;
  int _minSkill = 1;
  int _maxSkill = 10;

  static const _days = [(0,'Lundi'),(1,'Mardi'),(2,'Mercredi'),(3,'Jeudi'),(4,'Vendredi'),(5,'Samedi'),(6,'Dimanche')];
  static const _slots = [('morning','🌅 Matin'),('noon','☀️ Midi'),('afternoon','🌤 Après-midi'),('evening','🌆 Soir'),('night','🌙 Nuit')];

  @override
  void initState() {
    super.initState();
    _loadAvailabilities();
  }

  Future<void> _loadAvailabilities() async {
    final res = await MatchmakingService.instance.getAvailabilities();
    setState(() {
      _availabilities = res['success'] ? (res['data'] ?? []) : [];
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_selectedDay == null || _selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sélectionnez un jour et un créneau')));
      return;
    }
    setState(() => _saving = true);
    final res = await MatchmakingService.instance.addAvailability({
      'day_of_week': _selectedDay,
      'time_slot': _selectedSlot,
      'radius_km': _radius,
      'min_skill': _minSkill,
      'max_skill': _maxSkill,
    });
    setState(() => _saving = false);
    if (res['success']) {
      setState(() { _selectedDay = null; _selectedSlot = null; });
      _loadAvailabilities();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : ${res['error']}')));
    }
  }

  Future<void> _delete(int id) async {
    await MatchmakingService.instance.deleteAvailability(id);
    _loadAvailabilities();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85, minChildSize: 0.5, maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(controller: controller, padding: const EdgeInsets.all(20), children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          Text('Mes disponibilités', style: AppTextStyles.h5),
          const SizedBox(height: 4),
          Text('Apparaissez dans le radar des autres joueurs', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 20),

          // Ajout
          Text('Ajouter un créneau', style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Text('Jour', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: _days.map((d) {
            final sel = _selectedDay == d.$1;
            return GestureDetector(
              onTap: () => setState(() => _selectedDay = d.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: sel ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: sel ? AppColors.primary : Colors.grey.shade300),
                ),
                child: Text(d.$2, style: TextStyle(color: sel ? Colors.white : AppColors.textPrimary, fontSize: 13)),
              ),
            );
          }).toList()),
          const SizedBox(height: 12),
          Text('Créneau', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: _slots.map((s) {
            final sel = _selectedSlot == s.$1;
            return GestureDetector(
              onTap: () => setState(() => _selectedSlot = s.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: sel ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: sel ? AppColors.primary : Colors.grey.shade300),
                ),
                child: Text(s.$2, style: TextStyle(color: sel ? Colors.white : AppColors.textPrimary, fontSize: 13)),
              ),
            );
          }).toList()),
          const SizedBox(height: 12),
          Row(children: [
            Text('Rayon : $_radius km', style: AppTextStyles.bodySmall),
            Expanded(child: Slider(
              value: _radius.toDouble(), min: 2, max: 50, divisions: 24,
              activeColor: AppColors.primary,
              onChanged: (v) => setState(() => _radius = v.toInt()),
            )),
          ]),
          Row(children: [
            Text('Niveau : $_minSkill–$_maxSkill', style: AppTextStyles.bodySmall),
            Expanded(child: RangeSlider(
              values: RangeValues(_minSkill.toDouble(), _maxSkill.toDouble()),
              min: 1, max: 10, divisions: 9,
              activeColor: AppColors.primary,
              onChanged: (r) => setState(() { _minSkill = r.start.toInt(); _maxSkill = r.end.toInt(); }),
            )),
          ]),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 14)),
            child: _saving ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
              : const Text('Ajouter cette disponibilité', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          )),

          const Divider(height: 32),
          Text('Créneaux actifs (${_availabilities.length})',
            style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (_loading) const Center(child: CircularProgressIndicator(color: AppColors.primary))
          else if (_availabilities.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('Aucun créneau. Ajoutez-en un pour apparaître dans le radar !',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)))
          else
            ..._availabilities.map((a) {
              const dayMap = {0:'Lundi',1:'Mardi',2:'Mercredi',3:'Jeudi',4:'Vendredi',5:'Samedi',6:'Dimanche'};
              const slotMap = {'morning':'Matin','noon':'Midi','afternoon':'Après-midi','evening':'Soir','night':'Nuit'};
              final day = dayMap[a['day_of_week']] ?? '';
              final slot = slotMap[a['time_slot']] ?? '';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(backgroundColor: AppColors.primary, radius: 18,
                  child: Icon(Icons.schedule, color: Colors.white, size: 16)),
                title: Text('$day — $slot', style: AppTextStyles.bodyMedium),
                subtitle: Text('Rayon ${a['radius_km']} km • Niveau ${a['min_skill']}–${a['max_skill']}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => _delete(a['id']),
                ),
              );
            }),
        ]),
      ),
    );
  }
}
