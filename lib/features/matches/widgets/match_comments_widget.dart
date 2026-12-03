import 'package:flutter/material.dart';
import 'dart:async';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/storage_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../services/match_service.dart';
import '../../../shared/models/match_comment_model.dart';
import '../../profile/presentation/player_profile_view_screen.dart';

class MatchCommentsWidget extends StatefulWidget {
  final String matchId;
  final bool isOrganizer;
  final VoidCallback? onCommentAdded;
  final VoidCallback? onCommentDeleted;
  final ValueChanged<int>? onCommentsCountChanged;

  const MatchCommentsWidget({
    super.key,
    required this.matchId,
    required this.isOrganizer,
    this.onCommentAdded,
    this.onCommentDeleted,
    this.onCommentsCountChanged,
  });

  @override
  State<MatchCommentsWidget> createState() => _MatchCommentsWidgetState();
}

class _MatchCommentsWidgetState extends State<MatchCommentsWidget> {
  final _commentController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _matchService = MatchService.instance;

  List<MatchCommentModel> _comments = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _currentUserId;
  MatchCommentModel? _replyingTo;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _currentUserId = StorageService.getUserId()?.toString();
    _loadComments();

    // Auto-refresh comments every 10 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _loadComments(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    _refreshTimer?.cancel();
    super.dispose();
  }

  int get totalCommentsCount {
    int count = 0;
    for (final c in _comments) {
      count++;
      count += c.replies.length;
    }
    return count;
  }

  Future<void> _loadComments({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final comments = await _matchService.getMatchComments(int.parse(widget.matchId));
      if (mounted) {
        setState(() {
          _comments = comments;
          _isLoading = false;
        });
        widget.onCommentsCountChanged?.call(totalCommentsCount);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
    });

    final parentId = _replyingTo?.id;

    try {
      final result = await _matchService.postMatchComment(
        int.parse(widget.matchId),
        text,
        parentCommentId: parentId,
      );

      if (mounted) {
        if (result['success'] == true) {
          _commentController.clear();
          setState(() {
            _replyingTo = null;
          });
          _focusNode.unfocus();
          await _loadComments(silent: false);
          _scrollToBottom();
          widget.onCommentAdded?.call();
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible de publier votre commentaire. Veuillez réessayer.",
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            "Impossible de publier votre commentaire. Veuillez réessayer.",
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _deleteComment(MatchCommentModel comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Supprimer le commentaire', style: AppTextStyles.h6),
        content: Text(
          'Voulez-vous vraiment supprimer ce commentaire ?',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler', style: AppTextStyles.buttonMedium.copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Supprimer', style: AppTextStyles.buttonMedium.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final res = await _matchService.deleteMatchComment(int.parse(widget.matchId), comment.id);
      if (!mounted) return;
      if (res['success'] == true) {
        await _loadComments(silent: true);
        widget.onCommentDeleted?.call();
      } else {
        AppSnackBar.error(
          context,
          res['message'] ??
              'Impossible de supprimer ce commentaire. Veuillez réessayer.',
        );
      }
    }
  }

  void _startReply(MatchCommentModel comment) {
    setState(() {
      _replyingTo = comment;
    });
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyingTo = null;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _navigateToProfile(int userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlayerProfileViewScreen(userId: userId.toString()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryBlue),
      );
    }

    return Column(
      children: [
        if (_replyingTo != null) _buildReplyingBar(),
        _buildInputField(),
        Expanded(
          child: _comments.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: AppColors.primaryBlue,
                  onRefresh: () => _loadComments(silent: true),
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    itemCount: _comments.length,
                    itemBuilder: (context, index) {
                      return _buildRootCommentItem(_comments[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.question_answer_outlined,
                size: 48,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Aucun commentaire pour le moment',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Une question sur le niveau, les règles ou le match ? Écrivez un commentaire ici, les joueurs et l\'organisateur vous répondront !',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRootCommentItem(MatchCommentModel comment) {
    final canDelete = comment.canDelete || widget.isOrganizer || comment.authorId.toString() == _currentUserId;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main comment card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAuthorHeader(
                  authorId: comment.authorId,
                  name: comment.authorName,
                  avatar: comment.authorAvatar,
                  tier: comment.authorTierName,
                  skillLevel: comment.authorSkillLevel,
                  timeAgo: comment.timeAgo,
                  canDelete: canDelete,
                  onDelete: () => _deleteComment(comment),
                ),
                const SizedBox(height: 10),
                Text(
                  comment.content,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    onTap: () => _startReply(comment),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.reply, size: 15, color: AppColors.primaryBlue),
                          const SizedBox(width: 4),
                          Text(
                            'Répondre',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Replies section (indented)
          if (comment.replies.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 10),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      children: comment.replies.map((reply) => _buildReplyItem(reply)).toList(),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReplyItem(MatchCommentModel reply) {
    final canDelete = reply.canDelete || widget.isOrganizer || reply.authorId.toString() == _currentUserId;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAuthorHeader(
            authorId: reply.authorId,
            name: reply.authorName,
            avatar: reply.authorAvatar,
            tier: reply.authorTierName,
            skillLevel: reply.authorSkillLevel,
            timeAgo: reply.timeAgo,
            canDelete: canDelete,
            onDelete: () => _deleteComment(reply),
            isReply: true,
          ),
          const SizedBox(height: 8),
          Text(
            reply.content,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthorHeader({
    required int authorId,
    required String name,
    required String? avatar,
    required String tier,
    required int skillLevel,
    required String timeAgo,
    required bool canDelete,
    required VoidCallback onDelete,
    bool isReply = false,
  }) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => _navigateToProfile(authorId),
          child: CircleAvatar(
            radius: isReply ? 14 : 17,
            backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.15),
            backgroundImage: (avatar != null && avatar.isNotEmpty)
                ? NetworkImage(avatar)
                : null,
            child: (avatar == null || avatar.isEmpty)
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                      fontSize: isReply ? 11 : 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () => _navigateToProfile(authorId),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    style: AppTextStyles.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Nv. $skillLevel',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.primaryBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Text(
          timeAgo,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textTertiary,
            fontSize: 11,
          ),
        ),
        if (canDelete) ...[
          const SizedBox(width: 4),
          InkWell(
            onTap: onDelete,
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.all(4.0),
              child: Icon(Icons.delete_outline, size: 16, color: AppColors.textTertiary),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReplyingBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppColors.primaryBlue.withValues(alpha: 0.08),
      child: Row(
        children: [
          const Icon(Icons.reply, size: 16, color: AppColors.primaryBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'En réponse à ${_replyingTo!.authorName}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          InkWell(
            onTap: _cancelReply,
            child: const Padding(
              padding: EdgeInsets.all(4.0),
              child: Icon(Icons.close, size: 16, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(bottom: BorderSide(color: AppColors.divider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.divider),
                ),
                child: TextField(
                  controller: _commentController,
                  focusNode: _focusNode,
                  maxLines: 4,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendComment(),
                  enabled: !_isSending,
                  decoration: InputDecoration(
                    hintText: _replyingTo == null
                        ? 'Écrire un commentaire sur le match...'
                        : 'Votre réponse...',
                    hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textTertiary),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: const BoxDecoration(
                color: AppColors.primaryBlue,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send, size: 18, color: Colors.white),
                onPressed: _isSending ? null : _sendComment,
              ),
            ),
          ],
        ),
      );
    }
}
