import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/board_post_models.dart';
import '../../services/board_repository.dart';
import '../../services/club_repository.dart';
import '../../services/user_session.dart';
import '../../utils/korean_search_utils.dart';
import 'club_board_drawer.dart';
import 'club_post_detail_screen.dart';
import 'club_post_write_screen.dart';
import '../../widgets/app_image.dart';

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

  late String _currentBoardName;
  String? _resolvedClubName;
  bool _isSearching = false;
  bool _isLoading = true;
  bool _isFavorite = false;
  PostList _posts = [];

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  String get _effectiveClubName {
    final latest = _resolvedClubName?.trim() ?? '';
    return latest.isNotEmpty ? latest : widget.clubName;
  }

  @override
  void initState() {
    super.initState();
    _currentBoardName = widget.boardName;
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final clubDetail = await ClubRepository.instance.fetchClubDetail(
      widget.clubId,
    );
    final latestName =
        (clubDetail.clubId == widget.clubId &&
            clubDetail.clubName.trim().isNotEmpty)
        ? clubDetail.clubName
        : widget.clubName;

    final posts = await BoardRepository.instance.fetchPosts(
      widget.clubId,
      clubName: latestName,
    );
    final favorites = BoardRepository.instance.getFavoriteBoards(
      widget.clubId,
      userId: UserSession.currentUserId,
    );

    if (!mounted) return;
    setState(() {
      _resolvedClubName = latestName;
      _posts = posts;
      _isFavorite = favorites.contains(_currentBoardName);
      _isLoading = false;
    });
  }

  Future<void> _toggleFavorite() async {
    final updated = await BoardRepository.instance.toggleFavoriteBoard(
      widget.clubId,
      _currentBoardName,
      userId: UserSession.currentUserId,
    );
    if (!mounted) return;
    final nowFavorite = updated.contains(_currentBoardName);
    setState(() {
      _isFavorite = nowFavorite;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nowFavorite
              ? "'$_currentBoardName' 즐겨찾기가 설정되었습니다."
              : "'$_currentBoardName' 즐겨찾기가 해제되었습니다.",
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  PostList _getFilteredPosts() {
    final query = _searchController.text.trim();
    if (query.isEmpty) return _posts;

    return _posts.where((post) {
      return KoreanSearchUtils.matches(post.title, query) ||
          KoreanSearchUtils.matches(post.content, query);
    }).toList();
  }

  Future<void> _openPostDetail(BoardPostModel post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostDetailScreen(
          clubId: widget.clubId,
          clubName: _effectiveClubName,
          initialPost: post,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _openWriteScreen() async {
    final created = await Navigator.push<BoardPostModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostWriteScreen(
          clubId: widget.clubId,
          clubName: _effectiveClubName,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );
    if (created != null) {
      await _loadData();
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

  Widget _buildCircleActionButton({
    required IconData icon,
    Color iconColor = const Color(0xFF191919),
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
        child: Icon(icon, color: iconColor, size: 20.0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredPosts = _getFilteredPosts();

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      drawerDragStartBehavior: DragStartBehavior.down,
      drawerEdgeDragWidth: 60.0,
      endDrawerEnableOpenDragGesture: true,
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
                decoration: InputDecoration(
                  hintText: '$_currentBoardName 내 검색',
                  border: InputBorder.none,
                  hintStyle: const TextStyle(fontSize: 14.0),
                ),
                style: const TextStyle(fontSize: 14.0),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _currentBoardName,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  Text(
                    _effectiveClubName,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF757575),
                    ),
                  ),
                ],
              ),
        actions: [
          _buildCircleActionButton(
            icon: _isFavorite ? Icons.star : Icons.star_border,
            iconColor: _isFavorite
                ? const Color(0xFFFFC107)
                : const Color(0xFF757575),
            onTap: _toggleFavorite,
          ),
          const SizedBox(width: 8.0),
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
            onTap: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
          ),
          const SizedBox(width: 16.0),
        ],
      ),
      endDrawer: ClubBoardDrawer(
        clubId: widget.clubId,
        clubName: _effectiveClubName,
        selectedBoard: _currentBoardName,
        isPresident: _effectiveIsPresident,
        onSelectBoard: (boardName) {
          setState(() {
            _currentBoardName = boardName;
            _isSearching = false;
            _searchController.clear();
          });
          _loadData();
        },
        onActivityUpdated: _loadData,
      ),
      body: Column(
        children: [
          const Divider(height: 1.0, thickness: 1.0, color: Color(0xFFEEEEEE)),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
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
                    onRefresh: _loadData,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 84.0),
                      itemCount: filteredPosts.length,
                      separatorBuilder: (context, index) => const Divider(
                        height: 1.0,
                        thickness: 1.0,
                        color: Color(0xFFF2F2F2),
                      ),
                      itemBuilder: (context, index) {
                        final post = filteredPosts[index];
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
                                              await _loadData();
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
}
