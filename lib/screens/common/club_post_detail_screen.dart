import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/board_post_models.dart';
import '../../services/api_client.dart';
import '../../services/board_repository.dart';
import '../../services/user_session.dart';
import 'club_post_write_screen.dart';
import '../../widgets/app_image.dart';
import '../../services/share_service.dart';
import '../../services/club_repository.dart';
import 'board_user_profile_screen.dart';

class ClubPostDetailScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final BoardPostModel initialPost;
  final bool? isPresident;

  const ClubPostDetailScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    required this.initialPost,
    this.isPresident,
  });

  @override
  State<ClubPostDetailScreen> createState() => _ClubPostDetailScreenState();
}

class _ClubPostDetailScreenState extends State<ClubPostDetailScreen> {
  late BoardPostModel _post;
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();

  bool _isCommentAnonymous = false;
  BoardCommentModel? _replyingToComment;

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;
  String get _currentUserName => UserSession.currentNickname;
  bool get _isOwnPost => _post.authorName == _currentUserName;

  bool _isOwnComment(BoardCommentModel comment) {
    return comment.authorName == _currentUserName;
  }

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _commentFocusNode.addListener(_onCommentFocusChanged);
    _incrementViewAndRefresh();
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

  Future<void> _incrementViewAndRefresh() async {
    try {
      final refreshed = await BoardRepository.instance.fetchPostDetail(
        widget.clubId,
        _post.postId,
      );
      if (!mounted) return;
      setState(() {
        _post = refreshed;
      });
    } catch (_) {}
  }

  Future<void> _toggleLike() async {
    final updated = await BoardRepository.instance.togglePostLike(
      widget.clubId,
      _post.postId,
    );
    if (!mounted) return;
    setState(() {
      _post = updated;
    });
  }

  void _showNoticeTypeDialog() {
    BoardNoticeType selectedType = _post.noticeType == BoardNoticeType.none
        ? BoardNoticeType.pinned
        : _post.noticeType;
    final pinnedPosts = BoardRepository.instance.getPinnedPosts(widget.clubId);
    final otherPinnedCount = pinnedPosts
        .where((p) => p.postId != _post.postId)
        .length;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Widget buildOption(
              BoardNoticeType type,
              String title,
              String subtitle,
            ) {
              final isSelected = selectedType == type;
              return InkWell(
                onTap: () {
                  setDialogState(() {
                    selectedType = type;
                  });
                },
                borderRadius: BorderRadius.circular(10.0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.0,
                    vertical: 8.0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20.0,
                        color: isSelected
                            ? const Color(0xFF8CC63F)
                            : const Color(0xFFBDBDBD),
                      ),
                      const SizedBox(width: 10.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 14.0,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: const Color(0xFF191919),
                              ),
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF757575),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0),
              ),
              title: const Text(
                '공지 종류 선택',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191919),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildOption(
                    BoardNoticeType.pinned,
                    '필독',
                    otherPinnedCount >= BoardRepository.maxPinnedNotices
                        ? '어느 게시판에서나 최상단 고정 (최대 2개, 초과 시 가장 오래된 필독 공지 자동 전환)'
                        : '어느 게시판에서나 최상단에 고정됩니다. (동아리 내 최대 2개)',
                  ),
                  buildOption(
                    BoardNoticeType.board,
                    '게시판 공지',
                    '해당 게시판 상단에 고정되며 공지 뱃지가 표시됩니다. (개수 제한 없음)',
                  ),
                  if (_post.noticeType != BoardNoticeType.none)
                    buildOption(
                      BoardNoticeType.none,
                      '공지 해제',
                      '일반 게시글로 전환합니다.',
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text(
                    '취소',
                    style: TextStyle(color: Color(0xFF9E9E9E)),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(dialogContext);
                    final updated = await BoardRepository.instance
                        .updatePostNoticeType(
                          widget.clubId,
                          _post.postId,
                          selectedType,
                        );
                    if (!mounted) return;
                    setState(() {
                      _post = updated;
                    });
                    final String message;
                    switch (selectedType) {
                      case BoardNoticeType.pinned:
                        message = '필독 공지로 등록되었습니다.';
                        break;
                      case BoardNoticeType.board:
                        message = '게시판 공지로 등록되었습니다.';
                        break;
                      case BoardNoticeType.none:
                        message = '공지 등록이 해제되었습니다.';
                        break;
                    }
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text(message),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: const Text(
                    '확인',
                    style: TextStyle(
                      color: Color(0xFF8CC63F),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> _showDeleteConfirmDialog({
    required String title,
    required String content,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191919),
          ),
        ),
        content: Text(
          content,
          style: const TextStyle(fontSize: 14.5, color: Color(0xFF333333)),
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

  Future<void> _editPost() async {
    if (!_isOwnPost) return;
    final updatedPost = await Navigator.push<BoardPostModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostWriteScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          isPresident: _effectiveIsPresident,
          editingPost: _post,
        ),
      ),
    );
    if (updatedPost != null && mounted) {
      setState(() {
        _post = updatedPost;
      });
    }
  }

  Future<void> _deletePost() async {
    if (!_isOwnPost && !_effectiveIsPresident) return;
    final confirmed = await _showDeleteConfirmDialog(
      title: '게시글 삭제',
      content: '게시글을 삭제하시겠습니까?',
    );
    if (!confirmed || !mounted) return;

    try {
      await BoardRepository.instance.deletePost(widget.clubId, _post.postId);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('삭제하지 못했어요: ${e.message}')),
      );
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  void _startReply(BoardCommentModel comment) {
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

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final int? targetParentId = _replyingToComment == null
        ? null
        : (_replyingToComment!.parentCommentId ??
              _replyingToComment!.commentId);

    final updated = await BoardRepository.instance.addComment(
      widget.clubId,
      _post.postId,
      authorName: _currentUserName,
      content: text,
      isAnonymous: _isCommentAnonymous,
      parentCommentId: targetParentId,
    );
    if (!mounted) return;
    _commentController.clear();
    _commentFocusNode.unfocus();
    setState(() {
      _post = updated;
      _replyingToComment = null;
    });
  }

  Future<void> _deleteComment(BoardCommentModel comment) async {
    if (!_isOwnComment(comment) || comment.isDeleted) return;
    final confirmed = await _showDeleteConfirmDialog(
      title: '댓글 삭제',
      content: '댓글을 삭제하시겠습니까?',
    );
    if (!confirmed || !mounted) return;

    final updated = await BoardRepository.instance.deleteComment(
      widget.clubId,
      _post.postId,
      comment.commentId,
    );
    if (!mounted) return;
    setState(() {
      _post = updated;
      if (_replyingToComment?.commentId == comment.commentId) {
        _replyingToComment = null;
      }
    });
  }

  Future<void> _toggleCommentLike(BoardCommentModel comment) async {
    if (comment.isDeleted) return;
    final updated = await BoardRepository.instance.toggleCommentLike(
      widget.clubId,
      _post.postId,
      comment.commentId,
      currentUserName: _currentUserName,
    );
    if (!mounted) return;
    setState(() {
      _post = updated;
    });
  }

  /// 폰 공유 창 (카톡·인스타 등). 받은 사람이 링크를 누르면 이 글이 바로 열림
  void _sharePost() {
    ShareService.share(
      context,
      title: _post.title,
      message: '[${widget.clubName}] ${_post.title}',
      imagePath: ClubRepository.instance.findClubByName(widget.clubName)?.logoUrl,
      url: ShareService.link({
        'share': 'post',
        'club': '${widget.clubId}',
        'post': '${_post.postId}',
      }),
    );
  }

  /// 작성자 프로필 열기 (익명·삭제 글은 서버가 번호를 안 보내서 열리지 않음)
  void _openProfile(int? userId, String name) {
    if (userId == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BoardUserProfileScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          userId: userId,
          userName: name,
        ),
      ),
    );
  }

  bool _isCommentByPostAuthor(BoardCommentModel comment) {
    if (comment.isDeleted) return false;
    if (comment.isPostAuthor) return true;
    if (_post.authorName != '익명' && comment.authorName == _post.authorName) {
      return true;
    }
    return false;
  }

  Widget _buildSingleCommentItem(
    BoardCommentModel comment, {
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
                    GestureDetector(
                      onTap: () => _openProfile(
                        comment.authorId,
                        comment.displayAuthor,
                      ),
                      child: Text(
                        comment.displayAuthor,
                        style: const TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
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
                      comment.formattedFullDateTime,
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
    final isPresident = _effectiveIsPresident;
    final canShowPostMenu = isPresident || _isOwnPost;
    final imageList = _post.imageAttachments;
    final fileList = _post.fileAttachments;

    final topLevelComments = _post.comments
        .where((c) => c.parentCommentId == null)
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios,
            color: Color(0xFF191919),
            size: 20.0,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Text(
          widget.clubName,
          style: const TextStyle(
            color: Color(0xFF191919),
            fontSize: 18.0,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (canShowPostMenu)
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert,
                color: Color(0xFF555555),
                size: 21.0,
              ),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
              ),
              onSelected: (value) {
                if (value == 'notice') {
                  _showNoticeTypeDialog();
                } else if (value == 'edit') {
                  _editPost();
                } else if (value == 'delete') {
                  _deletePost();
                }
              },
              itemBuilder: (context) => [
                if (isPresident)
                  const PopupMenuItem<String>(
                    value: 'notice',
                    child: Text('공지로 등록', style: TextStyle(fontSize: 14.0)),
                  ),
                if (_isOwnPost)
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('수정하기', style: TextStyle(fontSize: 14.0)),
                  ),
                // 삭제: 작성자 본인 또는 회장 (서버도 같은 규칙)
                if (_isOwnPost || isPresident)
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(
                      '게시글 삭제',
                      style: TextStyle(
                        fontSize: 14.0,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ),
              ],
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFEEEEEE), height: 1.0),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_post.boardCategory} >',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF8CC63F),
                          ),
                        ),
                        const SizedBox(height: 10.0),

                        // 제목 (필독 또는 공지 뱃지는 제목 왼쪽)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_post.isNotice)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 4.0,
                                  right: 8.0,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7.0,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _post.isPinned
                                        ? const Color(0xFFFEE2E2)
                                        : const Color(0xFFF1F8E9),
                                    borderRadius: BorderRadius.circular(4.0),
                                  ),
                                  child: Text(
                                    _post.isPinned ? '필독' : '공지',
                                    style: TextStyle(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.bold,
                                      color: _post.isPinned
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF8CC63F),
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Text(
                                _post.title,
                                style: const TextStyle(
                                  fontSize: 20.0,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF191919),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14.0),

                        // 글쓴이를 누르면 프로필 (익명 글은 열리지 않음)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              _openProfile(_post.authorId, _post.displayAuthor),
                          child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 38.0,
                              height: 38.0,
                              decoration: const BoxDecoration(
                                color: Color(0xFFECEFF1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.person_outline,
                                color: Color(0xFF90A4AE),
                                size: 22.0,
                              ),
                            ),
                            const SizedBox(width: 10.0),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _post.displayAuthor,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF191919),
                                  ),
                                ),
                                const SizedBox(height: 2.0),
                                Text(
                                  '${_post.formattedFullDateTime} · 조회 ${_post.viewCount}',
                                  style: const TextStyle(
                                    fontSize: 12.0,
                                    color: Color(0xFF9E9E9E),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(height: 1.0, color: Color(0xFFEEEEEE)),
                        ),
                        Text(
                          _post.content,
                          style: const TextStyle(
                            fontSize: 14.5,
                            color: Color(0xFF333333),
                            height: 1.65,
                          ),
                        ),

                        // 첨부 사진 영역
                        if (imageList.isNotEmpty) ...[
                          const SizedBox(height: 18.0),
                          Column(
                            children: imageList.map((img) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10.0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12.0),
                                  child: appImage(
                                    img.fileUrl,
                                    width: double.infinity,
                                    height: 200.0,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(
                                              width: double.infinity,
                                              height: 160.0,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF1F8E9),
                                                borderRadius:
                                                    BorderRadius.circular(12.0),
                                              ),
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  const Icon(
                                                    Icons.image_outlined,
                                                    size: 36.0,
                                                    color: Color(0xFF8CC63F),
                                                  ),
                                                  const SizedBox(height: 6.0),
                                                  Text(
                                                    img.fileName,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      color: Color(0xFF555555),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        // 첨부 파일 카드 영역
                        if (fileList.isNotEmpty) ...[
                          const SizedBox(height: 18.0),
                          Column(
                            children: fileList.map((file) {
                              return InkWell(
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${file.fileName} 다운로드를 시작합니다.',
                                      ),
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(12.0),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8.0),
                                  padding: const EdgeInsets.all(14.0),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12.0),
                                    border: Border.all(
                                      color: const Color(0xFFE5E7EB),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40.0,
                                        height: 40.0,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF3F4F6),
                                          borderRadius: BorderRadius.circular(
                                            8.0,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.description_outlined,
                                          color: Color(0xFF555555),
                                          size: 21.0,
                                        ),
                                      ),
                                      const SizedBox(width: 12.0),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              file.fileName,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF191919),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2.0),
                                            Text(
                                              file.formattedSize,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: Color(0xFF9E9E9E),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.download_outlined,
                                        color: Color(0xFF555555),
                                        size: 21.0,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        // 태그 목록
                        if (_post.tags.isNotEmpty) ...[
                          const SizedBox(height: 16.0),
                          Wrap(
                            spacing: 6.0,
                            runSpacing: 6.0,
                            children: _post.tags.map((tag) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10.0,
                                  vertical: 5.0,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F8E9),
                                  borderRadius: BorderRadius.circular(16.0),
                                ),
                                child: Text(
                                  '#$tag',
                                  style: const TextStyle(
                                    fontSize: 12.0,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF8CC63F),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        const SizedBox(height: 20.0),

                        // 하단 좋아요 · 댓글 수 · 공유 바
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _toggleLike,
                              child: Row(
                                children: [
                                  Icon(
                                    _post.isLiked
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    size: 19.0,
                                    color: _post.isLiked
                                        ? Colors.red
                                        : const Color(0xFF757575),
                                  ),
                                  const SizedBox(width: 5.0),
                                  Text(
                                    '${_post.likeCount}',
                                    style: const TextStyle(
                                      fontSize: 13.0,
                                      color: Color(0xFF757575),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18.0),
                            Row(
                              children: [
                                const Icon(
                                  Icons.chat_bubble_outline,
                                  size: 18.0,
                                  color: Color(0xFF757575),
                                ),
                                const SizedBox(width: 5.0),
                                Text(
                                  '${_post.commentCount}',
                                  style: const TextStyle(
                                    fontSize: 13.0,
                                    color: Color(0xFF757575),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 18.0),
                            GestureDetector(
                              onTap: _sharePost,
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.share_outlined,
                                    size: 18.0,
                                    color: Color(0xFF757575),
                                  ),
                                  SizedBox(width: 5.0),
                                  Text(
                                    '공유',
                                    style: TextStyle(
                                      fontSize: 13.0,
                                      color: Color(0xFF757575),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Container(height: 8.0, color: const Color(0xFFF5F6F8)),

                  // 댓글 및 대댓글 영역
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '댓글 ${_post.commentCount}',
                          style: const TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                          ),
                        ),
                        const SizedBox(height: 16.0),
                        if (topLevelComments.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24.0),
                            child: Center(
                              child: Text(
                                '첫 번째 댓글을 남겨보세요.',
                                style: TextStyle(
                                  fontSize: 13.0,
                                  color: Color(0xFF9E9E9E),
                                ),
                              ),
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: topLevelComments.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 16.0),
                            itemBuilder: (context, index) {
                              final comment = topLevelComments[index];
                              final replies = _post.comments
                                  .where(
                                    (c) =>
                                        c.parentCommentId == comment.commentId,
                                  )
                                  .toList();

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildSingleCommentItem(comment),
                                  ...replies.map(
                                    (reply) => _buildSingleCommentItem(
                                      reply,
                                      isReply: true,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 하단 고정 댓글 입력창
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
    );
  }
}
