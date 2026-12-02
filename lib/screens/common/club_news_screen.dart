import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../services/api_client.dart';
import '../../services/club_repository.dart';
import '../../services/news_repository.dart';
import '../../services/share_service.dart';
import 'club_news_comment_sheet.dart';
import 'club_news_photo_picker_screen.dart';
import '../../widgets/app_image.dart';

class ClubNewsScreen extends StatefulWidget {
  final String clubName;
  final String clubLogo;
  final bool? isPresident;
  final int? clubId;

  /// 공유 링크로 들어왔을 때 맨 위에 보여 줄 소식 번호
  final int? focusNewsId;

  // AppRole.isPresident와 동기화
  static bool get isPresidentMode => AppRole.isPresident;
  static set isPresidentMode(bool value) => AppRole.isPresident = value;

  const ClubNewsScreen({
    super.key,
    required this.clubName,
    this.clubLogo = 'assets/images/logo-dforce.png',
    this.isPresident,
    this.clubId,
    this.focusNewsId,
  });

  bool get effectiveIsPresident => isPresident ?? AppRole.isPresident;

  /// 동아리 소식 목록 (서버에서 받은 값으로 NewsRepository가 채움)
  static final List savedNewsList = [];

  static List getPostsForClub(String clubName) {
    final posts = savedNewsList
        .where((post) => post['clubName'] == clubName)
        .toList();

    posts.sort((a, b) {
      final bool aPinned = a['isPinned'] == true;
      final bool bPinned = b['isPinned'] == true;
      if (aPinned && !bPinned) return -1;
      if (!aPinned && bPinned) return 1;
      return 0;
    });

    return posts;
  }

  /// (예전 가짜 데이터용) 이제는 서버에서 받아오므로 아무것도 하지 않음
  static void ensureClubInitialized(String clubName, List? seedImages) {}

  @override
  State<ClubNewsScreen> createState() => _ClubNewsScreenState();
}

class _ClubNewsScreenState extends State<ClubNewsScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 서버에서 이 동아리 소식 받아오기
  Future<void> _load() async {
    try {
      await NewsRepository.instance.loadClub(
        widget.clubName,
        clubId: widget.clubId,
      );
    } catch (e) {
      _snack('소식을 불러오지 못했어요: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _navigateAndAddNewPost() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubNewsPhotoPickerScreen(
          clubName: widget.clubName,
          clubLogo: widget.clubLogo,
        ),
      ),
    );

    if (result != null && result is Map) {
      final newPost = Map.from(result);
      newPost['clubName'] = widget.clubName;
      newPost['isPinned'] = false;
      setState(() {
        ClubNewsScreen.savedNewsList.insert(0, newPost);
      });
    }
  }

  void _showPinConfirmDialog(Map post) {
    final bool currentlyPinned = post['isPinned'] == true;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          currentlyPinned ? '게시물을 메인에서 내릴까요?' : '게시물을 메인에 올릴까요?',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18.0),
        ),
        content: Text(
          currentlyPinned
              ? '더 이상 동아리 소식 상단에 자동으로 나타나지 않습니다.'
              : '동아리 소식 상단에 고정되며, 기존에 고정되어 있던 메인 게시물은 해제됩니다.',
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await NewsRepository.instance.togglePin(widget.clubName, post);
              } on ApiException catch (e) {
                _snack(e.message);
                return;
              }
              if (!mounted) return;
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    currentlyPinned ? '게시물이 메인에서 내려갔습니다.' : '게시물이 메인에 올라왔습니다.',
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
            child: Text(
              currentlyPinned ? '메인에서 내리기' : '메인에 올리기',
              style: const TextStyle(
                color: Color(0xFF8CC63F),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmDialog(Map post) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          '게시물 삭제',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.0),
        ),
        content: const Text('정말로 이 게시물을 삭제하시겠습니까?\n삭제된 게시물은 복구할 수 없습니다.'),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await NewsRepository.instance.delete(widget.clubName, post);
              } on ApiException catch (e) {
                _snack(e.message);
                return;
              }
              if (!mounted) return;
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('게시물이 삭제되었습니다.'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
            child: const Text(
              '삭제',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  List _normalizeComments(List rawComments) {
    return rawComments.asMap().entries.map((entry) {
      final idx = entry.key;
      final item = entry.value;
      if (item is Map) {
        final map = Map.from(item);
        return {
          'commentId': map['commentId'] ?? (idx + 1),
          'parentCommentId': map['parentCommentId'],
          'userId': map['userId'] ?? 0,
          'authorName':
              (map['authorName'] ?? map['user'] ?? map['author'] ?? '익명')
                  .toString(),
          'isAnonymous': map['isAnonymous'] == true,
          'content': (map['content'] ?? map['text'] ?? '').toString(),
          'timeAgo': (map['timeAgo'] ?? map['time'] ?? '방금').toString(),
          'likeCount': map['likeCount'] is int
              ? map['likeCount'] as int
              : (map['isLiked'] == true ? 1 : 0),
          'isLiked': map['isLiked'] == true,
          'isDeleted': map['isDeleted'] == true,
        };
      }
      return {
        'commentId': idx + 1,
        'userId': 0,
        'authorName': '익명',
        'isAnonymous': false,
        'content': item.toString(),
        'timeAgo': '방금',
        'likeCount': 0,
        'isLiked': false,
      };
    }).toList();
  }

  void _showCommentsBottomSheet(BuildContext context, Map post) {
    final normalized = _normalizeComments(
      (post['comments'] as List?) ?? const [],
    );

    ClubNewsCommentSheet.show(
      context,
      postAuthorName: post['authorName']?.toString() ?? widget.clubName,
      rawComments: normalized,
      onCommentsChanged: (updatedComments) {
        setState(() {
          post['comments'] = updatedComments;
        });
      },
      // 댓글 작성·삭제·좋아요는 서버에 저장하고, 서버가 돌려준 최신 목록으로 갱신
      onAdd: (content, isAnonymous, parentId) => NewsRepository.instance
          .addComment(
            post,
            content: content,
            isAnonymous: isAnonymous,
            parentCommentId: parentId,
          )
          .then(_normalizeComments),
      onDelete: (commentId) => NewsRepository.instance
          .deleteComment(post, commentId)
          .then(_normalizeComments),
      onLike: (commentId) => NewsRepository.instance
          .likeComment(post, commentId)
          .then(_normalizeComments),
    );
  }

  /// 폰 공유 창 (카톡·인스타 등). 받은 사람이 링크를 누르면 이 소식이 바로 열림
  void _sharePost(Map post) {
    final clubId = NewsRepository.instance.clubIdOf(
      widget.clubName,
      clubId: widget.clubId,
    );
    final newsId = post['newsId'];
    if (clubId == null || newsId == null) {
      _snack('공유할 수 없는 소식이에요.');
      return;
    }
    final content = (post['content'] ?? '').toString().trim();
    final preview = content.length > 40
        ? '${content.substring(0, 40)}…'
        : content;
    ShareService.share(
      context,
      title: '${widget.clubName} 소식',
      message: '[${widget.clubName} 소식] $preview',
      imagePath: (post['image'] is List && (post['image'] as List).isNotEmpty)
          ? (post['image'] as List).first.toString()
          : widget.clubLogo,
      url: ShareService.link({
        'share': 'news',
        'club': '$clubId',
        'news': '$newsId',
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 이 동아리의 회장일 때만 글쓰기·고정·삭제 (다른 동아리 회장이어도 여기선 회원)
    final int? clubId = NewsRepository.instance.clubIdOf(
      widget.clubName,
      clubId: widget.clubId,
    );
    final bool canManage = clubId != null
        ? ClubRepository.instance.isPresidentOf(clubId)
        : widget.effectiveIsPresident;
    final clubPosts = ClubNewsScreen.getPostsForClub(widget.clubName);
    // 공유받은 소식은 맨 위로
    if (widget.focusNewsId != null) {
      final i = clubPosts.indexWhere(
        (p) => p['newsId']?.toString() == widget.focusNewsId.toString(),
      );
      if (i > 0) clubPosts.insert(0, clubPosts.removeAt(i));
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '동아리 소식',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
            )
          : clubPosts.isEmpty
          ? const Center(
              child: Text(
                '등록된 동아리 소식이 없습니다.',
                style: TextStyle(color: Color(0xFF9E9E9E), fontSize: 15.0),
              ),
            )
          : ListView.separated(
              itemCount: clubPosts.length,
              separatorBuilder: (context, index) => const Divider(
                height: 8.0,
                thickness: 8.0,
                color: Color(0xFFF5F5F5),
              ),
              itemBuilder: (context, index) {
                final post = clubPosts[index];
                return _PostItem(
                  post: post,
                  clubName: widget.clubName,
                  clubLogo: widget.clubLogo,
                  isPresident: canManage,
                  onShowComments: () => _showCommentsBottomSheet(context, post),
                  onShowShare: () => _sharePost(post),
                  onPinToggle: () => _showPinConfirmDialog(post),
                  onDelete: () => _showDeleteConfirmDialog(post),
                );
              },
            ),
      floatingActionButton: canManage
          ? FloatingActionButton(
              onPressed: _navigateAndAddNewPost,
              backgroundColor: const Color(0xFF8CC63F),
              elevation: 4.0,
              shape: const CircleBorder(),
              child: const Icon(Icons.add, color: Colors.white, size: 28.0),
            )
          : null,
    );
  }
}

class _PostItem extends StatefulWidget {
  final Map post;
  final String clubName;
  final String clubLogo;
  final bool isPresident;
  final VoidCallback onShowComments;
  final VoidCallback onShowShare;
  final VoidCallback onPinToggle;
  final VoidCallback onDelete;

  const _PostItem({
    required this.post,
    required this.clubName,
    required this.clubLogo,
    required this.isPresident,
    required this.onShowComments,
    required this.onShowShare,
    required this.onPinToggle,
    required this.onDelete,
  });

  @override
  State<_PostItem> createState() => _PostItemState();
}

class _PostItemState extends State<_PostItem> {
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final bool isPinned = post['isPinned'] == true;
    final bool isLiked = post['isLiked'] == true;
    final int likeCount = post['likes'] as int;
    final int commentCount = (post['comments'] as List).length;
    final dynamic imageInfo = post['image'];

    final List<String> rawImages = imageInfo is List
        ? imageInfo.map((e) => e.toString()).toList()
        : [if (imageInfo != null) imageInfo.toString()];
    // 사진 없는 소식이면 동아리 로고를 대신 보여줌
    final List<String> images = rawImages.where((e) => e.isNotEmpty).isEmpty
        ? [widget.clubLogo]
        : rawImages.where((e) => e.isNotEmpty).toList();
    final bool isMultiImage = images.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isPinned)
          const Padding(
            padding: EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 0.0),
            child: Row(
              children: [
                Icon(Icons.push_pin, size: 15.0, color: Color(0xFF8CC63F)),
                SizedBox(width: 4.0),
                Text(
                  '메인에 올림',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.normal,
                    color: Color(0xFF8CC63F),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(20.0, isPinned ? 8.0 : 16.0, 20.0, 12.0),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8.0),
                child: appImage(
                  widget.clubLogo,
                  width: 40.0,
                  height: 40.0,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 40.0,
                    height: 40.0,
                    color: const Color(0xFF263238),
                    child: const Icon(
                      Icons.group,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.clubName,
                      style: const TextStyle(
                        fontSize: 15.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      post['timeAgo'].toString(),
                      style: const TextStyle(
                        fontSize: 12.0,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isPresident)
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.menu,
                    color: Color(0xFF555555),
                    size: 22.0,
                  ),
                  color: Colors.white,
                  elevation: 3.0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  onSelected: (value) {
                    if (value == 'pin') {
                      widget.onPinToggle();
                    } else if (value == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                            size: 18.0,
                            color: const Color(0xFF191919),
                          ),
                          const SizedBox(width: 10.0),
                          Text(
                            isPinned ? '메인에서 내리기' : '메인에 올리기',
                            style: const TextStyle(
                              fontSize: 14.0,
                              color: Color(0xFF191919),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 18.0,
                            color: Colors.red,
                          ),
                          SizedBox(width: 10.0),
                          Text(
                            '게시물 삭제',
                            style: TextStyle(fontSize: 14.0, color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        AspectRatio(
          aspectRatio: 1.0,
          child: PageView.builder(
            itemCount: images.length,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (context, index) {
              return appImage(
                images[index],
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: double.infinity,
                  color: const Color(0xFFEEEEEE),
                  child: const Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 48,
                      color: Colors.black26,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (isMultiImage)
          Padding(
            padding: const EdgeInsets.only(top: 12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                images.length,
                (index) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3.0),
                  width: _currentPage == index ? 8.0 : 6.0,
                  height: _currentPage == index ? 8.0 : 6.0,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentPage == index
                        ? const Color(0xFF8CC63F)
                        : const Color(0xFFE0E0E0),
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20.0,
            isMultiImage ? 12.0 : 16.0,
            20.0,
            16.0,
          ),
          child: Text(
            post['content'].toString(),
            style: const TextStyle(
              fontSize: 14.0,
              color: Color(0xFF191919),
              height: 1.5,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 20.0),
          child: Row(
            children: [
              // 본인 작성 게시물 포함 좋아요 허용
              GestureDetector(
                onTap: () {
                  // 바로 화면에 반영하고 서버에 저장 (실패하면 서버 값으로 되돌아감)
                  NewsRepository.instance
                      .toggleLike(post)
                      .then((_) {
                        if (mounted) setState(() {});
                      })
                      .catchError((_) {});
                  setState(() {
                    post['isLiked'] = !isLiked;
                    post['likes'] = isLiked ? likeCount - 1 : likeCount + 1;
                  });
                },
                child: Row(
                  children: [
                    Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      size: 22.0,
                      color: isLiked ? Colors.red : const Color(0xFF333333),
                    ),
                    const SizedBox(width: 6.0),
                    Text(
                      '$likeCount',
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18.0),
              GestureDetector(
                onTap: widget.onShowComments,
                child: Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 21.0,
                      color: Color(0xFF333333),
                    ),
                    const SizedBox(width: 6.0),
                    Text(
                      '$commentCount',
                      style: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18.0),
              GestureDetector(
                onTap: widget.onShowShare,
                child: const Icon(
                  Icons.share_outlined,
                  size: 21.0,
                  color: Color(0xFF333333),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
