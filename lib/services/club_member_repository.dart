import 'package:flutter/foundation.dart';

import '../models/club_member_models.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'club_repository.dart';

/// 부원 명단 및 권한 관리 (백엔드 API 연결, 회장 전용)
class ClubMemberRepository extends ChangeNotifier {
  ClubMemberRepository._();
  static final ClubMemberRepository instance = ClubMemberRepository._();

  final ApiClient _api = ApiClient.instance;

  /// GET /api/clubs/{clubId}/members — 직책 순(회장 → 부원)으로 옴
  Future<List<ClubMemberModel>> fetchClubMembers(int clubId) async {
    return asJsonList(
      await _api.get('/api/clubs/$clubId/members'),
    ).map(ClubMemberModel.fromJson).toList();
  }

  /// PATCH /api/clubs/{clubId}/members/{memberId}/role
  /// Body: { "role": newRole }  (회장, 부회장, 총무, 기획부장, 홍보 부장, 관리 부장, 부원)
  Future<ClubMemberModel> updateMemberRole({
    required int clubId,
    required int memberId,
    required String newRole,
  }) async {
    final updated = ClubMemberModel.fromJson(
      asJsonMap(
        await _api.patch(
          '/api/clubs/$clubId/members/$memberId/role',
          body: {'role': newRole},
        ),
      ),
    );
    notifyListeners();
    return updated;
  }

  /// POST /api/clubs/{clubId}/members/{newPresidentMemberId}/transfer-president
  /// 서버가 한 트랜잭션으로 기존 회장을 '부원'으로, 대상 부원을 '회장'으로 변경
  Future<void> transferPresidency({
    required int clubId,
    required int newPresidentMemberId,
  }) async {
    await _api.post(
      '/api/clubs/$clubId/members/$newPresidentMemberId/transfer-president',
    );
    // 내가 더 이상 회장이 아니므로 내 동아리 목록과 회장 UI 여부를 다시 받음
    await ClubRepository.instance.refreshJoinedClubs();
    await AuthService.instance.refreshMe();
    notifyListeners();
  }

  /// DELETE /api/clubs/{clubId}/members/{memberId}
  Future<void> kickMember({required int clubId, required int memberId}) async {
    await _api.delete('/api/clubs/$clubId/members/$memberId');
    notifyListeners();
    // 회원 수 갱신은 기다리지 않고 뒤에서 (실패해도 무시)
    _refreshClubInBackground(clubId);
  }

  Future<void> _refreshClubInBackground(int clubId) async {
    try {
      await ClubRepository.instance.fetchClubDetail(clubId);
      await ClubRepository.instance.refreshJoinedClubs();
    } catch (_) {
      // 갱신 실패는 무시
    }
  }
}
