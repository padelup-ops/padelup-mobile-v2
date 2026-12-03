import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/notification_model.dart';
import '../../../services/notification_service.dart';
import '../../../services/match_service.dart';
import '../../matches/presentation/match_detail_screen.dart';
import '../../matches/presentation/player_rating_screen.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/widgets/app_snackbar.dart';
import 'friends_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  String? _error;
  List<NotificationModel> _notifications = [];
  String _selectedFilter = 'all'; // 'all' or 'unread'

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final result = await NotificationService.instance.getNotifications();

    setState(() {
      _isLoading = false;

      if (result['success']) {
        _notifications = result['notifications'] as List<NotificationModel>;
      } else {
        _error = result['message'];
      }
    });
  }

  Future<void> _markAsRead(NotificationModel notification) async {
    if (notification.isRead) return;

    await NotificationService.instance.markSingleAsRead(notification.id);

    setState(() {
      final index = _notifications.indexWhere((n) => n.id == notification.id);
      if (index != -1) {
        _notifications[index] = NotificationModel(
          id: notification.id,
          userId: notification.userId,
          type: notification.type,
          typeDisplay: notification.typeDisplay,
          message: notification.message,
          isRead: true,
          createdAt: notification.createdAt,
          matchId: notification.matchId,
          matchInfo: notification.matchInfo,
          friendRequestId: notification.friendRequestId,
          friendRequestInfo: notification.friendRequestInfo,
        );
      }
    });
  }

  Future<void> _deleteNotification(NotificationModel notification) async {
    final deletedId = notification.id;
    final deletedIndex = _notifications.indexWhere((n) => n.id == deletedId);
    final deletedItem = notification;

    setState(() {
      _notifications.removeWhere((n) => n.id == deletedId);
    });

    final result = await NotificationService.instance.deleteNotification(deletedId);

    if (mounted) {
      if (!result['success']) {
        // Rollback if failure
        setState(() {
          if (deletedIndex >= 0 && deletedIndex <= _notifications.length) {
            _notifications.insert(deletedIndex, deletedItem);
          } else {
            _notifications.add(deletedItem);
          }
        });
        AppSnackBar.error(
          context,
          result['message'] ??
              'Impossible de supprimer cette notification. Veuillez réessayer.',
        );
      } else {
        AppSnackBar.info(
          context,
          'Notification supprimée.',
          icon: Icons.delete_outline_rounded,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  Future<void> _confirmDeleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Supprimer toutes les notifications',
          style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Voulez-vous vraiment supprimer toutes vos notifications ? Cette action est irréversible.',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Annuler',
              style: AppTextStyles.buttonMedium.copyWith(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Supprimer tout'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final previousList = List<NotificationModel>.from(_notifications);
      setState(() {
        _notifications.clear();
      });

      final result = await NotificationService.instance.deleteAllNotifications();

      if (mounted) {
        if (!result['success']) {
          setState(() {
            _notifications.addAll(previousList);
          });
          AppSnackBar.error(
            context,
            result['message'] ??
                'Impossible de supprimer vos notifications. Veuillez réessayer.',
          );
        } else {
          AppSnackBar.info(
            context,
            result['message'] ?? 'Toutes vos notifications ont été supprimées.',
            icon: Icons.delete_outline_rounded,
          );
        }
      }
    }
  }

  Future<void> _markAllAsRead() async {
    final result = await NotificationService.instance.markAllAsRead();

    if (mounted) {
      if (result['success']) {
        AppSnackBar.success(
          context,
          result['message'] ??
              'Toutes vos notifications sont marquées comme lues.',
        );
        _loadNotifications(); // Refresh the list
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              'Impossible de marquer vos notifications comme lues. Veuillez réessayer.',
        );
      }
    }
  }

  Future<void> _handleNotificationTap(NotificationModel notification) async {
    // Mark as read
    _markAsRead(notification);

    if (notification.isMatchDeleted) {
      AppSnackBar.info(
        context,
        'Ce match a été supprimé.',
        icon: Icons.event_busy_rounded,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    // Navigate based on notification type
    if (notification.navigationDestination == 'match_rating' &&
        notification.matchId != null) {
      final match = await MatchService.instance.getMatchById(notification.matchId!);
      if (match != null && mounted) {
        final currentUserId = StorageService.getUserId()?.toString();
        final playersToRate = match.players.where((p) =>
          p.status == PlayerStatus.confirmed &&
          p.userId != currentUserId &&
          p.userId != null
        ).toList();

        if (playersToRate.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PlayerRatingScreen(
                match: match,
                playersToRate: playersToRate,
              ),
            ),
          );
          return;
        } else {
          // If no players to rate (e.g. solo or completed), navigate to match details
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MatchDetailScreen(match: match),
            ),
          );
          return;
        }
      } else if (mounted) {
        AppSnackBar.error(context, "Ce match n'est plus disponible.");
      }
    } else if (notification.navigationDestination == 'match_detail' &&
        notification.matchId != null) {
      // Fetch the match first
      final match = await MatchService.instance.getMatchById(notification.matchId!);
      if (match != null && mounted) {
        final openComments = notification.isMatchComment && match.isPublic;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MatchDetailScreen(
              match: match,
              initialTabIndex: 0,
              openComments: openComments,
            ),
          ),
        );
      } else if (mounted) {
        AppSnackBar.error(context, "Ce match n'est plus disponible.");
      }
    } else if (notification.navigationDestination == 'friends') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const FriendsScreen(),
        ),
      );
    }
  }

  IconData _getNotificationIcon(NotificationModel notification) {
    if (notification.isMatchComment) return Icons.mode_comment_outlined;
    if (notification.isMatchEnded) return Icons.star_rate;
    if (notification.isMatchAutoResolved) return Icons.check_circle_outline;
    if (notification.isMatchInvite) return Icons.mail;
    if (notification.isMatchReminder) return Icons.notifications_active_rounded;
    if (notification.isMatchAccepted || notification.isMatchPlayerJoined) return Icons.group_add_rounded;
    if (notification.isMatchPlayerLeft) return Icons.person_remove_rounded;
    if (notification.isMatchPlayerKicked) return Icons.person_off_rounded;
    if (notification.isMatchEdited) return Icons.edit_calendar_rounded;
    if (notification.isMatchDeleted) return Icons.event_busy_rounded;
    if (notification.isPublicMatchCreated) return Icons.sports_tennis_rounded;
    if (notification.isMatchCancelled) return Icons.cancel;
    if (notification.isFriendRequest) return Icons.person_add;
    if (notification.isFriendAccepted) return Icons.check_circle;
    if (notification.isAchievement) return Icons.emoji_events;
    return Icons.notifications;
  }

  Color _getNotificationColor(NotificationModel notification) {
    if (notification.isMatchComment) return AppColors.primaryBlue;
    if (notification.isMatchEnded) return AppColors.primaryBlue;
    if (notification.isMatchAutoResolved) return AppColors.accentGold;
    if (notification.isMatchInvite) return AppColors.primaryBlue;
    if (notification.isMatchReminder) return AppColors.warning;
    if (notification.isMatchAccepted || notification.isMatchPlayerJoined) return AppColors.courtGreen;
    if (notification.isMatchPlayerLeft) return AppColors.warning;
    if (notification.isMatchPlayerKicked) return AppColors.error;
    if (notification.isMatchEdited) return AppColors.primaryBlue;
    if (notification.isMatchDeleted) return AppColors.error;
    if (notification.isPublicMatchCreated) return AppColors.secondary;
    if (notification.isMatchCancelled) return AppColors.error;
    if (notification.isFriendRequest) return AppColors.primaryBlue;
    if (notification.isFriendAccepted) return AppColors.success;
    if (notification.isAchievement) return AppColors.warning;
    return AppColors.textSecondary;
  }

  String _formatNotificationTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 7) {
      return DateFormat('MMM d, y').format(dateTime);
    } else if (difference.inDays > 0) {
      return '${difference.inDays}j';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'À l\'instant';
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: PopupMenuButton<String>(
              tooltip: 'Options',
              icon: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.cardBorder, width: 1.2),
                ),
                child: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              color: AppColors.surface,
              elevation: 4,
              shadowColor: AppColors.black.withValues(alpha: 0.15),
              offset: const Offset(0, 48),
              onSelected: (value) {
                if (value == 'mark_read') {
                  _markAllAsRead();
                } else if (value == 'delete_all') {
                  _confirmDeleteAll();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'mark_read',
                  enabled: unreadCount > 0,
                  child: Row(
                    children: [
                      Icon(
                        Icons.done_all_rounded,
                        size: 20,
                        color: unreadCount > 0 ? AppColors.textPrimary : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Tout marquer comme lu',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: unreadCount > 0 ? AppColors.textPrimary : AppColors.textTertiary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(height: 1),
                PopupMenuItem<String>(
                  value: 'delete_all',
                  enabled: _notifications.isNotEmpty,
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: _notifications.isNotEmpty ? AppColors.error : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Tout supprimer',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: _notifications.isNotEmpty ? AppColors.error : AppColors.textTertiary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.black),
            )
          : _error != null
              ? _buildErrorState()
              : _notifications.isEmpty
                  ? _buildEmptyState()
                  : _buildNotificationsList(),
    );
  }

  Widget _buildFilterSection(int unreadCount) {
    final filters = [
      {'key': 'all', 'label': 'Toutes', 'count': _notifications.length},
      {'key': 'unread', 'label': 'Non lues', 'count': unreadCount},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f['key'];
          final count = f['count'] as int;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedFilter = f['key'] as String;
                });
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.black : AppColors.inputFill,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isSelected ? AppShadows.buttonShadow : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      f['label'] as String,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    if (count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryLime
                              : const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: isSelected ? AppColors.black : AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder, width: 1.2),
            boxShadow: AppShadows.cardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 40,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Impossible de charger les notifications',
                style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loadNotifications,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.black,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: Text(
                    'Réessayer',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({bool isFilterEmpty = false}) {
    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: AppColors.black,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.68,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/empty_notifications.png',
                      width: 160,
                      height: 160,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Container(
                        padding: const EdgeInsets.all(24),
                        decoration: const BoxDecoration(
                          color: AppColors.inputFill,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.mark_email_unread_outlined,
                          color: AppColors.textSecondary,
                          size: 64,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isFilterEmpty ? 'Aucune notification non lue' : 'Aucune notification',
                      style: AppTextStyles.h4.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isFilterEmpty
                          ? 'Vous avez lu toutes vos notifications !'
                          : 'Vos notifications apparaîtront ici dès que vous en recevrez.',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsList() {
    final unreadCount = _notifications.where((n) => !n.isRead).length;
    final displayNotifications = _selectedFilter == 'unread'
        ? _notifications.where((n) => !n.isRead).toList()
        : _notifications;

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: AppColors.black,
      child: Column(
        children: [
          _buildFilterSection(unreadCount),
          Expanded(
            child: displayNotifications.isEmpty
                ? _buildEmptyState(isFilterEmpty: true)
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: displayNotifications.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final notification = displayNotifications[index];
                      return Dismissible(
                        key: ValueKey('notif_${notification.id}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: AppColors.error,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Supprimer',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ],
                          ),
                        ),
                        onDismissed: (_) => _deleteNotification(notification),
                        child: _buildNotificationCard(notification),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notification) {
    final icon = _getNotificationIcon(notification);
    final typeColor = _getNotificationColor(notification);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: notification.isRead
              ? AppColors.cardBorder
              : AppColors.black.withValues(alpha: 0.12),
          width: notification.isRead ? 1.2 : 1.5,
        ),
        boxShadow: notification.isRead ? AppShadows.cardShadow : AppShadows.elevatedCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleNotificationTap(notification),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: notification.isRead
                        ? AppColors.inputFill
                        : AppColors.black,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: notification.isRead
                        ? typeColor
                        : AppColors.primaryLime,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.typeDisplay,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontWeight: FontWeight.w600,
                                color: typeColor,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!notification.isRead) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLime,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'NOUVEAU',
                                style: TextStyle(
                                  color: AppColors.black,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notification.displayMessage,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.w600,
                          color: AppColors.textPrimary,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 13,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatNotificationTime(notification.createdAt),
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textTertiary),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Supprimer',
                  onPressed: () => _deleteNotification(notification),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
