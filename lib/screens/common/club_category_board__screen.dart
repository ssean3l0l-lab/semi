import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/board_post_models.dart';
import '../../services/board_repository.dart';
import '../../services/user_session.dart';
import '../../utils/korean_search_utils.dart';
import 'club_board_drawer.dart';
import 'club_post_detail_screen.dart';
import 'club_post_write_screen.dart';

class ClubCategoryBoardScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final String boardName;
  final bool? isPresident;

  const ClubCategoryBoardScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    required this.boardName,
    this.isPresident,
  });

  @override
  State<ClubCategoryBoardScreen> createState() =>
      _ClubCategoryBoardScreenState();
}

class _ClubCategoryBoardScreenState extends State<ClubCategoryBoardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  bool _isSearching = false;
  bool _isLoading = true;
  bool _isFavorite = false;
  PostList _allPosts = [];

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  @override
  void initState() {
    super.initState();
    _syncFavoriteState();
    _loadPosts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _syncFavoriteState() {
    final favorites = BoardRepository.instance.getFavoriteBoards(
      widget.clubId,
      userId: UserSession.currentUserId,
    );
    _isFavorite = favorites.contains(widget.boardName);
  }

  Future<void> _toggleFavorite() async {
    final updated = await BoardRepository.instance.toggleFavoriteBoard(
      widget.clubId,
      widget.boardName,
      userId: UserSession.currentUserId,
    );
    if (!mounted) return;
    final bool isNowFavorite = updated.contains(widget.boardName);
    setState(() {
      _isFavorite = isNowFavorite;
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isNowFavorite
              ? "'${widget.boardName}' 즐겨찾기가 설정되었습니다. 새 게시물이 올라오면 알림을 받을 수 있어요."
              : "'${widget.boardName}' 즐겨찾기가 해제되었습니다. 더 이상 새 게시물 알림을 받지 않습니다.",
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _loadPosts() async {
    final posts = await BoardRepository.instance.fetchPosts(
      widget.clubId,
      clubName: widget.clubName,
    );
    if (!mounted) return;
    setState(() {
      _syncFavoriteState();
      _allPosts = posts;
      _isLoading = false;
    });
  }

  /// 어느 게시판에서나 맨 위에 고정되는 필독 공지
  BoardPostModel? get _pinnedPost {
    for (final post in _allPosts) {
      if (post.isPinned) return post;
    }
    return null;
  }

  /// 해당 게시판 화면 상단에 고정되는 게시판 공지
  PostList get _boardNotices {
    return _allPosts
        .where(
          (post) =>
              post.boardCategory == widget.boardName && post.isBoardNotice,
        )
        .toList();
  }

  /// 해당 게시판의 일반 게시글 목록 (초성 검색 포함)
  PostList get _regularPosts {
    final query = _searchController.text.trim();
    return _allPosts.where((post) {
      if (post.boardCategory != widget.boardName) return false;
      if (post.isPinned || post.isBoardNotice) return false;
      if (query.isNotEmpty) {
        return KoreanSearchUtils.matches(post.title, query) ||
            KoreanSearchUtils.matches(post.content, query);
      }
      return true;
    }).toList();
  }

  Future<void> _openPostDetail(BoardPostModel post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostDetailScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          initialPost: post,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );
    await _loadPosts();
  }

  Future<void> _openWriteScreen() async {
    final created = await Navigator.push<BoardPostModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostWriteScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          isPresident: _effectiveIsPresident,
          initialBoardCategory: widget.boardName,
        ),
      ),
    );
    if (created != null) {
      await _loadPosts();
    }
  }

  Widget _buildRightSquareThumbnail(BoardPostModel post) {
    final images = post.imageAttachments;
    final files = post.fileAttachments;
    final totalCount = post.attachments.length;

    if (images.isNotEmpty) {
      final firstImage = images.first;
      return ClipRRect(
        borderRadius: BorderRadius.circular(10.0),
        child: SizedBox(
          width: 68.0,
          height: 68.0,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                firstImage.fileUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: const Color(0xFFF1F8E9),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.image_outlined,
                    color: Color(0xFF8CC63F),
                    size: 26.0,
                  ),
                ),
              ),
              if (totalCount > 1)
                Positioned(
                  right: 4.0,
                  bottom: 4.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.0,
                      vertical: 2.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6.0),
                    ),
                    child: Text(
                      '+${totalCount - 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final firstFile = files.first;
    return Container(
      width: 68.0,
      height: 68.0,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F8),
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.description_outlined,
                color: Color(0xFF616161),
                size: 24.0,
              ),
              const SizedBox(height: 3.0),
              Text(
                firstFile.fileExtension,
                style: const TextStyle(
                  fontSize: 10.0,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF757575),
                ),
              ),
            ],
          ),
          if (totalCount > 1)
            Positioned(
              right: 4.0,
              bottom: 4.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5.0,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF757575),
                  borderRadius: BorderRadius.circular(6.0),
                ),
                child: Text(
                  '+${totalCount - 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNoticeBanner(
    BoardPostModel post, {
    required String badgeText,
    required Color badgeBgColor,
    required Color badgeTextColor,
  }) {
    return InkWell(
      onTap: () => _openPostDetail(post),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 13.0),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 3.0,
              ),
              decoration: BoxDecoration(
                color: badgeBgColor,
                borderRadius: BorderRadius.circular(6.0),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11.0,
                  fontWeight: FontWeight.bold,
                  color: badgeTextColor,
                ),
              ),
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: Text(
                post.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191919),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18.0,
              color: Color(0xFFBDBDBD),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pinnedPost = _pinnedPost;
    final boardNotices = _boardNotices;
    final regularPosts = _regularPosts;

    return Scaffold(
      key: _scaffoldKey,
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
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: '제목, 내용, 초성 검색...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(fontSize: 14.0),
                ),
                style: const TextStyle(fontSize: 14.0),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.boardName,
                    style: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF191919),
                    ),
                  ),
                  Text(
                    widget.clubName,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF757575),
                    ),
                  ),
                ],
              ),
        actions: [
          _buildCircleActionButton(
            icon: _isSearching ? Icons.close : Icons.search,
            onTap: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchController.clear();
              });
            },
          ),
          const SizedBox(width: 8.0),
          _buildCircleActionButton(
            icon: _isFavorite ? Icons.star : Icons.star_border,
            iconColor: _isFavorite
                ? const Color(0xFFFFC107)
                : const Color(0xFF191919),
            onTap: _toggleFavorite,
          ),
          const SizedBox(width: 8.0),
          _buildCircleActionButton(
            icon: Icons.menu,
            onTap: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
          ),
          const SizedBox(width: 16.0),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFEEEEEE), height: 1.0),
        ),
      ),
      endDrawer: ClubBoardDrawer(
        clubId: widget.clubId,
        clubName: widget.clubName,
        selectedBoard: widget.boardName,
        isPresident: _effectiveIsPresident,
        onActivityUpdated: _loadPosts,
      ),
      body: Column(
        children: [
          // 1. 필독 공지 (어느 게시판에서나 최상단 고정)
          if (pinnedPost != null)
            _buildNoticeBanner(
              pinnedPost,
              badgeText: '필독',
              badgeBgColor: const Color(0xFFFEE2E2),
              badgeTextColor: const Color(0xFFEF4444),
            ),

          // 2. 게시판 공지 (해당 게시판 상단 고정 + '공지' 뱃지)
          ...boardNotices.map(
            (notice) => _buildNoticeBanner(
              notice,
              badgeText: '공지',
              badgeBgColor: const Color(0xFFF1F8E9),
              badgeTextColor: const Color(0xFF8CC63F),
            ),
          ),

          // 3. 해당 게시판 일반 게시글 목록
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : regularPosts.isEmpty
                ? const Center(
                    child: Text(
                      '등록된 게시글이 없습니다.',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 14.0,
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: const Color(0xFF8CC63F),
                    onRefresh: _loadPosts,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 84.0),
                      itemCount: regularPosts.length,
                      separatorBuilder: (context, index) => const Divider(
                        height: 1.0,
                        thickness: 1.0,
                        color: Color(0xFFF2F2F2),
                      ),
                      itemBuilder: (context, index) {
                        final post = regularPosts[index];
                        final hasAttachments = post.attachments.isNotEmpty;

                        return InkWell(
                          onTap: () => _openPostDetail(post),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20.0,
                              vertical: 16.0,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        post.title,
                                        style: const TextStyle(
                                          fontSize: 15.0,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF191919),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 5.0),
                                      Text(
                                        post.content,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.0,
                                          color: Color(0xFF757575),
                                        ),
                                      ),
                                      const SizedBox(height: 10.0),
                                      Row(
                                        children: [
                                          Text(
                                            post.displayAuthor,
                                            style: const TextStyle(
                                              fontSize: 12.0,
                                              color: Color(0xFF9E9E9E),
                                            ),
                                          ),
                                          const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6.0,
                                            ),
                                            child: Text(
                                              '•',
                                              style: TextStyle(
                                                fontSize: 11.0,
                                                color: Color(0xFFBDBDBD),
                                              ),
                                            ),
                                          ),
                                          Text(
                                            post.formattedShortDate,
                                            style: const TextStyle(
                                              fontSize: 12.0,
                                              color: Color(0xFF9E9E9E),
                                            ),
                                          ),
                                          const SizedBox(width: 12.0),
                                          GestureDetector(
                                            onTap: () async {
                                              await BoardRepository.instance
                                                  .togglePostLike(
                                                    widget.clubId,
                                                    post.postId,
                                                  );
                                              await _loadPosts();
                                            },
                                            child: Row(
                                              children: [
                                                Icon(
                                                  post.isLiked
                                                      ? Icons.favorite
                                                      : Icons.favorite_border,
                                                  size: 16.0,
                                                  color: post.isLiked
                                                      ? Colors.red
                                                      : const Color(0xFF9E9E9E),
                                                ),
                                                const SizedBox(width: 4.0),
                                                Text(
                                                  '${post.likeCount}',
                                                  style: const TextStyle(
                                                    fontSize: 12.0,
                                                    color: Color(0xFF757575),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10.0),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.chat_bubble_outline,
                                                size: 15.0,
                                                color: Color(0xFF9E9E9E),
                                              ),
                                              const SizedBox(width: 4.0),
                                              Text(
                                                '${post.commentCount}',
                                                style: const TextStyle(
                                                  fontSize: 12.0,
                                                  color: Color(0xFF757575),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasAttachments) ...[
                                  const SizedBox(width: 14.0),
                                  _buildRightSquareThumbnail(post),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openWriteScreen,
        backgroundColor: const Color(0xFF8CC63F),
        elevation: 4.0,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 28.0),
      ),
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = const Color(0xFF191919),
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36.0,
        height: 36.0,
        decoration: const BoxDecoration(
          color: Color(0xFFF5F5F5),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20.0),
      ),
    );
  }
}
