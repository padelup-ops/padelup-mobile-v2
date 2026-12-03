import 'package:flutter/material.dart';

import '../../../core/services/storage_service.dart';
import '../../../services/match_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/app_prompt_dialog.dart';
import '../../../shared/widgets/app_snackbar.dart';

/// Shown instead of the winner picker when the organizer was the only player:
/// there is nothing to declare, they win by default.
class SoloVictoryDialog extends StatelessWidget {
  final MatchModel match;

  const SoloVictoryDialog({super.key, required this.match});

  /// Records the default win if the backend hasn't yet, then shows the modal.
  /// [onRecorded] runs only when this call recorded the result, so the caller
  /// can refresh its data.
  static Future<void> show(
    BuildContext context,
    MatchModel match, {
    VoidCallback? onRecorded,
  }) async {
    if (match.winnerIds.isEmpty) {
      final matchId = int.tryParse(match.id);
      final result = matchId == null
          ? const {'success': false}
          : await MatchService.instance.finishMatch(
              matchId: matchId,
              winnerIds: [match.organizerId],
              loserIds: const [],
            );
      if (!context.mounted) return;
      if (result['success'] != true) {
        AppSnackBar.error(
          context,
          (result['message'] as String?) ??
              "Impossible d'enregistrer le résultat du match. Veuillez réessayer.",
        );
        return;
      }
      onRecorded?.call();
    }

    await StorageService.markSoloVictorySeen(match.id);
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => SoloVictoryDialog(match: match),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = match.title.trim();
    final matchLabel = title.isEmpty ? 'de ce match' : 'du match « $title »';

    return AppPromptDialog(
      icon: Icons.emoji_events_rounded,
      title: 'Victoire par défaut !',
      message: 'Vous étiez le seul joueur $matchLabel. '
          'La victoire vous revient automatiquement.',
      noteIcon: Icons.group_add_outlined,
      note: 'Invitez des joueurs à vos prochains matchs pour pouvoir '
          'déclarer les vainqueurs.',
      primaryLabel: 'Super !',
    );
  }
}
