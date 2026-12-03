import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'match_comments_widget.dart';

class MatchCommentsSheet extends StatefulWidget {
  final String matchId;
  final bool isOrganizer;
  final String? matchTitle;
  final int? initialCount;
  final VoidCallback? onCommentAdded;
  final VoidCallback? onCommentDeleted;
  final ValueChanged<int>? onCommentsCountChanged;

  const MatchCommentsSheet({
    super.key,
    required this.matchId,
    required this.isOrganizer,
    this.matchTitle,
    this.initialCount,
    this.onCommentAdded,
    this.onCommentDeleted,
    this.onCommentsCountChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required String matchId,
    required bool isOrganizer,
    String? matchTitle,
    int? initialCount,
    VoidCallback? onCommentAdded,
    VoidCallback? onCommentDeleted,
    ValueChanged<int>? onCommentsCountChanged,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MatchCommentsSheet(
        matchId: matchId,
        isOrganizer: isOrganizer,
        matchTitle: matchTitle,
        initialCount: initialCount,
        onCommentAdded: onCommentAdded,
        onCommentDeleted: onCommentDeleted,
        onCommentsCountChanged: onCommentsCountChanged,
      ),
    );
  }

  @override
  State<MatchCommentsSheet> createState() => _MatchCommentsSheetState();
}

class _MatchCommentsSheetState extends State<MatchCommentsSheet> {
  int? _count;

  @override
  void initState() {
    super.initState();
    _count = widget.initialCount;
  }

  void _handleCountChanged(int newCount) {
    if (mounted) {
      setState(() {
        _count = newCount;
      });
    }
    widget.onCommentsCountChanged?.call(newCount);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final screenHeight = MediaQuery.of(context).size.height;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: screenHeight * 0.82,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Drag handle
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),

              // Sheet header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 20,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Commentaires',
                                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
                              ),
                              if (_count != null && _count! > 0) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '$_count',
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.primaryBlue,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (widget.matchTitle != null && widget.matchTitle!.isNotEmpty)
                            Text(
                              widget.matchTitle!,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Fermer',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.divider),

              // Comments list & top input
              Expanded(
                child: MatchCommentsWidget(
                  matchId: widget.matchId,
                  isOrganizer: widget.isOrganizer,
                  onCommentAdded: widget.onCommentAdded,
                  onCommentDeleted: widget.onCommentDeleted,
                  onCommentsCountChanged: _handleCountChanged,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
