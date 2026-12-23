import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'matchmaking_service.dart';
import 'radar_screen.dart';

/// Accueil : accès au radar des joueurs, avec le nombre de propositions de match à traiter.
class RadarHomeCard extends StatefulWidget {
  const RadarHomeCard({super.key});

  @override
  State<RadarHomeCard> createState() => _RadarHomeCardState();
}

class _RadarHomeCardState extends State<RadarHomeCard> {
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final p = await MatchmakingService.instance.proposals();
      if (mounted) setState(() => _pending = p.received.where((x) => x.status == 'pending').length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RadarScreen()));
            _refresh();
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Icon(Icons.radar, color: AppColors.textOnPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Radar des joueurs', style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        _pending > 0
                            ? '$_pending proposition${_pending > 1 ? 's' : ''} de match à traiter'
                            : 'Des partenaires à votre niveau, près de chez vous',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: _pending > 0 ? AppColors.textPrimary : AppColors.textSecondary,
                          fontWeight: _pending > 0 ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_pending > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(10)),
                    child: Text('$_pending', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                Icon(Icons.chevron_right, color: AppColors.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
