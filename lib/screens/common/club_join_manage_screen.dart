import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/club_models.dart';
import '../../services/club_repository.dart';
import 'club_apply_screen.dart';
import 'my_clubs_screen.dart';

class ClubJoinManageScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final String clubLogo;
  final bool? isPresident;

  const ClubJoinManageScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    required this.clubLogo,
    this.isPresident,
  });

  @override
  State<ClubJoinManageScreen> createState() => _ClubJoinManageScreenState();
}

class _ClubJoinManageScreenState extends State<ClubJoinManageScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<ClubApplicationModel> _applications = [];
  bool _isLoading = true;

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  List<ClubApplicationModel> get _pendingApplications => _applications
      .where((a) => a.status == JoinApplicationStatus.pending)
      .toList();

  List<ClubApplicationModel> get _processedApplications {
    final list = _applications
        .where((a) => a.status != JoinApplicationStatus.pending)
        .toList();
    list.sort((a, b) {
      final aTime = a.processedAt ?? a.appliedAt;
      final bTime = b.processedAt ?? b.appliedAt;
      return bTime.compareTo(aTime);
    });
    return list;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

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

    _loadApplications();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadApplications() async {
    final list = await ClubRepository.instance.fetchClubApplications(
      widget.clubId,
    );
    if (!mounted) return;
    setState(() {
      _applications = list;
      _isLoading = false;
    });
  }

  Future<void> _handleDecision(
    ClubApplicationModel application, {
    required bool approve,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        title: Text(
          approve ? '가입 승인' : '가입 거절',
          style: const TextStyle(
            fontSize: 17.0,
            fontWeight: FontWeight.bold,
            color: Color(0xFF191919),
          ),
        ),
        content: Text(
          approve
              ? '${application.applicantName} 님의 동아리 가입을 승인하시겠습니까?'
              : '${application.applicantName} 님의 동아리 가입 신청을 거절하시겠습니까?',
          style: const TextStyle(
            fontSize: 14.0,
            color: Color(0xFF555555),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소', style: TextStyle(color: Color(0xFF9E9E9E))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              approve ? '가입 승인' : '거절',
              style: TextStyle(
                color: approve
                    ? const Color(0xFF8CC63F)
                    : const Color(0xFFEF4444),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final updated = await ClubRepository.instance.decideClubApplication(
      clubId: widget.clubId,
      applicationId: application.applicationId,
      approve: approve,
    );

    if (approve) {
      final joinedIndex = MyClubsScreen.joinedClubs.indexWhere(
        (c) => c['clubId'] == widget.clubId,
      );
      if (joinedIndex != -1) {
        final currentCount =
            MyClubsScreen.joinedClubs[joinedIndex]['memberCount'] as int? ?? 0;
        MyClubsScreen.joinedClubs[joinedIndex]['memberCount'] =
            currentCount + 1;
        MyClubsScreen.clubsNotifier.notify();
      }
    }

    if (!mounted) return;
    setState(() {
      _applications.removeWhere(
        (a) => a.applicationId == application.applicationId,
      );
      _applications.insert(0, updated);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          approve
              ? '${application.applicantName} 님의 가입이 승인되었습니다.'
              : '${application.applicantName} 님의 가입 신청이 거절되었습니다.',
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _openApplicationDetail(ClubApplicationModel application) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClubApplyScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          clubLogo: widget.clubLogo,
          application: application,
        ),
      ),
    );
  }

  Widget _buildApplicationCard(
    ClubApplicationModel application, {
    required bool isPending,
  }) {
    final bool isRejected =
        application.status == JoinApplicationStatus.rejected;

    return Container(
      margin: const EdgeInsets.only(bottom: 14.0),
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  application.applicantName,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _openApplicationDetail(application),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 2.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '지원서 열람',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF555555),
                        ),
                      ),
                      SizedBox(width: 2.0),
                      Icon(
                        Icons.chevron_right,
                        size: 16.0,
                        color: Color(0xFF555555),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4.0),
          Text(
            application.departmentGradeAndStudentId,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF555555)),
          ),
          const SizedBox(height: 3.0),
          Text(
            application.formattedAppliedAt,
            style: const TextStyle(fontSize: 12.0, color: Color(0xFF9E9E9E)),
          ),
          const SizedBox(height: 14.0),
          if (isPending)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44.0,
                    child: OutlinedButton(
                      onPressed: () =>
                          _handleDecision(application, approve: false),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF555555),
                        side: const BorderSide(color: Color(0xFFE0E0E0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                      child: const Text(
                        '거절',
                        style: TextStyle(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: SizedBox(
                    height: 44.0,
                    child: ElevatedButton(
                      onPressed: () =>
                          _handleDecision(application, approve: true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF8CC63F),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                      child: const Text(
                        '가입 승인',
                        style: TextStyle(
                          fontSize: 14.0,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            Container(
              width: double.infinity,
              height: 44.0,
              decoration: BoxDecoration(
                color: isRejected
                    ? const Color(0xFFCE8E8B)
                    : const Color(0xFFDDDDDD),
                borderRadius: BorderRadius.circular(10.0),
              ),
              alignment: Alignment.center,
              child: Text(
                isRejected ? '승인 거절' : '가입 승인',
                style: const TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildApplicationList(
    List<ClubApplicationModel> list, {
    required bool isPending,
    required String emptyMessage,
  }) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
      );
    }
    if (list.isEmpty) {
      return Center(
        child: Text(
          emptyMessage,
          style: const TextStyle(fontSize: 14.0, color: Color(0xFF9E9E9E)),
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF8CC63F),
      onRefresh: _loadApplications,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 28.0),
        itemCount: list.length,
        itemBuilder: (context, index) {
          return _buildApplicationCard(list[index], isPending: isPending);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingList = _pendingApplications;
    final processedList = _processedApplications;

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
          '가입 신청 관리',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46.0),
          child: Container(
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorColor: const Color(0xFF8CC63F),
              indicatorWeight: 2.5,
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: const Color(0xFF8CC63F),
              unselectedLabelColor: const Color(0xFF9E9E9E),
              labelStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
              tabs: [
                Tab(text: '승인 대기 (${pendingList.length})'),
                Tab(text: '처리 완료 (${processedList.length})'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildApplicationList(
            pendingList,
            isPending: true,
            emptyMessage: '승인 대기 중인 가입 신청이 없습니다.',
          ),
          _buildApplicationList(
            processedList,
            isPending: false,
            emptyMessage: '처리 완료된 가입 신청이 없습니다.',
          ),
        ],
      ),
    );
  }
}
