import 'package:flutter/material.dart';

import '../../services/user_session.dart';

class ClubNewsCommentItem {
  final int commentId;
  final int? parentCommentId;
  final int userId;
  final String authorName;
  final bool isAnonymous;
  String content;
  final String timeAgo;
  int likeCount;
  bool isLiked;
  bool isDeleted;

  ClubNewsCommentItem({
    required this.commentId,
    this.parentCommentId,
    required this.userId,
    required this.authorName,
    this.isAnonymous = false,
    required this.content,
    required this.timeAgo,
    this.likeCount = 0,
    this.isLiked = false,
    this.isDeleted = false,
  });

  String get displayAuthor =>
      isDeleted ? '삭제됨' : (isAnonymous ? '익명' : authorName);

  String get displayContent => isDeleted ? '삭제된 댓글입니다.' : content;

  factory ClubNewsCommentItem.fromMap(Map map) {
    return ClubNewsCommentItem(
      commentId: map['commentId'] is int
          ? map['commentId'] as int
          : int.tryParse(map['commentId'].toString()) ??
                DateTime.now().microsecondsSinceEpoch,
      parentCommentId: map['parentCommentId'] is int
          ? map['parentCommentId'] as int
          : int.tryParse(map['parentCommentId']?.toString() ?? ''),
      userId: map['userId'] is int ? map['userId'] as int : 0,
      authorName: (map['authorName'] ?? map['author'] ?? '익명').toString(),
      isAnonymous: map['isAnonymous'] == true,
      content: (map['content'] ?? '').toString(),
      timeAgo: (map['timeAgo'] ?? '2026.11.23. 17:00').toString(),
      likeCount: map['likeCount'] is int ? map['likeCount'] as int : 0,
      isLiked: map['isLiked'] == true,
      isDeleted: map['isDeleted'] == true,
    );
  }

  Map toMap() {
    return {
      'commentId': commentId,
      'parentCommentId': parentCommentId,
      'userId': userId,
      'authorName': authorName,
      'isAnonymous': isAnonymous,
      'content': content,
      'timeAgo': timeAgo,
      'likeCount': likeCount,
      'isLiked': isLiked,
      'isDeleted': isDeleted,
    };
  }
}

/// 서버에 댓글을 저장하는 함수들 (돌려주는 값: 서버 기준 최신 댓글 목록)
typedef NewsCommentAdd =
    Future<List> Function(String content, bool isAnonymous, int? parentId);
typedef NewsCommentAction = Future<List> Function(int commentId);

class ClubNewsCommentSheet extends StatefulWidget {
  final String postAuthorName;
  final List rawComments;
  final void Function(List) onCommentsChanged;

  /// 넘겨주면 서버에 저장하고 서버가 돌려준 목록으로 갱신, 없으면 화면 안에서만 바뀜
  final NewsCommentAdd? onAdd;
  final NewsCommentAction? onDelete;
  final NewsCommentAction? onLike;

  const ClubNewsCommentSheet({
    super.key,
    required this.postAuthorName,
    required this.rawComments,
    required this.onCommentsChanged,
    this.onAdd,
    this.onDelete,
    this.onLike,
  });

  static Future<void> show(
    BuildContext context, {
    required String postAuthorName,
    required List rawComments,
    required void Function(List) onCommentsChanged,
    NewsCommentAdd? onAdd,
    NewsCommentAction? onDelete,
    NewsCommentAction? onLike,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (sheetContext) => ClubNewsCommentSheet(
        postAuthorName: postAuthorName,
        rawComments: rawComments,
        onCommentsChanged: onCommentsChanged,
        onAdd: onAdd,
        onDelete: onDelete,
        onLike: onLike,
      ),
    );
  }

  @override
  State<ClubNewsCommentSheet> createState() => _ClubNewsCommentSheetState();
}

class _ClubNewsCommentSheetState extends State<ClubNewsCommentSheet> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();

  late List<ClubNewsCommentItem> _comments;
  bool _isCommentAnonymous = false;
  ClubNewsCommentItem? _replyingToComment;

  String get _currentUserName => UserSession.currentNickname;
  int get _currentUserId => UserSession.currentUserId;

  bool _isOwnComment(ClubNewsCommentItem comment) {
    return comment.userId == _currentUserId ||
        comment.authorName == _currentUserName;
  }

  bool _isCommentByPostAuthor(ClubNewsCommentItem comment) {
    if (comment.isDeleted) return false;
    return widget.postAuthorName != '익명' &&
        comment.authorName == widget.postAuthorName;
  }

  String _nowFormatted() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$y.$m.$d. $hh:$mm';
  }

  @override
  void initState() {
    super.initState();
    _comments = widget.rawComments.map((item) {
      if (item is ClubNewsCommentItem) return item;
      if (item is Map) {
        return ClubNewsCommentItem.fromMap(item);
      }
      return ClubNewsCommentItem(
        commentId: DateTime.now().microsecondsSinceEpoch,
        userId: 0,
        authorName: '익명',
        content: item.toString(),
        timeAgo: _nowFormatted(),
      );
    }).toList();
    _commentFocusNode.addListener(_onCommentFocusChanged);
  }

  @override
  void dispose() {
    _commentFocusNode.removeListener(_onCommentFocusChanged);
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  void _onCommentFocusChanged() {
    if (!_commentFocusNode.hasFocus &&
        _commentController.text.trim().isEmpty &&
        _replyingToComment != null) {
      setState(() {
        _replyingToComment = null;
      });
    }
  }

  void _syncToParent() {
    widget.onCommentsChanged(_comments.map((c) => c.toMap()).toList());
  }

  /// 서버 결과로 댓글 목록 교체 (실패하면 안내만 하고 그대로 둠)
  Future<void> _runServer(Future<List> Function() action) async {
    try {
      final fresh = await action();
      if (!mounted) return;
      setState(() {
        _comments = fresh
            .whereType<Map>()
            .map(ClubNewsCommentItem.fromMap)
            .toList();
        _replyingToComment = null;
      });
      _syncToParent();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('댓글을 저장하지 못했어요: $e')));
    }
  }

  Future<bool> _confirmDeleteComment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: const Text(
          '댓글 삭제',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191919),
          ),
        ),
        content: const Text(
          '댓글을 삭제하시겠습니까?',
          style: TextStyle(fontSize: 14.5, color: Color(0xFF333333)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '삭제',
              style: TextStyle(
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _startReply(ClubNewsCommentItem comment) {
    if (comment.isDeleted) return;
    if (_replyingToComment?.commentId == comment.commentId) {
      setState(() {
        _replyingToComment = null;
      });
      _commentFocusNode.unfocus();
      return;
    }
    setState(() {
      _replyingToComment = comment;
    });
    _commentFocusNode.requestFocus();
  }

  void _submitComment() {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final int? targetParentId = _replyingToComment == null
        ? null
        : (_replyingToComment!.parentCommentId ??
              _replyingToComment!.commentId);

    final onAdd = widget.onAdd;
    if (onAdd != null) {
      _commentController.clear();
      _commentFocusNode.unfocus();
      _runServer(() => onAdd(text, _isCommentAnonymous, targetParentId));
      return;
    }

    final newComment = ClubNewsCommentItem(
      commentId: DateTime.now().microsecondsSinceEpoch,
      parentCommentId: targetParentId,
      userId: _currentUserId,
      authorName: _currentUserName,
      isAnonymous: _isCommentAnonymous,
      content: text,
      timeAgo: _nowFormatted(),
    );

    _commentController.clear();
    _commentFocusNode.unfocus();
    setState(() {
      _comments.add(newComment);
      _replyingToComment = null;
    });
    _syncToParent();
  }

  void _toggleCommentLike(ClubNewsCommentItem comment) {
    if (comment.isDeleted) return;
    final onLike = widget.onLike;
    if (onLike != null) {
      _runServer(() => onLike(comment.commentId));
      return;
    }
    setState(() {
      if (comment.isLiked) {
        comment.isLiked = false;
        if (comment.likeCount > 0) comment.likeCount -= 1;
      } else {
        comment.isLiked = true;
        comment.likeCount += 1;
      }
    });
    _syncToParent();
  }

  Future<void> _deleteComment(ClubNewsCommentItem comment) async {
    if (!_isOwnComment(comment) || comment.isDeleted) return;
    final confirmed = await _confirmDeleteComment();
    if (!confirmed || !mounted) return;

    final onDelete = widget.onDelete;
    if (onDelete != null) {
      await _runServer(() => onDelete(comment.commentId));
      return;
    }

    final hasActiveReplies = _comments.any(
      (c) => c.parentCommentId == comment.commentId && !c.isDeleted,
    );

    setState(() {
      if (hasActiveReplies) {
        comment.isDeleted = true;
        comment.content = '삭제된 댓글입니다.';
      } else {
        _comments.removeWhere((c) => c.commentId == comment.commentId);
        if (comment.parentCommentId != null) {
          final parentIdx = _comments.indexWhere(
            (c) => c.commentId == comment.parentCommentId,
          );
          if (parentIdx != -1 && _comments[parentIdx].isDeleted) {
            final stillHasReplies = _comments.any(
              (c) =>
                  c.parentCommentId == comment.parentCommentId && !c.isDeleted,
            );
            if (!stillHasReplies) {
              _comments.removeAt(parentIdx);
            }
          }
        }
      }
      if (_replyingToComment?.commentId == comment.commentId) {
        _replyingToComment = null;
      }
    });
    _syncToParent();
  }

  Widget _buildSingleCommentItem(
    ClubNewsCommentItem comment, {
    bool isReply = false,
  }) {
    if (comment.isDeleted) {
      return Container(
        margin: EdgeInsets.only(
          left: isReply ? 34.0 : 0.0,
          top: isReply ? 10.0 : 0.0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(10.0),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, size: 16.0, color: Color(0xFF9E9E9E)),
            SizedBox(width: 8.0),
            Text(
              '삭제된 댓글입니다.',
              style: TextStyle(fontSize: 13.0, color: Color(0xFF9E9E9E)),
            ),
          ],
        ),
      );
    }

    final showAuthorBadge = _isCommentByPostAuthor(comment);
    final isOwn = _isOwnComment(comment);
    final isReplyingTarget = _replyingToComment?.commentId == comment.commentId;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: EdgeInsets.only(
        left: isReply ? 34.0 : 0.0,
        top: isReply ? 10.0 : 0.0,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isReplyingTarget ? 10.0 : 0.0,
        vertical: isReplyingTarget ? 8.0 : 0.0,
      ),
      decoration: BoxDecoration(
        color: isReplyingTarget ? const Color(0xFFF1F8E9) : Colors.transparent,
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isReply)
            const Padding(
              padding: EdgeInsets.only(top: 6.0, right: 6.0),
              child: Icon(
                Icons.subdirectory_arrow_right,
                size: 16.0,
                color: Color(0xFFBDBDBD),
              ),
            ),
          Container(
            width: isReply ? 30.0 : 34.0,
            height: isReply ? 30.0 : 34.0,
            decoration: const BoxDecoration(
              color: Color(0xFFECEFF1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_outline,
              color: const Color(0xFF90A4AE),
              size: isReply ? 17.0 : 19.0,
            ),
          ),
          const SizedBox(width: 10.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      comment.displayAuthor,
                      style: const TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                    if (showAuthorBadge)
                      Container(
                        margin: const EdgeInsets.only(left: 6.0),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6.0,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isReplyingTarget
                              ? Colors.white
                              : const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                        child: const Text(
                          '작성자',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF8CC63F),
                          ),
                        ),
                      ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _toggleCommentLike(comment),
                      child: Row(
                        children: [
                          Icon(
                            comment.isLiked
                                ? Icons.favorite
                                : Icons.favorite_border,
                            size: 15.0,
                            color: comment.isLiked
                                ? Colors.red
                                : const Color(0xFF9E9E9E),
                          ),
                          if (comment.likeCount > 0) ...[
                            const SizedBox(width: 3.0),
                            Text(
                              '${comment.likeCount}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF757575),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isOwn) ...[
                      const SizedBox(width: 10.0),
                      GestureDetector(
                        onTap: () => _deleteComment(comment),
                        child: const Icon(
                          Icons.delete_outline,
                          size: 16.0,
                          color: Color(0xFF9E9E9E),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3.0),
                Text(
                  comment.displayContent,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF333333),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 5.0),
                Row(
                  children: [
                    Text(
                      comment.timeAgo,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                    const SizedBox(width: 10.0),
                    GestureDetector(
                      onTap: () => _startReply(comment),
                      child: Text(
                        '답글 쓰기',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isReplyingTarget
                              ? const Color(0xFF689F38)
                              : const Color(0xFF757575),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topLevelComments = _comments
        .where((c) => c.parentCommentId == null)
        .toList();
    final activeCount = _comments.where((c) => !c.isDeleted).length;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 12.0),
              child: Column(
                children: [
                  Container(
                    width: 36.0,
                    height: 4.0,
                    margin: const EdgeInsets.only(bottom: 14.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E0E0),
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        '댓글 $activeCount',
                        style: const TextStyle(
                          fontSize: 16.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1.0, color: Color(0xFFEEEEEE)),
            Expanded(
              child: topLevelComments.isEmpty
                  ? const Center(
                      child: Text(
                        '첫 번째 댓글을 남겨보세요.',
                        style: TextStyle(
                          fontSize: 13.0,
                          color: Color(0xFF9E9E9E),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        20.0,
                        16.0,
                        20.0,
                        20.0,
                      ),
                      itemCount: topLevelComments.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 16.0),
                      itemBuilder: (context, index) {
                        final comment = topLevelComments[index];
                        final replies = _comments
                            .where(
                              (c) => c.parentCommentId == comment.commentId,
                            )
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSingleCommentItem(comment),
                            ...replies.map(
                              (reply) =>
                                  _buildSingleCommentItem(reply, isReply: true),
                            ),
                          ],
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 10.0),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.only(left: 12.0, right: 6.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F6F8),
                    borderRadius: BorderRadius.circular(24.0),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _isCommentAnonymous = !_isCommentAnonymous;
                          });
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '익명',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _isCommentAnonymous
                                    ? const Color(0xFF8CC63F)
                                    : const Color(0xFF757575),
                              ),
                            ),
                            const SizedBox(width: 5.0),
                            SizedBox(
                              width: 18.0,
                              height: 18.0,
                              child: Checkbox(
                                value: _isCommentAnonymous,
                                activeColor: const Color(0xFF8CC63F),
                                side: const BorderSide(
                                  color: Color(0xFFBDBDBD),
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4.0),
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: (val) {
                                  setState(() {
                                    _isCommentAnonymous = val ?? false;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1.0,
                        height: 16.0,
                        margin: const EdgeInsets.symmetric(horizontal: 10.0),
                        color: const Color(0xFFE0E0E0),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          focusNode: _commentFocusNode,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitComment(),
                          decoration: InputDecoration(
                            hintText: _replyingToComment != null
                                ? '답글을 남겨 주세요.'
                                : '댓글을 남겨 주세요.',
                            hintStyle: const TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF9E9E9E),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10.0,
                            ),
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF191919),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _submitComment,
                        child: Container(
                          width: 34.0,
                          height: 34.0,
                          decoration: const BoxDecoration(
                            color: Color(0xFF8CC63F),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_upward,
                            color: Colors.white,
                            size: 18.0,
                          ),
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
    );
  }
}
