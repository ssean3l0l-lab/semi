import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/board_post_models.dart';
import '../../services/board_repository.dart';
import '../../services/club_repository.dart';
import '../../utils/korean_search_utils.dart';
import 'club_board_drawer.dart';
import 'club_category_board__screen.dart';
import 'club_post_detail_screen.dart';
import 'club_post_write_screen.dart';
import '../../widgets/app_image.dart';

class ClubBoardScreen extends StatefulWidget {
  final int? clubId;
  final String clubName;
  final String clubLogo;
  final int memberCount;
  final bool? isPresident;

  const ClubBoardScreen({
    super.key,
    this.clubId,
    this.clubName = 'HelloWorld',
    this.clubLogo = 'assets/images/logo-helloworld.png',
    this.memberCount = 57,
    this.isPresident,
  });

  @override
  State<ClubBoardScreen> createState() => _ClubBoardScreenState();
}

class _ClubBoardScreenState extends State<ClubBoardScreen>
    with SingleTickerProviderStateMixin {
  int _selectedTabIndex = 0; // 0: 전체, 1: 전체공지, 2: 인기
  bool _isSearching = false;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  late final AnimationController _drawerController;
  double _drawerLeftOverscroll = 0.0;

  PostList _posts = [];

  int get _effectiveClubId {
    if (widget.clubId != null) return widget.clubId!;
    final matched = ClubRepository.instance.findClubByName(widget.clubName);
    if (matched != null) return matched.clubId;
    final normalized = widget.clubName.trim().toLowerCase();
    if (normalized == 'helloworld') return 1;
    return normalized.hashCode.abs() + 100;
  }

  String get _currentClubName {
    return ClubRepository.instance.getCachedClub(_effectiveClubId)?.clubName ??
        widget.clubName;
  }

  bool get _effectiveIsPresident {
    return widget.isPresident ?? AppRole.isPresident;
  }

  void _onClubUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    ClubRepository.instance.addListener(_onClubUpdated);
    _loadPosts();
  }

  @override
  void dispose() {
    ClubRepository.instance.removeListener(_onClubUpdated);
    _searchController.dispose();
    _drawerController.dispose();
    super.dispose();
  }

  void _openSlideDrawer() {
    setState(() {
      _drawerLeftOverscroll = 0.0;
    });
    _drawerController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _closeSlideDrawer() {
    setState(() {
      _drawerLeftOverscroll = 0.0;
    });
    _drawerController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleDrawerDragUpdate(DragUpdateDetails details, double drawerWidth) {
    final double delta = details.primaryDelta ?? 0.0;
    if (delta == 0.0) return;

    if (delta < 0 && _drawerController.value >= 1.0) {
      setState(() {
        _drawerLeftOverscroll = (_drawerLeftOverscroll - delta * 0.35).clamp(
          0.0,
          28.0,
        );
      });
      return;
    }

    if (_drawerLeftOverscroll > 0.0 && delta > 0) {
      final double remaining = _drawerLeftOverscroll - delta;
      if (remaining >= 0.0) {
        setState(() {
          _drawerLeftOverscroll = remaining;
        });
        return;
      } else {
        setState(() {
          _drawerLeftOverscroll = 0.0;
        });
        _drawerController.value =
            (_drawerController.value + remaining / drawerWidth).clamp(0.0, 1.0);
        return;
      }
    }

    _drawerController.value = (_drawerController.value - delta / drawerWidth)
        .clamp(0.0, 1.0);
  }

  void _handleDrawerDragEnd(DragEndDetails details) {
    if (_drawerLeftOverscroll > 0.0) {
      setState(() {
        _drawerLeftOverscroll = 0.0;
      });
    }

    final double velocityX = details.primaryVelocity ?? 0.0;
    if (velocityX > 320.0) {
      _closeSlideDrawer();
    } else if (velocityX < -320.0) {
      _openSlideDrawer();
    } else if (_drawerController.value < 0.65) {
      _closeSlideDrawer();
    } else {
      _openSlideDrawer();
    }
  }

  Future<void> _loadPosts() async {
    final posts = await BoardRepository.instance.fetchPosts(
      _effectiveClubId,
      clubName: _currentClubName,
    );
    if (!mounted) return;
    setState(() {
      _posts = posts;
      _isLoading = false;
    });
  }

  PostList get _pinnedPosts {
    return _posts.where((post) => post.isPinned).take(2).toList();
  }

  PostList _getFilteredPosts() {
    final query = _searchController.text.trim();

    final filtered = _posts.where((post) {
      if (_selectedTabIndex == 1 && !post.isNotice) {
        return false;
      }
      if (_selectedTabIndex == 2 && post.likeCount < 15) {
        return false;
      }
      if (query.isNotEmpty) {
        return KoreanSearchUtils.matches(post.title, query) ||
            KoreanSearchUtils.matches(post.content, query);
      }
      return true;
    }).toList();

    if (_selectedTabIndex == 1) {
      filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return filtered;
  }

  Future<void> _openCategoryBoard(String boardName) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubCategoryBoardScreen(
          clubId: _effectiveClubId,
          clubName: _currentClubName,
          boardName: boardName,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );
    await _loadPosts();
  }

  Future<void> _openPostDetail(BoardPostModel post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostDetailScreen(
          clubId: _effectiveClubId,
          clubName: _currentClubName,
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
          clubId: _effectiveClubId,
          clubName: _currentClubName,
          isPresident: _effectiveIsPresident,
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
              appImage(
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

  @override
  Widget build(BuildContext context) {
    final filteredPosts = _getFilteredPosts();
    final pinnedPosts = _pinnedPosts;
    final displayClubName = _currentClubName;
    final double screenWidth = MediaQuery.of(context).size.width;
    final double drawerWidth = screenWidth * 0.78;

    return AnimatedBuilder(
      animation: _drawerController,
      builder: (context, _) {
        final double progress = _drawerController.value;
        final bool isDrawerVisible = progress > 0.0;

        return PopScope(
          canPop: !isDrawerVisible,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && isDrawerVisible) {
              _closeSlideDrawer();
            }
          },
          child: Stack(
            children: [
              Scaffold(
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
                            hintText: '',
                            border: InputBorder.none,
                            hintStyle: TextStyle(fontSize: 14.0),
                          ),
                          style: const TextStyle(fontSize: 14.0),
                        )
                      : Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10.0),
                              child: appImage(
                                widget.clubLogo,
                                width: 38.0,
                                height: 38.0,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      width: 38.0,
                                      height: 38.0,
                                      color: const Color(0xFF1E293B),
                                      alignment: Alignment.center,
                                      child: Text(
                                        displayClubName.isNotEmpty
                                            ? displayClubName.substring(0, 1)
                                            : 'C',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                            const SizedBox(width: 10.0),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayClubName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16.0,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF191919),
                                    ),
                                  ),
                                  Text(
                                    '멤버 ${widget.memberCount}명',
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
                      icon: Icons.menu,
                      onTap: _openSlideDrawer,
                    ),
                    const SizedBox(width: 16.0),
                  ],
                ),
                // 탭 영역뿐 아니라 목록을 좌우로 밀어도 전체 / 전체공지 / 인기 탭이 바뀜
                body: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: _onSwipeTabs,
                  child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Color(0xFFEEEEEE),
                            width: 1.0,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildBoardTab(0, '전체'),
                          _buildBoardTab(1, '전체공지'),
                          _buildBoardTab(2, '인기'),
                        ],
                      ),
                    ),
                    ...pinnedPosts.map(
                      (pinnedPost) => InkWell(
                        onTap: () => _openPostDetail(pinnedPost),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20.0,
                            vertical: 14.0,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              bottom: BorderSide(
                                color: Color(0xFFEEEEEE),
                                width: 1.0,
                              ),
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
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(6.0),
                                ),
                                child: const Text(
                                  '필독',
                                  style: TextStyle(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFEF4444),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10.0),
                              Expanded(
                                child: Text(
                                  pinnedPost.title,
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
                      ),
                    ),
                    Expanded(
                      child: _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF8CC63F),
                              ),
                            )
                          : filteredPosts.isEmpty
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
                                itemCount: filteredPosts.length,
                                separatorBuilder: (context, index) =>
                                    const Divider(
                                      height: 1.0,
                                      thickness: 1.0,
                                      color: Color(0xFFF2F2F2),
                                    ),
                                itemBuilder: (context, index) {
                                  final post = filteredPosts[index];
                                  final hasAttachments =
                                      post.attachments.isNotEmpty;

                                  return InkWell(
                                    onTap: () => _openPostDetail(post),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20.0,
                                        vertical: 16.0,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    if (_selectedTabIndex ==
                                                            1 &&
                                                        post.isNotice) ...[
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6.0,
                                                              vertical: 2.0,
                                                            ),
                                                        margin:
                                                            const EdgeInsets.only(
                                                              right: 6.0,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: post.isPinned
                                                              ? const Color(
                                                                  0xFFFEE2E2,
                                                                )
                                                              : const Color(
                                                                  0xFFF1F8E9,
                                                                ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                4.0,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          post.isPinned
                                                              ? '필독'
                                                              : '공지',
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: post.isPinned
                                                                ? const Color(
                                                                    0xFFEF4444,
                                                                  )
                                                                : const Color(
                                                                    0xFF8CC63F,
                                                                  ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                    Expanded(
                                                      child: Text(
                                                        post.title,
                                                        style: const TextStyle(
                                                          fontSize: 15.0,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Color(
                                                            0xFF191919,
                                                          ),
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 5.0),
                                                Text(
                                                  post.content,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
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
                                                        color: Color(
                                                          0xFF9E9E9E,
                                                        ),
                                                      ),
                                                    ),
                                                    const Padding(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            horizontal: 6.0,
                                                          ),
                                                      child: Text(
                                                        '•',
                                                        style: TextStyle(
                                                          fontSize: 11.0,
                                                          color: Color(
                                                            0xFFBDBDBD,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      post.formattedShortDate,
                                                      style: const TextStyle(
                                                        fontSize: 12.0,
                                                        color: Color(
                                                          0xFF9E9E9E,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12.0),
                                                    GestureDetector(
                                                      onTap: () async {
                                                        await BoardRepository
                                                            .instance
                                                            .togglePostLike(
                                                              _effectiveClubId,
                                                              post.postId,
                                                            );
                                                        await _loadPosts();
                                                      },
                                                      child: Row(
                                                        children: [
                                                          Icon(
                                                            post.isLiked
                                                                ? Icons.favorite
                                                                : Icons
                                                                      .favorite_border,
                                                            size: 16.0,
                                                            color: post.isLiked
                                                                ? Colors.red
                                                                : const Color(
                                                                    0xFF9E9E9E,
                                                                  ),
                                                          ),
                                                          const SizedBox(
                                                            width: 4.0,
                                                          ),
                                                          Text(
                                                            '${post.likeCount}',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      12.0,
                                                                  color: Color(
                                                                    0xFF757575,
                                                                  ),
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10.0),
                                                    Row(
                                                      children: [
                                                        const Icon(
                                                          Icons
                                                              .chat_bubble_outline,
                                                          size: 15.0,
                                                          color: Color(
                                                            0xFF9E9E9E,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 4.0,
                                                        ),
                                                        Text(
                                                          '${post.commentCount}',
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 12.0,
                                                                color: Color(
                                                                  0xFF757575,
                                                                ),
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
                )
                ),
                floatingActionButton: FloatingActionButton(
                  onPressed: _openWriteScreen,
                  backgroundColor: const Color(0xFF8CC63F),
                  elevation: 4.0,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.add, color: Colors.white, size: 28.0),
                ),
              ),
              if (!isDrawerVisible)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 24.0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    dragStartBehavior: DragStartBehavior.down,
                    onHorizontalDragUpdate: (details) =>
                        _handleDrawerDragUpdate(details, drawerWidth),
                    onHorizontalDragEnd: _handleDrawerDragEnd,
                  ),
                ),
              if (isDrawerVisible) ...[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _closeSlideDrawer,
                    onHorizontalDragUpdate: (details) =>
                        _handleDrawerDragUpdate(details, drawerWidth),
                    onHorizontalDragEnd: _handleDrawerDragEnd,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45 * progress),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: drawerWidth + 28.0,
                  child: Transform.translate(
                    offset: Offset(
                      drawerWidth * (1.0 - progress) +
                          28.0 -
                          _drawerLeftOverscroll,
                      0.0,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      dragStartBehavior: DragStartBehavior.start,
                      onHorizontalDragUpdate: (details) =>
                          _handleDrawerDragUpdate(details, drawerWidth),
                      onHorizontalDragEnd: _handleDrawerDragEnd,
                      child: Row(
                        children: [
                          SizedBox(
                            width: drawerWidth,
                            height: double.infinity,
                            child: ClubBoardDrawer(
                              clubId: _effectiveClubId,
                              clubName: displayClubName,
                              selectedBoard: '',
                              isPresident: _effectiveIsPresident,
                              onSelectBoard: _openCategoryBoard,
                              onActivityUpdated: _loadPosts,
                              onCloseDrawer: _closeSlideDrawer,
                              isStandalonePanel: true,
                            ),
                          ),
                          Container(
                            width: 28.0,
                            height: double.infinity,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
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
        child: Icon(icon, color: const Color(0xFF191919), size: 20.0),
      ),
    );
  }

  static const int _tabCount = 3;

  /// 왼쪽으로 밀면 다음 탭, 오른쪽으로 밀면 이전 탭
  void _onSwipeTabs(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    if (v.abs() < 250) return; // 살짝 움직인 건 무시
    final next = (_selectedTabIndex + (v < 0 ? 1 : -1)).clamp(0, _tabCount - 1);
    if (next == _selectedTabIndex) return;
    setState(() => _selectedTabIndex = next);
  }

  Widget _buildBoardTab(int index, String label) {
    final bool isSelected = _selectedTabIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTabIndex = index;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? const Color(0xFF8CC63F) : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14.0,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected
                ? const Color(0xFF8CC63F)
                : const Color(0xFF555555),
          ),
        ),
      ),
    );
  }
}
