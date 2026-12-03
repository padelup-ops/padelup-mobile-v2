import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/match_model.dart';
import '../../features/matches/presentation/match_detail_screen.dart';
import '../../features/profile/presentation/player_profile_view_screen.dart';
import '../../features/matches/widgets/match_comments_sheet.dart';

class MatchCard extends StatefulWidget {
  final MatchModel match;
  final String? currentUserId;
  final VoidCallback? onTap;
  final Widget? actionButton;

  const MatchCard({
    super.key,
    required this.match,
    this.currentUserId,
    this.onTap,
    this.actionButton,
  });

  @override
  State<MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<MatchCard> {
  MatchModel get match => widget.match;
  String? get currentUserId => widget.currentUserId;
  VoidCallback? get onTap => widget.onTap;
  Widget? get actionButton => widget.actionButton;

  late int _commentsCount;

  @override
  void initState() {
    super.initState();
    _commentsCount = widget.match.commentsCount;
  }

  @override
  void didUpdateWidget(MatchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match.commentsCount != widget.match.commentsCount) {
      _commentsCount = widget.match.commentsCount;
    }
  }

  String _formatCount(int count) {
    if (count >= 1000000) {
      final val = count / 1000000.0;
      return '${val.toStringAsFixed(val >= 10 || val % 1 == 0 ? 0 : 1)}M';
    } else if (count >= 1000) {
      final val = count / 1000.0;
      return '${val.toStringAsFixed(val >= 10 || val % 1 == 0 ? 0 : 1)}K';
    }
    return count.toString();
  }

  void _openComments(BuildContext context) {
    final uid = currentUserId ?? '';
    final isOrganizer = uid.isNotEmpty && match.organizerId == uid;

    MatchCommentsSheet.show(
      context,
      matchId: match.id,
      isOrganizer: isOrganizer,
      matchTitle: match.title,
      initialCount: _commentsCount,
      onCommentsCountChanged: (newCount) {
        if (mounted) {
          setState(() {
            _commentsCount = newCount;
          });
        }
      },
    );
  }

  Color _getMatchTypeColor(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return AppColors.secondary;
      case MatchType.competitive:
        return AppColors.primaryBlue;
      case MatchType.tournament:
        return AppColors.warning;
      case MatchType.training:
        return AppColors.courtGreen;
    }
  }

  void _defaultOnTap(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MatchDetailScreen(match: match),
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildStatusBadge() {
    if (match.status == MatchStatus.cancelled) {
      return _buildBadge(
        label: 'ANNULÉ',
        icon: Icons.cancel_outlined,
        color: AppColors.error,
      );
    }

    if (match.status == MatchStatus.completed) {
      final uidInt = int.tryParse(currentUserId ?? '');
      final didWin = uidInt != null && match.winnerIds.contains(uidInt);
      final didLose = uidInt != null && match.loserIds.contains(uidInt);

      if (didWin) {
        return _buildBadge(
          label: 'GAGNÉ',
          icon: Icons.emoji_events,
          color: AppColors.secondary,
        );
      } else if (didLose) {
        return _buildBadge(
          label: 'PERDU',
          icon: Icons.close,
          color: AppColors.error,
        );
      } else {
        return _buildBadge(
          label: 'TERMINÉ',
          icon: Icons.check_circle_outline,
          color: AppColors.secondary,
        );
      }
    }

    if (match.status == MatchStatus.inProgress) {
      return _buildBadge(
        label: 'EN COURS',
        icon: Icons.play_circle_outline,
        color: AppColors.warning,
      );
    }

    return null;
  }

  Widget _buildCreatorBadge(BuildContext context) {
    final avatarUrl = match.organizerDisplayAvatar;
    final displayName = match.organizerDisplayName;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (match.organizerId.isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => PlayerProfileViewScreen(userId: match.organizerId),
            ),
          );
        }
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.inputFill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: avatarUrl != null && avatarUrl.isNotEmpty
                    ? Image.network(
                        avatarUrl,
                        width: 22,
                        height: 22,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _buildAvatarFallback(displayName, size: 22),
                      )
                    : _buildAvatarFallback(displayName, size: 22),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                  children: [
                    const TextSpan(text: 'Créé par '),
                    TextSpan(
                      text: displayName,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward_ios, size: 9, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerAvatars() {
    final confirmedPlayers = match.players
        .where((p) => p.status == PlayerStatus.confirmed)
        .take(3)
        .toList();
    final confirmedCount = match.players
        .where((p) => p.status == PlayerStatus.confirmed)
        .length;

    return Row(
      children: [
        SizedBox(
          width: confirmedPlayers.isEmpty
              ? 32
              : (confirmedPlayers.length - 1) * 20.0 + 32,
          height: 32,
          child: Stack(
            children: confirmedPlayers.asMap().entries.map((entry) {
              final index = entry.key;
              final player = entry.value;

              return Positioned(
                left: index * 20.0,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 2),
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                  ),
                  child: player.userAvatar != null && player.userAvatar!.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            player.userAvatar!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildAvatarFallback(
                                player.displayName.isNotEmpty ? player.displayName : 'U',
                              );
                            },
                          ),
                        )
                      : _buildAvatarFallback(
                          player.displayName.isNotEmpty ? player.displayName : 'U',
                        ),
                ),
              );
            }).toList(),
          ),
        ),
        if (confirmedCount > confirmedPlayers.length) ...[
          const SizedBox(width: 8),
          Text(
            '+${confirmedCount - confirmedPlayers.length} de plus',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAvatarFallback(String name, {double size = 32}) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryBlue,
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.w600,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = currentUserId ?? '';
    final isOrganizer = uid.isNotEmpty && match.organizerId == uid;
    final isJoined = uid.isNotEmpty && match.players.any((p) => p.userId == uid);
    final statusBadge = _buildStatusBadge();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap ?? () => _defaultOnTap(context),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _getMatchTypeColor(match.type).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        match.type.displayName.toUpperCase(),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: _getMatchTypeColor(match.type),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (statusBadge != null) ...[
                      const SizedBox(width: 8),
                      statusBadge,
                    ],
                    const Spacer(),
                    if (isOrganizer)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'ORGANISATEUR',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                            fontSize: 9,
                          ),
                        ),
                      )
                    else if (isJoined)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'REJOINT',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  match.title,
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                _buildCreatorBadge(context),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 16,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        match.location.clubName,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildInfoChip(
                      Icons.schedule,
                      '${match.dateTime.day}/${match.dateTime.month} à ${match.dateTime.hour}:${match.dateTime.minute.toString().padLeft(2, '0')}',
                    ),
                    const SizedBox(width: 8),
                    _buildInfoChip(
                      Icons.people,
                      '${match.players.where((p) => p.status == PlayerStatus.confirmed).length}/${match.maxPlayers}',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Niveau ${match.minSkillLevel}-${match.maxSkillLevel}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: match.pricePerPlayer > 0 ? AppColors.primary : AppColors.inputFill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        match.pricePerPlayer > 0
                            ? '€${match.pricePerPlayer.toStringAsFixed(2)}'
                            : 'Gratuit',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: match.pricePerPlayer > 0 ? AppColors.black : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (match.pricePerPlayer > 0)
                      Text(
                        ' par joueur',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                  ],
                ),
                if (match.description != null && match.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    match.description!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildPlayerAvatars()),
                    const SizedBox(width: 12),
                    if (actionButton != null)
                      actionButton!
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Détails',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.black,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Symbols.arrow_forward_ios_rounded,
                              size: 11,
                              color: AppColors.black,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (match.isPublic) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openComments(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Symbols.mode_comment_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Commenter',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => _openComments(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Text(
                            '${_formatCount(_commentsCount)} ${_commentsCount > 1 ? 'commentaires' : 'commentaire'}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
