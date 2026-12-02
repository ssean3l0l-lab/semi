import 'package:flutter/material.dart';

import '../screens/common/banner_detail_screen.dart';
import '../screens/common/club_news_screen.dart';
import '../screens/common/club_post_detail_screen.dart';
import '../screens/common/home_screen.dart';
import 'api_client.dart';
import 'board_repository.dart';
import 'club_repository.dart';
import 'share_service.dart';

/// 공유 링크로 들어온 사람에게 그 배너 · 게시글 · 소식을 바로 열어 줌 (로그인 후 메인 화면에서 호출)
class ShareRouter {
  ShareRouter._();

  static Future<void> openPending(BuildContext context) async {
    final p = ShareService.takePending();
    if (p == null) return;

    void snack(String msg) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }

    try {
      switch (p['share']) {
        case 'banner':
          final i = int.tryParse(p['id'] ?? '');
          if (i == null || i < 0 || i >= homeBannerData.length) {
            snack('배너를 찾을 수 없어요.');
            return;
          }
          final b = homeBannerData[i];
          if (!context.mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BannerDetailScreen(
                bannerImage: (b['detailImage'] ?? b['homeImage']).toString(),
                title: b['title'].toString(),
                date: (b['date'] ?? '').toString(),
                location: (b['location'] ?? '').toString(),
                participants: (b['participants'] ?? '').toString(),
                shareUrl: ShareService.link({'share': 'banner', 'id': '$i'}),
                clubTags: ((b['tags'] as List?) ?? [])
                    .map((e) => e.toString())
                    .toList(),
              ),
            ),
          );

        case 'post':
          final clubId = int.tryParse(p['club'] ?? '');
          final postId = int.tryParse(p['post'] ?? '');
          if (clubId == null || postId == null) return;
          final club = await ClubRepository.instance.fetchClubDetail(clubId);
          final post = await BoardRepository.instance.fetchPostDetail(
            clubId,
            postId,
          );
          if (!context.mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClubPostDetailScreen(
                clubId: clubId,
                clubName: club.clubName,
                initialPost: post,
                isPresident: ClubRepository.instance.isPresidentOf(clubId),
              ),
            ),
          );

        case 'news':
          final clubId = int.tryParse(p['club'] ?? '');
          final newsId = int.tryParse(p['news'] ?? '');
          if (clubId == null) return;
          final club = await ClubRepository.instance.fetchClubDetail(clubId);
          if (!context.mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClubNewsScreen(
                clubName: club.clubName,
                clubLogo: club.logoUrl.isNotEmpty
                    ? club.logoUrl
                    : 'assets/images/logo-dforce.png',
                clubId: clubId,
                focusNewsId: newsId,
              ),
            ),
          );
      }
    } on ApiException catch (e) {
      snack(
        e.statusCode == 403
            ? '동아리 회원만 볼 수 있는 글이에요.'
            : e.statusCode == 404
            ? '삭제되었거나 찾을 수 없는 글이에요.'
            : '공유된 글을 열지 못했어요: ${e.message}',
      );
    } catch (e) {
      snack('공유된 글을 열지 못했어요.');
    }
  }
}
