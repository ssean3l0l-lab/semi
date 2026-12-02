import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_client.dart';
import 'club_news_write_screen.dart';
import '../../widgets/app_image.dart';

class ClubNewsPhotoPickerScreen extends StatefulWidget {
  final String clubName;
  final String clubLogo;

  const ClubNewsPhotoPickerScreen({
    super.key,
    required this.clubName,
    required this.clubLogo,
  });

  @override
  State createState() => _ClubNewsPhotoPickerScreenState();
}

class _ClubNewsPhotoPickerScreenState extends State {
  static const int _maxImages = 5;

  /// 이번에 사진 보관함/카메라에서 가져와 서버에 올린 사진 주소들
  final List _gallery = [];
  final List _selectedImages = [];
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    // 화면이 열리면 바로 사진 보관함을 띄움
    WidgetsBinding.instance.addPostFrameCallback((_) => _pick(ImageSource.gallery));
  }

  /// 사진 보관함(여러 장) 또는 카메라 → 서버에 올리고 선택 목록에 추가
  Future<void> _pick(ImageSource source) async {
    if (_uploading) return;
    final remain = _maxImages - _selectedImages.length;
    if (remain <= 0) {
      _snack('사진은 최대 $_maxImages개까지만 선택할 수 있습니다.');
      return;
    }
    final picker = ImagePicker();
    List<XFile> picked;
    try {
      if (source == ImageSource.camera) {
        final one = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1600,
        );
        picked = one == null ? [] : [one];
      } else {
        picked = await picker.pickMultiImage(
          imageQuality: 85,
          maxWidth: 1600,
          limit: remain > 1 ? remain : null,
        );
      }
    } catch (_) {
      _snack('사진을 불러오지 못했어요. 사진·카메라 접근 권한을 확인해 주세요.');
      return;
    }
    if (picked.isEmpty || !mounted) return;

    setState(() => _uploading = true);
    try {
      final files = <({String name, List<int> bytes, String? mimeType})>[];
      for (final x in picked.take(remain)) {
        files.add((name: x.name, bytes: await x.readAsBytes(), mimeType: x.mimeType));
      }
      final uploaded = await ApiClient.instance.uploadFiles(files);
      if (!mounted) return;
      setState(() {
        for (final f in uploaded) {
          final url = f['fileUrl']?.toString();
          if (url == null) continue;
          _gallery.insert(0, url);
          _selectedImages.add(url);
        }
      });
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Widget _sourceTile(IconData icon, String label, ImageSource source) {
    return GestureDetector(
      onTap: () => _pick(source),
      child: Container(
        color: const Color(0xFFF1F8E9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF8CC63F), size: 30.0),
            const SizedBox(height: 6.0),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF558B2F),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidget = widget as ClubNewsPhotoPickerScreen;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF191919)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          children: [
            Text(
              '사진 선택',
              style: TextStyle(
                color: Color(0xFF191919),
                fontWeight: FontWeight.bold,
                fontSize: 16.0,
              ),
            ),
          ],
        ),
        centerTitle: false,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 20.0),
              child: GestureDetector(
                onTap: _selectedImages.isNotEmpty
                    ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ClubNewsWriteScreen(
                              clubName: screenWidget.clubName,
                              clubLogo: screenWidget.clubLogo,
                              selectedImages: List.from(_selectedImages),
                            ),
                          ),
                        );
                      }
                    : null,
                child: Text(
                  '${_selectedImages.length} 선택',
                  style: TextStyle(
                    fontSize: 16.0,
                    fontWeight: FontWeight.bold,
                    color: _selectedImages.isNotEmpty
                        ? const Color(0xFF8CC63F)
                        : const Color(0xFFBDBDBD),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_selectedImages.isNotEmpty)
            Container(
              height: 90.0,
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              color: const Color(0xFFFAFAFA),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedImages.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(width: 12.0),
                itemBuilder: (context, index) {
                  final imgPath = _selectedImages[index].toString();
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.0),
                        child: appImage(
                          imgPath,
                          width: 74.0,
                          height: 74.0,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            width: 74,
                            height: 74,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _selectedImages.remove(imgPath)),
                          child: Container(
                            width: 22.0,
                            height: 22.0,
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          if (_uploading)
            const LinearProgressIndicator(
              color: Color(0xFF8CC63F),
              backgroundColor: Color(0xFFF1F8E9),
            ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(2.0),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2.0,
                mainAxisSpacing: 2.0,
                childAspectRatio: 1.0,
              ),
              // 앞 2칸: 사진 보관함 / 카메라, 그 뒤: 가져온 사진
              itemCount: _gallery.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _sourceTile(
                    Icons.photo_library_outlined,
                    '사진 보관함',
                    ImageSource.gallery,
                  );
                }
                if (index == 1) {
                  return _sourceTile(
                    Icons.photo_camera_outlined,
                    '카메라',
                    ImageSource.camera,
                  );
                }
                final imgPath = _gallery[index - 2].toString();
                final isSelected = _selectedImages.contains(imgPath);
                final selectedIndex = _selectedImages.indexOf(imgPath) + 1;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedImages.remove(imgPath);
                      } else {
                        // 요구사항 1: 최대 5개까지만 선택 가능 제한
                        if (_selectedImages.length >= 5) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('사진은 최대 5개까지만 선택할 수 있습니다.'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                          return;
                        }
                        _selectedImages.add(imgPath);
                      }
                    });
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      appImage(
                        imgPath,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) =>
                            Container(color: Colors.grey),
                      ),
                      if (isSelected)
                        Container(
                          color: Colors.black.withValues(alpha: 0.3),
                          alignment: Alignment.topRight,
                          padding: const EdgeInsets.all(8.0),
                          child: Container(
                            width: 26.0,
                            height: 26.0,
                            decoration: const BoxDecoration(
                              color: Color(0xFF8CC63F),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$selectedIndex',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.0,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
