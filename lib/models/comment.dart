class Comment {
  final int commentId;
  final int postId;
  final int userID;
  final String commentText;
  final DateTime? createdAt;

  Comment({
    required this.commentId,
    required this.postId,
    required this.userID,
    required this.commentText,
    this.createdAt,
  });

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    return int.tryParse(v.toString()) ?? 0;
  }

  factory Comment.fromMap(Map<String, dynamic> m) {
    return Comment(
      commentId: _toInt(m['commentId'] ?? m['comment_id'] ?? m['id']),
      postId: _toInt(m['postId'] ?? m['post_id'] ?? m['postId']),
      userID: _toInt(m['userID'] ?? m['user_id'] ?? m['userId']),
      commentText: (m['commentText'] ?? m['comment'] ?? '').toString(),
      createdAt:
          m['createdAt'] != null
              ? DateTime.tryParse(m['createdAt'].toString())
              : null,
    );
  }
}
