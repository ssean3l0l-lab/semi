import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/club_member_models.dart';
import '../../services/api_client.dart';
import '../../services/club_member_repository.dart';
import '../../utils/korean_search_utils.dart';

class ClubMemberManageScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final bool? isPresident;

  const ClubMemberManageScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.isPresident,
  });

  @override
  State<ClubMemberManageScreen> createState() => _ClubMemberManageScreenState();
}

class _ClubMemberManageScreenState extends State<ClubMemberManageScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<ClubMemberModel> _members = [];
  String _searchQuery = '';
  String _selectedRoleFilter = '전체';
  bool _isLoading = true;
  bool _isSubmitting = false;

  bool get _effectiveIsPresident =>
      AppRole.isPresident && (widget.isPresident ?? true);

  List<ClubMemberModel> get _filteredMembers {
    final query = _searchQuery.trim();
    return _members.where((member) {
      if (_selectedRoleFilter != '전체' && member.role != _selectedRoleFilter) {
        return false;
      }
      if (query.isEmpty) return true;

      final nameMatch = KoreanSearchUtils.matches(member.name, query);
      final idMatch = member.studentId.contains(query);
      final deptMatch = KoreanSearchUtils.matches(member.department, query);
      return nameMatch || idMatch || deptMatch;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    AppRole.presidentNotifier.addListener(_handleRoleStatusChanged);

    if (!_effectiveIsPresident) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('동아리 회장만 접근할 수 있는 화면입니다.')),
        );
        Navigator.pop(context);
      });
      return;
    }

    _loadMembers();
  }

  @override
  void dispose() {
    AppRole.presidentNotifier.removeListener(_handleRoleStatusChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _handleRoleStatusChanged() {
    if (!mounted) return;
    if (!AppRole.isPresident) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _loadMembers() async {
    setState(() {
      _isLoading = true;
    });

    final data = await ClubMemberRepository.instance.fetchClubMembers(
      widget.clubId,
    );

    if (!mounted) return;
    setState(() {
      _members = data;
      _isLoading = false;
    });
  }

  void _showRoleFilterSheet() {
    showModalBottomSheet<void>(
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
                  '직책별 부원 필터',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                const SizedBox(height: 14.0),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: ClubRoleOptions.filterRoles.map((role) {
                    final isSelected = _selectedRoleFilter == role;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedRoleFilter = role;
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 8.0,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF8CC63F)
                              : const Color(0xFFF7F7F7),
                          borderRadius: BorderRadius.circular(20.0),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF8CC63F)
                                : const Color(0xFFEEEEEE),
                          ),
                        ),
                        child: Text(
                          role,
                          style: TextStyle(
                            fontSize: 13.0,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF555555),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 시안 Frame 34: 직책 변경 목록 모달
  Future<void> _showRoleChangeDialog(ClubMemberModel member) async {
    if (_isSubmitting) return;

    final selectedRole = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 42.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(ClubRoleOptions.assignableRoles.length, (
              index,
            ) {
              final role = ClubRoleOptions.assignableRoles[index];
              final isCurrentRole = member.role == role;
              final isLast =
                  index == ClubRoleOptions.assignableRoles.length - 1;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => Navigator.pop(dialogContext, role),
                    child: Container(
                      width: double.infinity,
                      height: 50.0,
                      alignment: Alignment.center,
                      child: Text(
                        role,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: isCurrentRole
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: isCurrentRole
                              ? const Color(0xFF8CC63F)
                              : const Color(0xFF191919),
                        ),
                      ),
                    ),
                  ),
                  if (!isLast)
                    const Divider(
                      height: 1.0,
                      thickness: 1.0,
                      color: Color(0xFFEEEEEE),
                    ),
                ],
              );
            }),
          ),
        );
      },
    );

    if (selectedRole == null || !mounted) return;
    if (selectedRole == member.role) return;

    // 다른 부원에게 '회장' 권한을 부여하는 경우: 권한 상실 경고 Alert 표시
    if (selectedRole == ClubRoleOptions.president) {
      if (member.isCurrentUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('이미 회장 권한을 보유하고 있습니다.'),
            duration: Duration(seconds: 1),
          ),
        );
        return;
      }
      await _showPresidentTransferConfirmAlert(member);
      return;
    }

    // 본인(회장)의 직책을 일반 직책으로 직접 낮추려 할 때 안내
    if (member.isCurrentUser && member.isPresident) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('다른 부원에게 먼저 회장 권한을 위임해야 직책을 변경할 수 있습니다.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    await ClubMemberRepository.instance.updateMemberRole(
      clubId: widget.clubId,
      memberId: member.memberId,
      newRole: selectedRole,
    );

    if (!mounted) return;
    await _loadMembers();
    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${member.name} 님의 직책이 '$selectedRole'(으)로 변경되었습니다."),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  /// 회장 권한 위임 시 현재 가진 권한이 즉시 사라진다는 경고 Alert
  Future<void> _showPresidentTransferConfirmAlert(
    ClubMemberModel targetMember,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 34.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.0),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22.0, 26.0, 22.0, 22.0),
                child: Column(
                  children: [
                    const Text(
                      '회장 권한 위임 안내',
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                    const SizedBox(height: 10.0),
                    Text(
                      '${targetMember.name} 님에게 회장 권한을 부여하면\n현재 가지고 있는 모든 회장 권한이 즉시 사라지며,\n동아리 관리 화면에 더 이상 접근할 수 없습니다.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF555555),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(
                height: 1.0,
                thickness: 1.0,
                color: Color(0xFFEEEEEE),
              ),
              SizedBox(
                height: 48.0,
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext, false),
                        child: const Center(
                          child: Text(
                            '취소',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF757575),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(
                      width: 1.0,
                      thickness: 1.0,
                      color: Color(0xFFEEEEEE),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext, true),
                        child: const Center(
                          child: Text(
                            '권한 넘기기',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
    });

    await ClubMemberRepository.instance.transferPresidency(
      clubId: widget.clubId,
      newPresidentMemberId: targetMember.memberId,
    );

    if (!mounted) return;

    // 1. 전역 회장 권한 즉시 해제
    AppRole.revokePresident();

    // 2. 사용자 알림 안내
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${targetMember.name} 님에게 회장 권한을 위임했습니다. 현재 계정의 모든 회장 권한이 해제되었습니다.',
        ),
        duration: const Duration(seconds: 5),
      ),
    );

    // 3. 회장 전용 화면(부원 명단 및 권한 관리 -> 내 동아리 관리) 즉시 이탈
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(true);
    }
  }

  /// 시안 중앙: 부원 강퇴 확인 Alert
  Future<void> _showKickConfirmDialog(ClubMemberModel member) async {
    if (_isSubmitting) return;

    if (member.isCurrentUser || member.isPresident) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('회장 본인은 강퇴할 수 없습니다.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 42.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.0),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 30.0,
                ),
                child: Text(
                  '${member.name} 님을 강퇴하시겠습니까?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
              ),
              const Divider(
                height: 1.0,
                thickness: 1.0,
                color: Color(0xFFEEEEEE),
              ),
              SizedBox(
                height: 48.0,
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext, false),
                        child: const Center(
                          child: Text(
                            '취소',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF555555),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(
                      width: 1.0,
                      thickness: 1.0,
                      color: Color(0xFFEEEEEE),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext, true),
                        child: const Center(
                          child: Text(
                            '확인',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF191919),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    // 목록에서 바로 빼고(기다리지 않게), 서버 처리는 뒤에서
    final index = _members.indexWhere((m) => m.memberId == member.memberId);
    setState(() {
      _members.removeWhere((m) => m.memberId == member.memberId);
    });
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text('${member.name} 님이 동아리에서 강퇴되었습니다.'),
        duration: const Duration(seconds: 1),
      ),
    );

    try {
      await ClubMemberRepository.instance.kickMember(
        clubId: widget.clubId,
        memberId: member.memberId,
      );
    } catch (e) {
      // 실패하면 목록에 다시 넣고 알려 줌
      if (!mounted) return;
      setState(() {
        if (!_members.any((m) => m.memberId == member.memberId)) {
          _members.insert(index < 0 ? _members.length : index, member);
        }
      });
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '강퇴하지 못했어요: ${e is ApiException ? e.message : e}',
            ),
          ),
        );
    }
  }

  Widget _buildRoleBadge(ClubMemberModel member) {
    final Color bgColor;
    final Color textColor;

    if (member.isPresident) {
      bgColor = const Color(0xFFF1F8E9);
      textColor = const Color(0xFF8CC63F);
    } else if (member.isExecutive) {
      bgColor = const Color(0xFFF1F8E9);
      textColor = const Color(0xFF7CB342);
    } else {
      bgColor = const Color(0xFFF3F4F6);
      textColor = const Color(0xFF757575);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Text(
        member.role,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildMemberRow(ClubMemberModel member) {
    final bool canKick = !member.isCurrentUser && !member.isPresident;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF2F2F2), width: 1.0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.name,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    _buildRoleBadge(member),
                  ],
                ),
                const SizedBox(height: 5.0),
                Text(
                  '${member.department} · ${member.grade}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF9E9E9E),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8.0),
          GestureDetector(
            onTap: () => _showRoleChangeDialog(member),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 11.0,
                vertical: 7.0,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(color: const Color(0xFFE0E0E0)),
              ),
              child: const Text(
                '직책 변경',
                style: TextStyle(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF555555),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6.0),
          GestureDetector(
            onTap: () => _showKickConfirmDialog(member),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 11.0,
                vertical: 7.0,
              ),
              decoration: BoxDecoration(
                color: canKick
                    ? const Color(0xFFFFEBEE)
                    : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Text(
                '부원 강퇴',
                style: TextStyle(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w600,
                  color: canKick
                      ? const Color(0xFFE57373)
                      : const Color(0xFFBDBDBD),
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
    if (!_effectiveIsPresident) {
      return const Scaffold(backgroundColor: Colors.white);
    }

    final visibleMembers = _filteredMembers;
    final bool hasActiveFilter = _selectedRoleFilter != '전체';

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
        title: const Text(
          '부원 명단 및 권한 관리',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 0.0),
            child: Column(
              children: [
                Container(
                  height: 46.0,
                  padding: const EdgeInsets.symmetric(horizontal: 14.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F7),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search,
                        size: 20.0,
                        color: Color(0xFF9E9E9E),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF191919),
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: '이름 또는 학번으로 검색',
                            hintStyle: TextStyle(
                              fontSize: 13.0,
                              color: Color(0xFFBDBDBD),
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                          child: const Padding(
                            padding: EdgeInsets.only(right: 8.0),
                            child: Icon(
                              Icons.cancel,
                              size: 18.0,
                              color: Color(0xFFBDBDBD),
                            ),
                          ),
                        ),
                      GestureDetector(
                        onTap: _showRoleFilterSheet,
                        child: Icon(
                          Icons.tune,
                          size: 20.0,
                          color: hasActiveFilter
                              ? const Color(0xFF8CC63F)
                              : const Color(0xFF757575),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16.0, bottom: 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        hasActiveFilter
                            ? '전체 부원 ($_selectedRoleFilter)'
                            : '전체 부원',
                        style: const TextStyle(
                          fontSize: 15.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                      Text(
                        '${visibleMembers.length}명',
                        style: const TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF9E9E9E),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1.0, thickness: 1.0, color: Color(0xFFF2F2F2)),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : visibleMembers.isEmpty
                ? const Center(
                    child: Text(
                      '조건에 해당하는 부원이 없습니다.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 32.0),
                    itemCount: visibleMembers.length,
                    itemBuilder: (context, index) {
                      return _buildMemberRow(visibleMembers[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
