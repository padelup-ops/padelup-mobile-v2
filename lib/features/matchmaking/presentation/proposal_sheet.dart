import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/matchmaking_service.dart';

class ProposalSheet extends StatefulWidget {
  final Map<String, dynamic> player;
  final VoidCallback onSent;
  const ProposalSheet({super.key, required this.player, required this.onSent});

  @override
  State<ProposalSheet> createState() => _ProposalSheetState();
}

class _ProposalSheetState extends State<ProposalSheet> {
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _timeSlot = 'evening';
  final _msgCtrl = TextEditingController();
  final _locCtrl = TextEditingController();
  bool _sending = false;

  static const _slots = [
    ('morning','🌅 Matin'),('noon','☀️ Midi'),('afternoon','🌤 Après-midi'),
    ('evening','🌆 Soir'),('night','🌙 Nuit'),
  ];

  Future<void> _send() async {
    setState(() => _sending = true);
    final res = await MatchmakingService.instance.sendProposal(
      receiverId: widget.player['user_id'],
      proposedDate: DateFormat('yyyy-MM-dd').format(_date),
      proposedTimeSlot: _timeSlot,
      message: _msgCtrl.text.trim(),
      locationText: _locCtrl.text.trim(),
    );
    setState(() => _sending = false);
    if (res['success']) {
      Navigator.pop(context);
      widget.onSent();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Proposition envoyée à ${widget.player['first_name']} !'), backgroundColor: Colors.green),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'] ?? 'Erreur')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.player['first_name'] ?? widget.player['username'] ?? '';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          Text('Proposer un match à $name', style: AppTextStyles.h5),
          const SizedBox(height: 20),

          // Date
          Text('Date', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: _date,
                firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 60)));
              if (d != null) setState(() => _date = d);
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Icon(Icons.calendar_today, color: AppColors.primary, size: 18),
                const SizedBox(width: 8),
                Text(DateFormat('EEEE d MMMM', 'fr_FR').format(_date), style: AppTextStyles.bodyMedium),
              ]),
            ),
          ),
          const SizedBox(height: 12),

          // Créneau
          Text('Créneau', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: _slots.map((s) {
            final sel = _timeSlot == s.$1;
            return GestureDetector(
              onTap: () => setState(() => _timeSlot = s.$1),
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

          // Lieu
          TextField(
            controller: _locCtrl,
            decoration: InputDecoration(
              labelText: 'Lieu (optionnel)',
              hintText: 'Club Menzah 9, terrain public...',
              prefixIcon: const Icon(Icons.location_on_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true, fillColor: AppColors.surface,
            ),
          ),
          const SizedBox(height: 12),

          // Message
          TextField(
            controller: _msgCtrl,
            maxLines: 2,
            maxLength: 300,
            decoration: InputDecoration(
              labelText: 'Message (optionnel)',
              hintText: 'Un mot pour vous présenter...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true, fillColor: AppColors.surface,
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(width: double.infinity, child: ElevatedButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send, color: Colors.white),
            label: Text(_sending ? 'Envoi...' : 'Envoyer la proposition', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )),
        ]),
      ),
    );
  }
}
