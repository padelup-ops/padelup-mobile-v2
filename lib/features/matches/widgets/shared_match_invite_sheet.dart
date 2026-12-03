import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/custom_button.dart';

/// Bottom sheet shown when the app is opened from a match share link.
///
/// It sums up the match and offers to join it. Joining itself happens on the
/// match screen ([onOpenMatch] with `autoJoin: true`), which already owns the
/// profile check, the payment confirmation and the error handling.
class SharedMatchInviteSheet extends StatelessWidget {
  final MatchModel match;
  final void Function({required bool autoJoin}) onOpenMatch;

  const SharedMatchInviteSheet({
    super.key,
    required this.match,
    required this.onOpenMatch,
  });

  static Future<void> show(
    BuildContext context, {
    required MatchModel match,
    required void Function({required bool autoJoin}) onOpenMatch,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SharedMatchInviteSheet(match: match, onOpenMatch: onOpenMatch),
    );
  }

  String? get _currentUserId => StorageService.getUserId()?.toString();

  bool get _isOrganizer => _currentUserId != null && match.organizerId == _currentUserId;

  bool get _isJoined =>
      _currentUserId != null &&
      match.players.any((p) => p.userId == _currentUserId && p.status == PlayerStatus.confirmed);

  bool get _isCancelled => match.status == MatchStatus.cancelled;

  bool get _isOver =>
      match.status == MatchStatus.completed ||
      DateTime.now().isAfter(match.dateTime.add(match.duration));

  bool get _canJoin => !_isOrganizer && !_isJoined && !match.isFull && !_isCancelled && !_isOver;

  /// Why the user can't join, or null when they can.
  String? get _blockedReason {
    if (_isCancelled) return 'Ce match a été annulé.';
    if (_isOver) return 'Ce match est terminé.';
    if (_isOrganizer) return 'Vous êtes l\'organisateur de ce match.';
    if (_isJoined) return 'Vous participez déjà à ce match.';
    if (match.isFull) return 'Ce match est complet.';
    return null;
  }

  void _open(BuildContext context, {required bool autoJoin}) {
    Navigator.of(context).pop();
    onOpenMatch(autoJoin: autoJoin);
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = match.players.where((p) => p.status == PlayerStatus.confirmed).toList();
    final spotsLeft = (match.maxPlayers - confirmed.length).clamp(0, match.maxPlayers);
    final reason = _blockedReason;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _Pill(
                    label: 'INVITATION',
                    icon: Icons.mail_outline_rounded,
                    background: AppColors.primaryLime,
                    foreground: AppColors.black,
                  ),
                  const SizedBox(width: 8),
                  _Pill(
                    label: match.isPublic ? 'Match public' : 'Match privé',
                    icon: match.isPublic ? Icons.public_rounded : Icons.lock_outline_rounded,
                    background: AppColors.chipBackground,
                    foreground: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                match.title.isNotEmpty ? match.title : 'Match de padel',
                style: AppTextStyles.h4.copyWith(fontWeight: FontWeight.w700, height: 1.15),
              ),
              const SizedBox(height: 10),
              _OrganizerRow(match: match),
              const SizedBox(height: 20),
              _InfoCard(match: match),
              const SizedBox(height: 16),
              _PlayersRow(match: match, confirmed: confirmed, spotsLeft: spotsLeft),
              const SizedBox(height: 20),
              if (reason != null) ...[
                _StatusBanner(message: reason, isNegative: _isCancelled || _isOver || match.isFull),
                const SizedBox(height: 16),
              ],
              CustomButton(
                text: _canJoin ? 'Rejoindre le match' : 'Voir le match',
                type: _canJoin ? ButtonType.primary : ButtonType.dark,
                height: 54,
                trailing: Icon(
                  Icons.arrow_forward_rounded,
                  size: 20,
                  color: _canJoin ? AppColors.black : AppColors.textOnDark,
                ),
                onPressed: () => _open(context, autoJoin: _canJoin),
              ),
              if (_canJoin) ...[
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => _open(context, autoJoin: false),
                    child: Text(
                      'Voir les détails d\'abord',
                      style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  const _Pill({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;

  const _Avatar({required this.name, required this.url, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final initial = Text(
      name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?',
      style: AppTextStyles.labelMedium.copyWith(
        color: AppColors.black,
        fontWeight: FontWeight.w700,
        fontSize: size * 0.4,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primaryLime,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.surface, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: (url != null && url!.isNotEmpty)
          ? Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => initial,
            )
          : initial,
    );
  }
}

class _OrganizerRow extends StatelessWidget {
  final MatchModel match;

  const _OrganizerRow({required this.match});

  @override
  Widget build(BuildContext context) {
    final name = match.organizerDisplayName;
    return Row(
      children: [
        _Avatar(name: name, url: match.organizerDisplayAvatar, size: 28),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'Organisé par ',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              children: [
                TextSpan(
                  text: name,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final MatchModel match;

  const _InfoCard({required this.match});

  String _price() {
    if (match.pricePerPlayer <= 0) return 'Gratuit';
    final formatted = NumberFormat.simpleCurrency(locale: 'fr_FR', name: match.currency)
        .format(match.pricePerPlayer);
    return '$formatted / joueur';
  }

  @override
  Widget build(BuildContext context) {
    final start = match.dateTime;
    final end = start.add(match.duration);
    final day = toBeginningOfSentenceCase(DateFormat('EEEE d MMMM', 'fr_FR').format(start));
    final time = '${DateFormat.Hm('fr_FR').format(start)} – ${DateFormat.Hm('fr_FR').format(end)}';
    final place = [match.location.clubName, match.location.courtName]
        .where((s) => s.trim().isNotEmpty)
        .join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _InfoRow(icon: Icons.calendar_today_rounded, title: day, subtitle: time),
          if (place.isNotEmpty) ...[
            const SizedBox(height: 14),
            _InfoRow(
              icon: Icons.location_on_outlined,
              title: place,
              subtitle: match.location.address.trim().isNotEmpty ? match.location.address.trim() : null,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _InfoRow(
                  icon: Icons.trending_up_rounded,
                  title: 'Niveau ${match.minSkillLevel} – ${match.maxSkillLevel}',
                  subtitle: 'sur ${match.maxScale}',
                ),
              ),
              Expanded(
                child: _InfoRow(
                  icon: Icons.payments_outlined,
                  title: _price(),
                  subtitle: match.type.displayName,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _InfoRow({required this.icon, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: AppColors.black),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayersRow extends StatelessWidget {
  final MatchModel match;
  final List<PlayerSlot> confirmed;
  final int spotsLeft;

  const _PlayersRow({required this.match, required this.confirmed, required this.spotsLeft});

  @override
  Widget build(BuildContext context) {
    final slots = match.maxPlayers.clamp(confirmed.length, 8);
    return Row(
      children: [
        SizedBox(
          height: 38,
          width: 38 + (slots - 1) * 26.0,
          child: Stack(
            children: [
              for (var i = 0; i < slots; i++)
                Positioned(
                  left: i * 26.0,
                  child: i < confirmed.length
                      ? _Avatar(
                          name: confirmed[i].displayName,
                          url: confirmed[i].userAvatar,
                          size: 38,
                        )
                      : Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.perforatedLine, width: 1.5),
                          ),
                          child: const Icon(Icons.add_rounded, size: 18, color: AppColors.textTertiary),
                        ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${confirmed.length}/${match.maxPlayers} joueurs',
                style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                spotsLeft == 0
                    ? 'Aucune place libre'
                    : spotsLeft == 1
                        ? '1 place libre'
                        : '$spotsLeft places libres',
                style: AppTextStyles.bodySmall.copyWith(
                  color: spotsLeft == 0 ? AppColors.error : AppColors.courtGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String message;
  final bool isNegative;

  const _StatusBanner({required this.message, required this.isNegative});

  @override
  Widget build(BuildContext context) {
    final color = isNegative ? AppColors.error : AppColors.courtGreen;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            isNegative ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
