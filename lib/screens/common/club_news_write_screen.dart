import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/news_repository.dart';
import '../../widgets/app_image.dart';

class ClubNewsWriteScreen extends StatefulWidget {
  final String clubName;
  final String clubLogo;
  final List selectedImages;

  const ClubNewsWriteScreen({
    super.key,
    required this.clubName,
    required this.clubLogo,
    required this.selectedImages,
  });

  static final List draftPosts = [];

  @override
  State createState() => _ClubNewsWriteScreenState();
}

class _ClubNewsWriteScreenState extends State {
  late List _images;
  final TextEditingController _contentController = TextEditingController();
  String? _loadedDraftId;

  ClubNewsWriteScreen get _screenWidget => widget as ClubNewsWriteScreen;

  List get _clubDrafts {
    return ClubNewsWriteScreen.draftPosts
        .where((draft) => draft['clubName'] == _screenWidget.clubName)
        .toList();
  }

  bool get _hasDraftableContent {
    return _contentController.text.trim().isNotEmpty || _images.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _images = List.from(_screenWidget.selectedImages);
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  String _getFormattedDate() {
    final now = DateTime.now();
    final yy = now.year.toString().substring(2);
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return '$yy/$mm/$dd $hh:$min';
  }

  bool _isSameImages(List a, List b) {
    if (a.length != b.length) return false;
    for (int i = 0; i != a.length; i++) {
      if (a[i].toString() != b[i].toString()) return false;
    }
    return true;
  }

  /// 불러왔던 임시저장 글을 목록·서버에서 지움
  void _removeLoadedDraft() {
    if (_loadedDraftId == null) return;
    final loaded = ClubNewsWriteScreen.draftPosts
        .where((d) => d['id'] == _loadedDraftId)
        .toList();
    for (final d in loaded) {
      NewsRepository.instance.deleteDraft(d);
    }
    _loadedDraftId = null;
  }

  void _saveCurrentAsDraft() {
    final trimmedContent = _contentController.text.trim();

    _removeLoadedDraft();

    if (_hasDraftableContent) {
      final isDuplicate = _clubDrafts.any(
        (d) =>
            (d['content']?.toString().trim() ?? '') == trimmedContent &&
            _isSameImages((d['images'] as List?) ?? const [], _images),
      );

      if (!isDuplicate) {
        // 화면 목록에 넣고 서버에도 저장
        NewsRepository.instance.saveDraft(
          _screenWidget.clubName,
          images: List.from(_images),
          content: _contentController.text,
          date: _getFormattedDate(),
        );
      }
    }

    _navigateToNewsScreen();
  }

  void _navigateToNewsScreen() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future _handleExitConfirm() async {
    if (!_hasDraftableContent) {
      Navigator.pop(context);
      return;
    }

    final result = await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: const Text(
          '임시저장',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
            color: Color(0xFF191919),
          ),
        ),
        content: const Text(
          '작성 중인 게시물을 임시저장하시겠습니까?',
          style: TextStyle(fontSize: 14.5, color: Color(0xFF333333)),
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
            onPressed: () => Navigator.pop(dialogContext, 'saved'),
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

    if (!mounted) return;
    if (result == 'saved') {
      _saveCurrentAsDraft();
    } else if (result == 'discard') {
      _navigateToNewsScreen();
    }
  }

  Widget _buildDraftThumbnail(List draftImages) {
    final extraCount = draftImages.length - 1;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8.0),
      child: SizedBox(
        width: 48.0,
        height: 48.0,
        child: Stack(
          fit: StackFit.expand,
          children: [
            appImage(
              draftImages.first.toString(),
              fit: BoxFit.cover,
              errorBuilder: (c, e, s) => Container(
                color: const Color(0xFFE8F5E9),
                child: const Icon(
                  Icons.image,
                  color: Color(0xFF8CC63F),
                  size: 20.0,
                ),
              ),
            ),
            if (extraCount > 0)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount장',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
            final currentDrafts = _clubDrafts;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '임시저장 글 (${currentDrafts.length})',
                      style: const TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                    const SizedBox(height: 12.0),
                    if (currentDrafts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24.0),
                        child: Center(
                          child: Text(
                            '임시저장된 게시글이 없습니다.',
                            style: TextStyle(color: Color(0xFF9E9E9E)),
                          ),
                        ),
                      )
                    else
                      ...currentDrafts.map((draft) {
                        draft['id'] ??= 'news_draft_${identityHashCode(draft)}';
                        final rawContent =
                            draft['content']?.toString().trim() ?? '';
                        final draftImages =
                            (draft['images'] as List?) ?? const [];

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: draftImages.isNotEmpty
                              ? _buildDraftThumbnail(draftImages)
                              : null,
                          title: Text(
                            rawContent,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF191919),
                            ),
                          ),
                          subtitle: Text(
                            draft['date']?.toString() ?? '',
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
                              if (_loadedDraftId == draft['id']) {
                                _loadedDraftId = null;
                              }
                              NewsRepository.instance.deleteDraft(draft);
                              setSheetState(() {});
                              setState(() {});
                            },
                          ),
                          onTap: () {
                            setState(() {
                              _loadedDraftId = draft['id']?.toString();
                              _images = List.from(draftImages);
                              _contentController.text =
                                  draft['content']?.toString() ?? '';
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
      },
    );
  }

  bool _submitting = false;

  /// 서버에 소식 올리기 (POST /news) → 성공하면 소식 화면으로 돌아감
  Future<void> _submitNewPost() async {
    if (_submitting) return;
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('사진을 1장 이상 추가해 주세요.')));
      return;
    }
    if (_contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('내용을 입력해 주세요.')));
      return;
    }

    setState(() => _submitting = true);
    final Map<String, dynamic> newPost;
    try {
      newPost = await NewsRepository.instance.create(
        _screenWidget.clubName,
        images: _images.map((e) => e.toString()).toList(),
        content: _contentController.text.trim(),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    if (!mounted) return;
    _removeLoadedDraft();

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('게시물이 성공적으로 등록되었습니다.')));

    final navigator = Navigator.of(context);
    navigator.pop(newPost);
    if (navigator.canPop()) {
      navigator.pop(newPost);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draftCount = _clubDrafts.length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        await _handleExitConfirm();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Color(0xFF191919), size: 24.0),
            onPressed: _handleExitConfirm,
          ),
          actions: [
            if (draftCount != 0)
              TextButton(
                onPressed: _showDraftsSheet,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF555555),
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                ),
                child: Text(
                  '임시 $draftCount',
                  style: const TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            TextButton(
              onPressed: _saveCurrentAsDraft,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF555555),
                padding: const EdgeInsets.symmetric(horizontal: 10.0),
              ),
              child: const Text(
                '임시저장',
                style: TextStyle(fontSize: 14.0, fontWeight: FontWeight.w500),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16.0, left: 6.0),
              child: Center(
                child: GestureDetector(
                  onTap: _submitNewPost,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14.0,
                      vertical: 7.0,
                    ),
                    decoration: BoxDecoration(
                      color: _hasDraftableContent
                          ? const Color(0xFF8CC63F)
                          : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Text(
                      '등록',
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.bold,
                        color: _hasDraftableContent
                            ? Colors.white
                            : const Color(0xFF8CC63F),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8.0),
                    child: appImage(
                      _screenWidget.clubLogo,
                      width: 36.0,
                      height: 36.0,
                      fit: BoxFit.cover,
                      errorBuilder: (c, e, s) =>
                          Container(width: 36, height: 36, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Text(
                    _screenWidget.clubName,
                    style: const TextStyle(
                      fontSize: 15.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16.0),
              SizedBox(
                height: 160.0,
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(canvasColor: Colors.transparent),
                  child: ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: false,
                    proxyDecorator:
                        (Widget child, int index, Animation animation) {
                          return Material(
                            color: Colors.transparent,
                            elevation: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 4,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: child,
                            ),
                          );
                        },
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _images.removeAt(oldIndex);
                        _images.insert(newIndex, item);
                      });
                    },
                    itemCount: _images.length,
                    itemBuilder: (context, index) {
                      return ReorderableDragStartListener(
                        key: ValueKey('${_images[index]}_$index'),
                        index: index,
                        child: Container(
                          width: 160.0,
                          margin: const EdgeInsets.only(right: 12.0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16.0),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16.0),
                                child: appImage(
                                  _images[index].toString(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) =>
                                      Container(color: Colors.grey),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _images.removeAt(index);
                                    });
                                  },
                                  child: Container(
                                    width: 28.0,
                                    height: 28.0,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.6,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 16,
                                    ),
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
              ),
              const SizedBox(height: 24.0),
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TextField(
                      controller: _contentController,
                      maxLines: 10,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        hintText: '동아리 소식을 공유해 주세요.',
                        hintStyle: TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 14.0,
                        ),
                        border: InputBorder.none,
                        counterText: '',
                      ),
                      style: const TextStyle(
                        fontSize: 14.0,
                        height: 1.5,
                        color: Color(0xFF191919),
                      ),
                      onChanged: (val) => setState(() {}),
                    ),
                    const SizedBox(height: 8.0),
                    Text(
                      '${_contentController.text.length} / 2,000',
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
        ),
      ),
    );
  }
}
