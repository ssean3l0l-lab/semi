import 'package:flutter/material.dart';
import '../../services/share_service.dart';
import '../../widgets/app_image.dart';

class BannerDetailScreen extends StatelessWidget {
  final String bannerImage;
  final String title;
  final String date;
  final String location;
  final String participants;
  final String shareUrl;
  final List? clubTags;

  const BannerDetailScreen({
    super.key,
    required this.bannerImage,
    required this.title,
    required this.date,
    required this.location,
    required this.participants,
    this.shareUrl = 'shingu.club/banner/20261010/sg',
    this.clubTags,
  });

  void _share(BuildContext context) {
    ShareService.share(
      context,
      title: title,
      message: '[신구대 동아리] $title · $date',
      url: shareUrl,
      imagePath: bannerImage,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.share_outlined,
              color: Colors.black,
              size: 22,
            ),
            onPressed: () => _share(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 배너 상세 포스터 이미지 (가로 폭에 맞춰 원본 비율 유지)
            appImage(
              bannerImage,
              width: double.infinity,
              fit: BoxFit.fitWidth,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 320.0,
                width: double.infinity,
                color: const Color(0xFFF2F4F7),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8.0),
                    Text(
                      '이미지 경로 확인: $bannerImage',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF757575),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24.0),

            // 일정, 장소, 참여 대상 정보
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                children: [
                  _buildInfoRow(Icons.calendar_today_outlined, '일정', date),
                  const SizedBox(height: 16.0),
                  _buildInfoRow(Icons.location_on_outlined, '장소', location),
                  const SizedBox(height: 16.0),
                  _buildInfoRow(Icons.people_outline, '참여', participants),
                ],
              ),
            ),

            // 참여 동아리 태그 (축제 등 해당 배너에 태그가 있을 때만 표시)
            if (clubTags != null && clubTags!.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20.0, 32.0, 20.0, 16.0),
                child: Text(
                  '참여 동아리',
                  style: TextStyle(
                    fontSize: 18.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: clubTags!.map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14.0,
                        vertical: 8.0,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7F7),
                        borderRadius: BorderRadius.circular(20.0),
                        border: Border.all(color: const Color(0xFFEEEEEE)),
                      ),
                      child: Text(
                        tag.toString(),
                        style: const TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF333333),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 48.0),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10.0),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F7F7),
            borderRadius: BorderRadius.circular(12.0),
          ),
          child: Icon(icon, size: 20.0, color: const Color(0xFF555555)),
        ),
        const SizedBox(width: 16.0),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.0,
                  color: Color(0xFF9E9E9E),
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF191919),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
