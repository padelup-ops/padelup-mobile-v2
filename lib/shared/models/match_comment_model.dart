class MatchCommentModel {
  final int id;
  final int matchId;
  final int authorId;
  final String authorName;
  final String? authorAvatar;
  final int authorSkillLevel;
  final String authorTierName;
  final String content;
  final int? parentCommentId;
  final List<MatchCommentModel> replies;
  final DateTime createdAt;
  final bool canDelete;

  MatchCommentModel({
    required this.id,
    required this.matchId,
    required this.authorId,
    required this.authorName,
    this.authorAvatar,
    required this.authorSkillLevel,
    required this.authorTierName,
    required this.content,
    this.parentCommentId,
    required this.replies,
    required this.createdAt,
    required this.canDelete,
  });

  factory MatchCommentModel.fromJson(Map<String, dynamic> json) {
    final authorInfo = json['author_info'] as Map<String, dynamic>? ?? {};
    final rawReplies = json['replies'] as List<dynamic>? ?? [];

    final repliesList = rawReplies
        .map((r) => MatchCommentModel.fromJson(r as Map<String, dynamic>))
        .toList();

    // Prefer full_name or display_name, fallback to author_name, then username, then 'Joueur'
    final String? rawFullName = authorInfo['full_name'] as String?;
    final String? rawDisplayName = authorInfo['display_name'] as String?;
    final String? rawAuthorName = json['author_name'] as String?;
    final String? rawName = authorInfo['name'] as String?;
    final String? rawUsername = authorInfo['username'] as String?;

    String authorName = 'Joueur';
    if (rawFullName != null && rawFullName.trim().isNotEmpty) {
      authorName = rawFullName.trim();
    } else if (rawDisplayName != null && rawDisplayName.trim().isNotEmpty) {
      authorName = rawDisplayName.trim();
    } else if (rawAuthorName != null && rawAuthorName.trim().isNotEmpty) {
      authorName = rawAuthorName.trim();
    } else if (rawName != null && rawName.trim().isNotEmpty) {
      authorName = rawName.trim();
    } else if (rawUsername != null && rawUsername.trim().isNotEmpty) {
      authorName = rawUsername.trim();
    }

    return MatchCommentModel(
      id: json['id'] ?? 0,
      matchId: json['match'] ?? 0,
      authorId: authorInfo['id'] ?? (json['author'] ?? 0),
      authorName: authorName,
      authorAvatar: authorInfo['avatar'],
      authorSkillLevel: authorInfo['skill_level'] ?? 5,
      authorTierName: authorInfo['tier_name'] ?? 'Intermédiaire',
      content: json['content'] ?? '',
      parentCommentId: json['parent_comment'],
      replies: repliesList,
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'])?.toLocal() ?? DateTime.now())
          : DateTime.now(),
      canDelete: json['can_delete'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'match': matchId,
      'author': authorId,
      'author_name': authorName,
      'author_info': {
        'id': authorId,
        'username': authorName,
        'avatar': authorAvatar,
        'skill_level': authorSkillLevel,
        'tier_name': authorTierName,
      },
      'content': content,
      'parent_comment': parentCommentId,
      'replies': replies.map((r) => r.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
      'can_delete': canDelete,
    };
  }

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inDays > 365) {
      return 'il y a ${(difference.inDays / 365).floor()} an${(difference.inDays / 365).floor() > 1 ? 's' : ''}';
    } else if (difference.inDays > 30) {
      return 'il y a ${(difference.inDays / 30).floor()} mois';
    } else if (difference.inDays > 0) {
      return 'il y a ${difference.inDays} j';
    } else if (difference.inHours > 0) {
      return 'il y a ${difference.inHours} h';
    } else if (difference.inMinutes > 0) {
      return 'il y a ${difference.inMinutes} min';
    } else {
      return "à l'instant";
    }
  }
}
