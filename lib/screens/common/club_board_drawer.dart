import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../services/board_repository.dart';
import '../../services/user_session.dart';
import 'board_user_profile_screen.dart';
import 'club_category_board__screen.dart';

class ClubBoardDrawer extends StatefulWidget {
  final int clubId;
  final String clubName;
  final String selectedBoard;
  final bool? isPresident;
  final ValueChanged<String>? onSelectBoard;
  final VoidCallback? onActivityUpdated;

  const ClubBoardDrawer({
    super.key,
    required this.clubId,
    required this.clubName,
    required this.selectedBoard,
    this.isPresident,
    this.onSelectBoard,
    this.onActivityUpdated,
  });

  @override
  State<ClubBoardDrawer> createState() => _ClubBoardDrawerState();
}

class _ClubBoardDrawerState extends State<ClubBoardDrawer> {
  Set<String> _favoriteBoards = {};
  int _writtenPostCount = 0;
  int _writtenCommentCount = 0;

  OverlayEntry? _notificationOverlay;
  Timer? _notificationTimer;

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  List<String> get _boardCategories {
    return BoardRepository.defaultBoardCategories
        .where((name) => name != '전체게시판' && name != '공지사항')
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadDrawerData();
  }

  @override
  void dispose() {
    _removeNotificationOverlay();
    super.dispose();
  }

  void _removeNotificationOverlay() {
    _notificationTimer?.cancel();
    _notificationTimer = null;
    _notificationOverlay?.remove();
    _notificationOverlay = null;
  }

  void _showTopOverlayNotification(String message) {
    _removeNotificationOverlay();
    final overlay = Overlay.of(context, rootOverlay: true);

    _notificationOverlay = OverlayEntry(
      builder: (overlayContext) {
        final topPadding = MediaQuery.of(overlayContext).padding.top;
        return Positioned(
          top: topPadding + 12.0,
          left: 16.0,
          right: 16.0,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 13.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF222222),
                borderRadius: BorderRadius.circular(12.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 12.0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: Color(0xFF8CC63F),
                    size: 20.0,
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.0,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_notificationOverlay!);
    _notificationTimer = Timer(const Duration(seconds: 2), () {
      _removeNotificationOverlay();
    });
  }

  Future<void> _loadDrawerData() async {
    final favorites = BoardRepository.instance.getFavoriteBoards(
      widget.clubId,
      userId: UserSession.currentUserId,
    );
    final activity = await BoardRepository.instance.fetchUserBoardActivity(
      widget.clubId,
      userNickname: UserSession.currentNickname,
    );
    if (!mounted) return;
    setState(() {
      _favoriteBoards = favorites;
      _writtenPostCount = activity.writtenPosts.length;
      _writtenCommentCount = activity.writtenComments.length;
    });
  }

  Future<void> _toggleFavorite(String boardName) async {
    final updated = await BoardRepository.instance.toggleFavoriteBoard(
      widget.clubId,
      boardName,
      userId: UserSession.currentUserId,
    );
    if (!mounted) return;
    final bool isNowFavorite = updated.contains(boardName);
    setState(() {
      _favoriteBoards = updated;
    });

    _showTopOverlayNotification(
      isNowFavorite
          ? "'$boardName' 즐겨찾기가 설정되었습니다. 새 게시물이 올라오면 알림을 받을 수 있어요."
          : "'$boardName' 즐겨찾기가 해제되었습니다. 더 이상 새 게시물 알림을 받지 않습니다.",
    );
  }

  Future<void> _openUserProfile() async {
    _removeNotificationOverlay();
    final navigator = Navigator.of(context);
    navigator.pop();
    await navigator.push(
      MaterialPageRoute(
        builder: (context) => BoardUserProfileScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
        ),
      ),
    );
    widget.onActivityUpdated?.call();
  }

  Future<void> _handleSelectBoard(String boardName) async {
    _removeNotificationOverlay();
    final navigator = Navigator.of(context);
    navigator.pop();

    if (widget.onSelectBoard != null) {
      widget.onSelectBoard!(boardName);
      return;
    }

    if (widget.selectedBoard == boardName) return;

    await navigator.pushReplacement(
      MaterialPageRoute(
        builder: (context) => ClubCategoryBoardScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          boardName: boardName,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );
    widget.onActivityUpdated?.call();
  }

  @override
  Widget build(BuildContext context) {
    final user = UserSession.currentUser;
    final boards = _boardCategories;

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.78,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단 프로필 영역 전체 터치 가능
            Material(
              color: Colors.white,
              child: InkWell(
                onTap: _openUserProfile,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22.0, 24.0, 20.0, 22.0),
                  child: Row(
                    children: [
                      Container(
                        width: 54.0,
                        height: 54.0,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE5E7EB),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 34.0,
                        ),
                      ),
                      const SizedBox(width: 14.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.nickname,
                              textAlign: TextAlign.left,
                              style: const TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF191919),
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            Text(
                              '작성글 $_writtenPostCount · 댓글 $_writtenCommentCount',
                              textAlign: TextAlign.left,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF757575),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: Color(0xFFBDBDBD),
                        size: 22.0,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            Container(height: 8.0, color: const Color(0xFFF5F6F8)),

            // 게시판 섹션 헤더
            const Padding(
              padding: EdgeInsets.fromLTRB(22.0, 18.0, 22.0, 8.0),
              child: Text(
                '게시판',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF9E9E9E),
                ),
              ),
            ),

            // 게시판 목록 ('전체게시판', '공지사항' 제외)
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                itemCount: boards.length,
                itemBuilder: (context, index) {
                  final boardName = boards[index];
                  final isSelected = widget.selectedBoard == boardName;
                  final isFavorite = _favoriteBoards.contains(boardName);

                  return InkWell(
                    onTap: () => _handleSelectBoard(boardName),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22.0,
                        vertical: 14.0,
                      ),
                      color: isSelected
                          ? const Color(0xFFF9FBF7)
                          : Colors.transparent,
                      child: Row(
                        children: [
                          Icon(
                            Icons.tag,
                            size: 18.0,
                            color: isSelected
                                ? const Color(0xFF8CC63F)
                                : const Color(0xFF757575),
                          ),
                          const SizedBox(width: 10.0),
                          Expanded(
                            child: Text(
                              boardName,
                              style: TextStyle(
                                fontSize: 15.0,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? const Color(0xFF8CC63F)
                                    : const Color(0xFF191919),
                              ),
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _toggleFavorite(boardName),
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: Icon(
                                isFavorite ? Icons.star : Icons.star_border,
                                size: 21.0,
                                color: isFavorite
                                    ? const Color(0xFFFFC107)
                                    : const Color(0xFFBDBDBD),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
