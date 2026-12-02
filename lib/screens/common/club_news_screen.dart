import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_role.dart';
import 'club_news_comment_sheet.dart';
import 'club_news_photo_picker_screen.dart';
import '../../widgets/app_image.dart';

class ClubNewsScreen extends StatefulWidget {
  final String clubName;
  final String clubLogo;
  final bool? isPresident;

  // AppRole.isPresident와 동기화
  static bool get isPresidentMode => AppRole.isPresident;
  static set isPresidentMode(bool value) => AppRole.isPresident = value;

  const ClubNewsScreen({
    super.key,
    required this.clubName,
    this.clubLogo = 'assets/images/logo-dforce.png',
    this.isPresident,
  });

  bool get effectiveIsPresident => isPresident ?? AppRole.isPresident;

  static final List savedNewsList = [
    {
      'clubName': '디포스',
      'isPinned': false,
      'timeAgo': '12분 전',
      'image': ['assets/images/news1.png', 'assets/images/news2.png'],
      'content': '🔥 오늘자 중앙동아리 신입 부원 1차 오리엔테이션 현장! 다들 너무 잘 춰서 깜짝 놀랐습니다. 이번 주 금요일 버스킹도 기대해 주세요! ✨',
      'likes': 23,
      'isLiked': false,
      'shareUrl': 'shingu.club/feed/d-force/241015',
      'comments': [
        {
          'commentId': 1,
          'userId': 2001,
          'authorName': '이수민',
          'isAnonymous': false,
          'timeAgo': '10분 전',
          'content': '현장 분위기 정말 좋았어요! 금요일 버스킹도 꼭 보러 갈게요 🙌',
          'likeCount': 1,
          'isLiked': false,
        },
        {
          'commentId': 2,
          'userId': 2002,
          'authorName': '박지훈',
          'isAnonymous': false,
          'timeAgo': '8분 전',
          'content': '신입 부원분들 벌써 합이 너무 좋네요. 디포스 파이팅!',
          'likeCount': 0,
          'isLiked': false,
        },
      ],
    },
    {
      'clubName': '디포스',
      'isPinned': false,
      'timeAgo': '3시간 전',
      'image': 'assets/images/news2.png',
      'content': '이번 주 버스킹 라인업 공개합니다! 다들 연습 열심히 하고 있으니 금요일에 만나요 🙌',
      'likes': 19,
      'isLiked': false,
      'shareUrl': 'shingu.club/feed/d-force/241014',
      'comments': [],
    },
  ];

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

  static void ensureClubInitialized(String clubName, List? seedImages) {
    final exists = savedNewsList.any((post) => post['clubName'] == clubName);
    if (exists) return;

    final List<String> imagesToSeed =
        (seedImages != null && seedImages.isNotEmpty)
        ? seedImages.map((e) => e.toString()).toList()
        : [
            'assets/images/news1.png',
            'assets/images/news2.png',
            'assets/images/banner_helloworld.png',
          ];

    for (int i = 0; i < imagesToSeed.length; i++) {
      savedNewsList.add({
        'clubName': clubName,
        'isPinned': false,
        'timeAgo': '${i + 1}일 전',
        'image': imagesToSeed[i],
        'content': '$clubName 동아리 활동 소식 ${i + 1}입니다. 많은 관심 부탁드립니다! ✨',
        'likes': 10 + i,
        'isLiked': false,
        'shareUrl': 'shingu.club/feed/$clubName/${i + 1}',
        'comments': [],
      });
    }
  }

  @override
  State<ClubNewsScreen> createState() => _ClubNewsScreenState();
}

class _ClubNewsScreenState extends State<ClubNewsScreen> {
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
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                if (!currentlyPinned) {
                  for (final item in ClubNewsScreen.savedNewsList) {
                    if (item['clubName'] == widget.clubName) {
                      item['isPinned'] = false;
                    }
                  }
                }
                post['isPinned'] = !currentlyPinned;
              });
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
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                ClubNewsScreen.savedNewsList.remove(post);
              });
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
    );
  }

  void _showShareBottomSheet(BuildContext context, String shareUrl) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36.0,
                height: 4.0,
                margin: const EdgeInsets.only(bottom: 16.0),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E0E0),
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '게시물 공유',
                    style: TextStyle(
                      fontSize: 18.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      size: 22,
                      color: Color(0xFF191919),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16.0),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 10.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        shareUrl,
                        style: const TextStyle(
                          fontSize: 13.0,
                          color: Color(0xFF757575),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: shareUrl));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('게시물 링크가 복사되었습니다.'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child: const Text(
                          '링크 복사',
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF8CC63F),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildShareIcon(
                    Icons.camera_alt,
                    '인스타그램',
                    const Color(0xFFE1306C),
                  ),
                  _buildShareIcon(
                    Icons.chat_bubble,
                    '카카오톡',
                    const Color(0xFFFFEB3B),
                  ),
                  _buildShareIcon(Icons.link, '링크 복사', const Color(0xFF555555)),
                  _buildShareIcon(
                    Icons.facebook,
                    'Facebook',
                    const Color(0xFF1877F2),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShareIcon(IconData icon, String label, Color color) {
    return Column(
      children: [
        Container(
          width: 52.0,
          height: 52.0,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 24.0),
        ),
        const SizedBox(height: 8.0),
        Text(
          label,
          style: const TextStyle(fontSize: 11.0, color: Color(0xFF757575)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canManage = widget.effectiveIsPresident;
    final clubPosts = ClubNewsScreen.getPostsForClub(widget.clubName);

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
      body: clubPosts.isEmpty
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
                  onShowShare: () => _showShareBottomSheet(
                    context,
                    post['shareUrl'].toString(),
                  ),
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

    final List<String> images = imageInfo is List
        ? imageInfo.map((e) => e.toString()).toList()
        : [imageInfo.toString()];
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
