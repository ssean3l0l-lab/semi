import 'package:flutter/material.dart';

import '../../models/board_post_models.dart';
import '../../services/board_repository.dart';
import '../../services/user_session.dart';
import 'club_post_detail_screen.dart';

class BoardUserProfileScreen extends StatefulWidget {
  final int clubId;
  final String clubName;

  /// 다른 사람의 프로필을 볼 때 그 사람 번호와 이름 (없으면 내 프로필)
  final int? userId;
  final String? userName;

  const BoardUserProfileScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.userId,
    this.userName,
  });

  @override
  State<BoardUserProfileScreen> createState() => _BoardUserProfileScreenState();
}

class _BoardUserProfileScreenState extends State<BoardUserProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  UserBoardActivityData _activityData = const UserBoardActivityData(
    writtenPosts: [],
    writtenComments: [],
    commentedPosts: [],
    likedPosts: [],
  );
  bool _isLoading = true;

  /// 다른 사람 프로필이면 '좋아요한 글' 탭은 숨김 (본인만 볼 수 있음)
  bool get _isOther =>
      widget.userId != null && widget.userId != UserSession.currentUserId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _isOther ? 3 : 4, vsync: this);
    _loadActivity();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatFullDateTime(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$y.$m.$d. $hh:$mm';
  }

  Future<void> _loadActivity() async {
    UserBoardActivityData data;
    try {
      data = await BoardRepository.instance.fetchUserBoardActivity(
        widget.clubId,
        userNickname: UserSession.currentNickname,
        userId: _isOther ? widget.userId : null,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('프로필을 불러오지 못했어요.')),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _activityData = data;
      _isLoading = false;
    });
  }

  Future<void> _openPostDetail(BoardPostModel post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubPostDetailScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          initialPost: post,
        ),
      ),
    );
    _loadActivity();
  }

  Widget _buildPostRow({
    required String title,
    required String subtitle,
    required int commentCount,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14.0),
            Container(
              width: 48.0,
              height: 52.0,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(10.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$commentCount',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  const Text(
                    '댓글',
                    style: TextStyle(fontSize: 11.0, color: Color(0xFF9E9E9E)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Text(
        message,
        style: const TextStyle(fontSize: 13.5, color: Color(0xFF9E9E9E)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = UserSession.currentUser;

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
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 프로필 헤더
          Padding(
            padding: const EdgeInsets.fromLTRB(22.0, 8.0, 22.0, 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 72.0,
                      height: 72.0,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE0E0E0),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 46.0,
                      ),
                    ),
                    const SizedBox(width: 18.0),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isOther
                                ? (_activityData.userName.isNotEmpty
                                      ? _activityData.userName
                                      : widget.userName ?? '')
                                : user.nickname,
                            style: const TextStyle(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF191919),
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            _isOther ? _activityData.department : user.email,
                            style: const TextStyle(
                              fontSize: 12.0,
                              color: Color(0xFF9E9E9E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16.0),
                Row(
                  children: [
                    const Text(
                      '작성글 ',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF555555),
                      ),
                    ),
                    Text(
                      '${_activityData.writtenPosts.length}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                    const Text(
                      ' · 댓글 ',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF555555),
                      ),
                    ),
                    Text(
                      '${_activityData.writtenComments.length}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(height: 8.0, color: const Color(0xFFF5F6F8)),

          // 4개 탭 바 (작성글 / 작성댓글 / 댓글단 글 / 좋아요한 글)
          Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF191919),
              unselectedLabelColor: const Color(0xFF757575),
              labelStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
              indicatorColor: const Color(0xFF191919),
              indicatorWeight: 2.0,
              indicatorSize: TabBarIndicatorSize.tab,
              labelPadding: EdgeInsets.zero,
              tabs: [
                const Tab(text: '작성글'),
                const Tab(text: '작성댓글'),
                const Tab(text: '댓글단 글'),
                if (!_isOther) const Tab(text: '좋아요한 글'),
              ],
            ),
          ),

          // 탭 콘텐츠 영역
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      // 1. 작성글
                      _activityData.writtenPosts.isEmpty
                          ? _buildEmptyState('작성한 게시글이 없습니다.')
                          : ListView.builder(
                              itemCount: _activityData.writtenPosts.length,
                              itemBuilder: (context, index) {
                                final post = _activityData.writtenPosts[index];
                                return _buildPostRow(
                                  title: post.title,
                                  subtitle:
                                      '${post.displayAuthor}  ${post.formattedFullDateTime}',
                                  commentCount: post.commentCount,
                                  onTap: () => _openPostDetail(post),
                                );
                              },
                            ),

                      // 2. 작성댓글
                      _activityData.writtenComments.isEmpty
                          ? _buildEmptyState('작성한 댓글이 없습니다.')
                          : ListView.builder(
                              itemCount: _activityData.writtenComments.length,
                              itemBuilder: (context, index) {
                                final item =
                                    _activityData.writtenComments[index];
                                return _buildPostRow(
                                  title: item.comment.content,
                                  subtitle:
                                      '원문: ${item.post.title} · ${_formatFullDateTime(item.comment.createdAt)}',
                                  commentCount: item.post.commentCount,
                                  onTap: () => _openPostDetail(item.post),
                                );
                              },
                            ),

                      // 3. 댓글단 글
                      _activityData.commentedPosts.isEmpty
                          ? _buildEmptyState('댓글을 단 게시글이 없습니다.')
                          : ListView.builder(
                              itemCount: _activityData.commentedPosts.length,
                              itemBuilder: (context, index) {
                                final post =
                                    _activityData.commentedPosts[index];
                                return _buildPostRow(
                                  title: post.title,
                                  subtitle:
                                      '${post.displayAuthor}  ${post.formattedFullDateTime}',
                                  commentCount: post.commentCount,
                                  onTap: () => _openPostDetail(post),
                                );
                              },
                            ),

                      // 4. 좋아요한 글 (내 프로필에서만)
                      if (!_isOther)
                      _activityData.likedPosts.isEmpty
                          ? _buildEmptyState('좋아요한 게시글이 없습니다.')
                          : ListView.builder(
                              itemCount: _activityData.likedPosts.length,
                              itemBuilder: (context, index) {
                                final post = _activityData.likedPosts[index];
                                return _buildPostRow(
                                  title: post.title,
                                  subtitle:
                                      '${post.displayAuthor}  ${post.formattedFullDateTime}',
                                  commentCount: post.commentCount,
                                  onTap: () => _openPostDetail(post),
                                );
                              },
                            ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
