import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/app_role.dart';
import '../../models/board_post_models.dart';
import '../../services/api_client.dart';
import '../../services/board_repository.dart';
import '../../services/user_session.dart';
import '../../widgets/app_image.dart';

class ClubPostWriteScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final bool? isPresident;
  final BoardPostModel? editingPost;
  final String? initialBoardCategory;

  const ClubPostWriteScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.isPresident,
    this.editingPost,
    this.initialBoardCategory,
  });

  @override
  State<ClubPostWriteScreen> createState() => _ClubPostWriteScreenState();
}

class _ClubPostWriteScreenState extends State<ClubPostWriteScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _tagController = TextEditingController();

  String? _selectedBoard;
  bool _isAnonymous = false;
  BoardNoticeType _noticeType = BoardNoticeType.none;
  final List<String> _tags = [];
  final List<BoardAttachmentModel> _attachments = [];

  int? _loadedDraftId;
  bool _allowPop = false;

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;
  bool get _isEditing => widget.editingPost != null;

  bool get _hasDraftableContent {
    if (_isEditing) return false;
    return _titleController.text.trim().isNotEmpty ||
        _contentController.text.trim().isNotEmpty ||
        _attachments.isNotEmpty ||
        _tags.isNotEmpty;
  }

  List<String> get _availableBoards {
    return BoardRepository.defaultBoardCategories
        .where((name) => name != '전체게시판' && name != '공지사항')
        .toList();
  }

  @override
  void initState() {
    super.initState();
    if (widget.editingPost != null) {
      final post = widget.editingPost!;
      _selectedBoard = post.boardCategory;
      _titleController.text = post.title;
      _contentController.text = post.content;
      _isAnonymous = post.isAnonymous;
      _noticeType = post.noticeType;
      _tags.addAll(post.tags);
      _attachments.addAll(post.attachments);
    } else if (widget.initialBoardCategory != null) {
      _selectedBoard = widget.initialBoardCategory;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _tagController.dispose();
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

  bool _isSameStringList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _isSameAttachments(
    List<BoardAttachmentModel> a,
    List<BoardAttachmentModel> b,
  ) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].fileName != b[i].fileName || a[i].fileUrl != b[i].fileUrl) {
        return false;
      }
    }
    return true;
  }

  void _saveCurrentAsDraft() {
    final trimmedTitle = _titleController.text.trim();
    final trimmedContent = _contentController.text.trim();

    if (_loadedDraftId != null) {
      BoardRepository.instance.deleteDraft(widget.clubId, _loadedDraftId!);
      _loadedDraftId = null;
    }

    if (_hasDraftableContent) {
      final existingDrafts = BoardRepository.instance.getDrafts(widget.clubId);
      final isDuplicate = existingDrafts.any(
        (d) =>
            d.boardCategory == _selectedBoard &&
            d.title.trim() == trimmedTitle &&
            d.content.trim() == trimmedContent &&
            d.noticeType == _noticeType &&
            d.isAnonymous == _isAnonymous &&
            _isSameStringList(d.tags, _tags) &&
            _isSameAttachments(d.attachments, _attachments),
      );

      if (!isDuplicate) {
        BoardRepository.instance.saveDraft(
          clubId: widget.clubId,
          boardCategory: _selectedBoard,
          title: trimmedTitle,
          content: trimmedContent,
          tags: _tags,
          attachments: _attachments,
          noticeType: _noticeType,
          isAnonymous: _isAnonymous,
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('작성 중인 글이 임시저장되었습니다.'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    setState(() {
      _allowPop = true;
    });
    Navigator.pop(context);
  }

  Future<void> _handleExitAttempt() async {
    if (!_hasDraftableContent) {
      setState(() {
        _allowPop = true;
      });
      if (mounted) Navigator.pop(context);
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: const Text(
          '임시저장',
          style: TextStyle(
            fontSize: 17.0,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191919),
          ),
        ),
        content: const Text(
          '작성 중인 게시물을 임시저장하시겠습니까?',
          style: TextStyle(
            fontSize: 14.0,
            color: Color(0xFF555555),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'discard'),
            child: const Text(
              '저장 안 함',
              style: TextStyle(color: Color(0xFF9E9E9E)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'save'),
            child: const Text(
              '임시저장',
              style: TextStyle(
                color: Color(0xFF8CC63F),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted || action == null) return;

    if (action == 'save') {
      _saveCurrentAsDraft();
      return;
    }

    setState(() {
      _allowPop = true;
    });
    Navigator.pop(context);
  }

  void _showBoardSelectSheet() {
    final categories = _availableBoards;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36.0,
                    height: 4.0,
                    margin: const EdgeInsets.only(bottom: 16.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E0E0),
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                ),
                const Text(
                  '게시판 선택',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                const SizedBox(height: 12.0),
                ...categories.map((category) {
                  final isSelected = _selectedBoard == category;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4.0),
                    title: Text(
                      category,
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
                    trailing: isSelected
                        ? const Icon(Icons.check, color: Color(0xFF8CC63F))
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedBoard = category;
                      });
                      Navigator.pop(sheetContext);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showNoticeSettingDialog() async {
    final posts = await BoardRepository.instance.fetchPosts(
      widget.clubId,
      clubName: widget.clubName,
    );
    if (!mounted) return;

    final int pinnedCount = posts
        .where((p) => p.isPinned && p.postId != widget.editingPost?.postId)
        .length;

    BoardNoticeType tempType = _noticeType;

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
              final isSelected = tempType == type;
              return InkWell(
                onTap: () {
                  setDialogState(() {
                    tempType = type;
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
                                height: 1.35,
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
                    BoardNoticeType.none,
                    '공지 설정 안 함',
                    '일반 게시글로 등록합니다.',
                  ),
                  buildOption(
                    BoardNoticeType.pinned,
                    '필독 (최대 2개 · 현재 $pinnedCount/2개)',
                    pinnedCount >= 2
                        ? '어느 게시판에서나 맨 위에 고정됩니다. 최대 2개까지 등록 가능하며, 초과 시 가장 오래된 필독 공지가 자동 해제됩니다.'
                        : '어느 게시판에서나 맨 위에 고정됩니다. (최대 2개까지 등록 가능)',
                  ),
                  buildOption(
                    BoardNoticeType.board,
                    '게시판 공지 (개수 제한 없음)',
                    '선택한 게시판 상단에 고정되며 공지 뱃지가 표시됩니다.',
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
                  onPressed: () {
                    setState(() {
                      _noticeType = tempType;
                    });
                    Navigator.pop(dialogContext);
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

  void _addTag() {
    final raw = _tagController.text.trim().replaceAll('#', '');
    if (raw.isEmpty) return;
    if (!_tags.contains(raw) && _tags.length < 5) {
      setState(() {
        _tags.add(raw);
      });
    }
    _tagController.clear();
  }

  void _showTagInputDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: const Text(
          '태그 추가 (최대 5개)',
          style: TextStyle(fontSize: 16.0, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: _tagController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '예: 정기모임, 스터디',
            hintStyle: TextStyle(fontSize: 13.5, color: Color(0xFF9E9E9E)),
          ),
          onSubmitted: (_) {
            _addTag();
            Navigator.pop(dialogContext);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('취소', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          TextButton(
            onPressed: () {
              _addTag();
              Navigator.pop(dialogContext);
            },
            child: const Text(
              '추가',
              style: TextStyle(
                color: Color(0xFF8CC63F),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const int _maxAttachments = 10;
  bool _uploading = false;

  /// 갤러리(폰) / 파일 선택창(웹·PC)에서 사진 고르기 → 서버에 올리고 첨부 목록에 추가
  Future<void> _pickImages() async {
    if (_uploading) return;
    final remain = _maxAttachments - _attachments.length;
    if (remain <= 0) {
      _showSnack('첨부는 최대 $_maxAttachments개까지 할 수 있어요.');
      return;
    }
    final List<XFile> picked;
    try {
      picked = await ImagePicker().pickMultiImage(
        imageQuality: 85,
        maxWidth: 1920,
        limit: remain > 1 ? remain : null,
      );
    } catch (_) {
      _showSnack('사진을 불러오지 못했어요. 사진 접근 권한을 확인해 주세요.');
      return;
    }
    if (picked.isEmpty) return;

    final files = <({String name, List<int> bytes, String? mimeType})>[];
    for (final x in picked.take(remain)) {
      files.add((name: x.name, bytes: await x.readAsBytes(), mimeType: x.mimeType));
    }
    await _upload(files);
  }

  /// 파일 선택창에서 문서 고르기 (PDF, 한글, 워드 등)
  Future<void> _pickFiles() async {
    if (_uploading) return;
    final remain = _maxAttachments - _attachments.length;
    if (remain <= 0) {
      _showSnack('첨부는 최대 $_maxAttachments개까지 할 수 있어요.');
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final files = <({String name, List<int> bytes, String? mimeType})>[];
    for (final f in result.files.take(remain)) {
      final bytes = f.bytes;
      if (bytes == null) continue;
      files.add((name: f.name, bytes: bytes, mimeType: null));
    }
    if (files.isEmpty) return;
    await _upload(files);
  }

  Future<void> _upload(
    List<({String name, List<int> bytes, String? mimeType})> files,
  ) async {
    setState(() => _uploading = true);
    try {
      final uploaded = await ApiClient.instance.uploadFiles(files);
      if (!mounted) return;
      setState(() {
        _attachments.addAll(uploaded.map(BoardAttachmentModel.fromJson));
      });
    } on ApiException catch (e) {
      _showSnack(e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showDraftsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final drafts = BoardRepository.instance.getDrafts(widget.clubId);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36.0,
                        height: 4.0,
                        margin: const EdgeInsets.only(bottom: 16.0),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0E0E0),
                          borderRadius: BorderRadius.circular(2.0),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '임시저장함 (${drafts.length})',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                          ),
                        ),
                        const Text(
                          '',
                          style: TextStyle(
                            fontSize: 12.0,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12.0),
                    if (drafts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28.0),
                        child: Center(
                          child: Text(
                            '임시저장된 글이 없습니다.',
                            style: TextStyle(color: Color(0xFF9E9E9E)),
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280.0),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: drafts.length,
                          separatorBuilder: (context, index) => const Divider(
                            height: 1.0,
                            color: Color(0xFFEEEEEE),
                          ),
                          itemBuilder: (context, index) {
                            final draft = drafts[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                draft.title.isEmpty ? '(제목 없음)' : draft.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${draft.boardCategory ?? '게시판 미선택'} · ${_formatFullDateTime(draft.savedAt)}',
                                style: const TextStyle(
                                  fontSize: 12.0,
                                  color: Color(0xFF9E9E9E),
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20.0,
                                  color: Color(0xFF9E9E9E),
                                ),
                                onPressed: () {
                                  BoardRepository.instance.deleteDraft(
                                    widget.clubId,
                                    draft.draftId,
                                  );
                                  if (_loadedDraftId == draft.draftId) {
                                    _loadedDraftId = null;
                                  }
                                  setSheetState(() {});
                                  setState(() {});
                                },
                              ),
                              onTap: () {
                                setState(() {
                                  _loadedDraftId = draft.draftId;
                                  _selectedBoard = draft.boardCategory;
                                  _titleController.text = draft.title;
                                  _contentController.text = draft.content;
                                  _tags
                                    ..clear()
                                    ..addAll(draft.tags);
                                  _attachments
                                    ..clear()
                                    ..addAll(draft.attachments);
                                  _noticeType = draft.noticeType;
                                  _isAnonymous = draft.isAnonymous;
                                });
                                Navigator.pop(sheetContext);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text('임시저장된 글을 불러왔습니다.'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitPost() async {
    final board = _selectedBoard;
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (board == null || board.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('게시판을 선택해주세요.')));
      return;
    }
    if (title.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('제목을 입력해주세요.')));
      return;
    }
    if (content.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('내용을 입력해주세요.')));
      return;
    }

    final dto = CreatePostRequestDto(
      clubId: widget.clubId,
      boardCategory: board,
      title: title,
      content: content,
      tags: _tags,
      attachments: _attachments,
      noticeType: _effectiveIsPresident ? _noticeType : BoardNoticeType.none,
      isAnonymous: _isAnonymous,
    );

    final BoardPostModel savedPost;
    if (_isEditing) {
      savedPost = await BoardRepository.instance.updatePost(
        widget.clubId,
        widget.editingPost!.postId,
        dto,
      );
    } else {
      savedPost = await BoardRepository.instance.createPost(
        dto,
        authorName: UserSession.currentNickname,
      );
      if (_loadedDraftId != null) {
        BoardRepository.instance.deleteDraft(widget.clubId, _loadedDraftId!);
      }
    }

    if (!mounted) return;
    setState(() {
      _allowPop = true;
    });
    Navigator.pop(context, savedPost);
  }

  String get _noticeBadgeLabel {
    switch (_noticeType) {
      case BoardNoticeType.pinned:
        return '필독';
      case BoardNoticeType.board:
        return '공지';
      case BoardNoticeType.none:
        return '공지';
    }
  }

  @override
  Widget build(BuildContext context) {
    final draftCount = BoardRepository.instance.getDrafts(widget.clubId).length;

    return PopScope(
      canPop: _allowPop || !_hasDraftableContent,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleExitAttempt();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Color(0xFF191919), size: 22.0),
            onPressed: _handleExitAttempt,
          ),
          titleSpacing: 0,
          title: Text(
            _isEditing ? '게시글 수정' : '글쓰기',
            style: const TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF191919),
            ),
          ),
          actions: [
            if (!_isEditing) ...[
              if (draftCount > 0)
                TextButton(
                  onPressed: _showDraftsSheet,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF555555),
                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    minimumSize: Size.zero,
                  ),
                  child: Text(
                    '임시 $draftCount',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              TextButton(
                onPressed: _saveCurrentAsDraft,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF555555),
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  minimumSize: Size.zero,
                ),
                child: const Text(
                  '임시저장',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(right: 16.0, left: 6.0),
              child: ElevatedButton(
                onPressed: _submitPost,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8CC63F),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20.0),
                  ),
                ),
                child: Text(
                  _isEditing ? '수정' : '등록',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: const Color(0xFFEEEEEE), height: 1.0),
          ),
        ),
        body: Column(
          children: [
            InkWell(
              onTap: _showBoardSelectSheet,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 15.0,
                ),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      _selectedBoard ?? '게시판을 선택하세요',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: _selectedBoard != null
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: _selectedBoard != null
                            ? const Color(0xFF191919)
                            : const Color(0xFF9E9E9E),
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      color: Color(0xFF757575),
                      size: 22.0,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_effectiveIsPresident &&
                        _noticeType != BoardNoticeType.none)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10.0),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: _noticeType == BoardNoticeType.pinned
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(6.0),
                        ),
                        child: Text(
                          _noticeBadgeLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _noticeType == BoardNoticeType.pinned
                                ? const Color(0xFFEF4444)
                                : const Color(0xFF8CC63F),
                          ),
                        ),
                      ),
                    TextField(
                      controller: _titleController,
                      style: const TextStyle(
                        fontSize: 18.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                      decoration: const InputDecoration(
                        hintText: '제목을 입력하세요.',
                        hintStyle: TextStyle(
                          fontSize: 18.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFBDBDBD),
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    const Divider(height: 20.0, color: Color(0xFFF2F2F2)),
                    TextField(
                      controller: _contentController,
                      maxLines: null,
                      minLines: 8,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: Color(0xFF333333),
                        height: 1.6,
                      ),
                      decoration: const InputDecoration(
                        hintText: '내용을 입력하세요.',
                        hintStyle: TextStyle(
                          fontSize: 14.5,
                          color: Color(0xFFBDBDBD),
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    if (_tags.isNotEmpty) ...[
                      const SizedBox(height: 16.0),
                      Wrap(
                        spacing: 6.0,
                        runSpacing: 6.0,
                        children: _tags.map((tag) {
                          return Chip(
                            label: Text(
                              '#$tag',
                              style: const TextStyle(
                                fontSize: 12.0,
                                color: Color(0xFF8CC63F),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: const Color(0xFFF1F8E9),
                            deleteIconColor: const Color(0xFF8CC63F),
                            side: BorderSide.none,
                            onDeleted: () {
                              setState(() {
                                _tags.remove(tag);
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    if (_uploading) ...[
                      const SizedBox(height: 16.0),
                      const Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF8CC63F),
                            ),
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            '사진을 올리는 중...',
                            style: TextStyle(
                              fontSize: 13.0,
                              color: Color(0xFF757575),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_attachments.isNotEmpty) ...[
                      const SizedBox(height: 16.0),
                      Column(
                        children: _attachments.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final item = entry.value;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8.0),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12.0,
                              vertical: 10.0,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8F9FA),
                              borderRadius: BorderRadius.circular(10.0),
                              border: Border.all(
                                color: const Color(0xFFE5E7EB),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (item.type == BoardAttachmentType.image)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6.0),
                                    child: appImage(
                                      item.fileUrl,
                                      width: 36.0,
                                      height: 36.0,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.image_outlined,
                                        size: 20.0,
                                        color: Color(0xFF8CC63F),
                                      ),
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.description_outlined,
                                    size: 20.0,
                                    color: Color(0xFF8CC63F),
                                  ),
                                const SizedBox(width: 10.0),
                                Expanded(
                                  child: Text(
                                    item.fileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.0,
                                      color: Color(0xFF191919),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _attachments.removeAt(idx);
                                    });
                                  },
                                  child: const Icon(
                                    Icons.close,
                                    size: 18.0,
                                    color: Color(0xFF9E9E9E),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 10.0,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.image_outlined,
                        color: Color(0xFF555555),
                        size: 22.0,
                      ),
                      onPressed: _uploading ? null : _pickImages,
                      tooltip: '사진 첨부',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.attach_file,
                        color: Color(0xFF555555),
                        size: 22.0,
                      ),
                      onPressed: _uploading ? null : _pickFiles,
                      tooltip: '파일 첨부',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.tag,
                        color: Color(0xFF555555),
                        size: 22.0,
                      ),
                      onPressed: _showTagInputDialog,
                      tooltip: '태그 추가',
                    ),
                    if (_effectiveIsPresident)
                      TextButton.icon(
                        onPressed: _showNoticeSettingDialog,
                        icon: Icon(
                          Icons.campaign_outlined,
                          size: 19.0,
                          color: _noticeType != BoardNoticeType.none
                              ? const Color(0xFF8CC63F)
                              : const Color(0xFF555555),
                        ),
                        label: Text(
                          _noticeBadgeLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _noticeType != BoardNoticeType.none
                                ? const Color(0xFF8CC63F)
                                : const Color(0xFF555555),
                          ),
                        ),
                      ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isAnonymous = !_isAnonymous;
                        });
                      },
                      child: Row(
                        children: [
                          Text(
                            '익명',
                            style: TextStyle(
                              fontSize: 13.0,
                              fontWeight: FontWeight.w600,
                              color: _isAnonymous
                                  ? const Color(0xFF8CC63F)
                                  : const Color(0xFF757575),
                            ),
                          ),
                          const SizedBox(width: 6.0),
                          SizedBox(
                            width: 18.0,
                            height: 18.0,
                            child: Checkbox(
                              value: _isAnonymous,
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
                                  _isAnonymous = val ?? false;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
