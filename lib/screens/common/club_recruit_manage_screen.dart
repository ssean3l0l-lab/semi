import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/club_repository.dart';

/// 모집 공고 한 건 (서버 re 테이블)
class _Recruitment {
  final int id;
  final DateTime? startDate;
  final DateTime? deadline;
  final bool isOpen;
  final int applicationCount;

  _Recruitment({
    required this.id,
    required this.startDate,
    required this.deadline,
    required this.isOpen,
    required this.applicationCount,
  });

  factory _Recruitment.fromJson(Map<String, dynamic> j) => _Recruitment(
    id: j['re_id'] as int? ?? 0,
    startDate: DateTime.tryParse(j['re_date']?.toString() ?? ''),
    deadline: DateTime.tryParse(j['deadline_date']?.toString() ?? ''),
    isOpen: j['status_code'] == 'OPEN',
    applicationCount: j['application_count'] as int? ?? 0,
  );
}

/// 회장) 모집 공고 관리 — 공고 등록(모집 시작일·마감일), 모집 마감, 지난 공고 보기
///
/// GET   /api/clubs/:clubId/recruitments
/// POST  /api/clubs/:clubId/recruitments            { reDate, deadlineDate? }
/// PATCH /api/clubs/:clubId/recruitments/:reId/close
class ClubRecruitManageScreen extends StatefulWidget {
  final int clubId;
  final String clubName;

  const ClubRecruitManageScreen({
    super.key,
    required this.clubId,
    required this.clubName,
  });

  @override
  State<ClubRecruitManageScreen> createState() =>
      _ClubRecruitManageScreenState();
}

class _ClubRecruitManageScreenState extends State<ClubRecruitManageScreen> {
  static const _green = Color(0xFF8CC63F);

  List<_Recruitment> _items = [];
  bool _loading = true;
  bool _busy = false;

  String get _base => '/api/clubs/${widget.clubId}/recruitments';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = asJsonList(await ApiClient.instance.get(_base))
          .map((e) => _Recruitment.fromJson(asJsonMap(e)))
          .toList();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('모집 공고를 불러오지 못했어요: ${e.message}');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _dot(DateTime? d) => d == null
      ? '-'
      : '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  /// 동아리 상세의 '모집중' 표시도 새로 받기
  Future<void> _refreshClub() async {
    try {
      await ClubRepository.instance.fetchClubDetail(widget.clubId);
    } catch (_) {}
  }

  Future<void> _create(DateTime start, DateTime? deadline) async {
    setState(() => _busy = true);
    try {
      await ApiClient.instance.post(
        _base,
        body: {
          'reDate': _ymd(start),
          if (deadline != null) 'deadlineDate': _ymd(deadline),
        },
      );
      await _load();
      await _refreshClub();
      _snack('모집 공고를 등록했어요. 이제 동아리가 "모집중"으로 보여요.');
    } on ApiException catch (e) {
      _snack(
        e.statusCode == 409
            ? '같은 시작일의 공고가 이미 있어요. 다른 날짜를 골라 주세요.'
            : '등록하지 못했어요: ${e.message}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close(_Recruitment r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('모집을 마감할까요?'),
        content: const Text('마감하면 더 이상 지원서를 받지 않아요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('마감', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.patch('$_base/${r.id}/close');
      await _load();
      await _refreshClub();
      _snack('모집을 마감했어요.');
    } on ApiException catch (e) {
      _snack('마감하지 못했어요: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 새 공고 등록 시트 (시작일 · 마감일)
  Future<void> _openCreateSheet() async {
    final today = DateTime.now();
    DateTime start = DateTime(today.year, today.month, today.day);
    DateTime? deadline = start.add(const Duration(days: 14));

    Future<DateTime?> pick(BuildContext ctx, DateTime initial, DateTime first) {
      return showDatePicker(
        context: ctx,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(today.year + 2, 12, 31),
      );
    }

    final hasOpen = _items.any((e) => e.isOpen);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '새 모집 공고',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (hasOpen) ...[
                  const SizedBox(height: 6),
                  const Text(
                    '등록하면 지금 모집 중인 공고는 자동으로 마감돼요.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E)),
                  ),
                ],
                const SizedBox(height: 20),
                _dateRow(
                  label: '모집 시작일',
                  value: _dot(start),
                  onTap: () async {
                    final d = await pick(ctx, start, DateTime(today.year - 1));
                    if (d == null) return;
                    setSheet(() {
                      start = d;
                      if (deadline != null && deadline!.isBefore(start)) {
                        deadline = start;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                _dateRow(
                  label: '마감일',
                  value: deadline == null ? '정하지 않음 (직접 마감)' : _dot(deadline),
                  onTap: () async {
                    final d = await pick(ctx, deadline ?? start, start);
                    if (d != null) setSheet(() => deadline = d);
                  },
                  onClear: deadline == null
                      ? null
                      : () => setSheet(() => deadline = null),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      _create(start, deadline);
                    },
                    child: const Text(
                      '등록하기',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateRow({
    required String label,
    required String value,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF757575)),
            ),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF191919),
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.close, size: 16, color: Color(0xFF9E9E9E)),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Color(0xFF9E9E9E),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(_Recruitment r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: r.isOpen ? _green : const Color(0xFFEEEEEE),
          width: r.isOpen ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: r.isOpen
                      ? _green.withValues(alpha: 0.15)
                      : const Color(0xFFF0F0F0),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  r.isOpen ? '모집중' : '마감',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: r.isOpen ? const Color(0xFF5E8E1F) : const Color(0xFF9E9E9E),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '지원 ${r.applicationCount}명',
                style: const TextStyle(fontSize: 13, color: Color(0xFF555555)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${_dot(r.startDate)} ~ ${r.deadline == null ? '마감일 없음' : _dot(r.deadline)}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF191919),
            ),
          ),
          if (r.isOpen) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _busy ? null : () => _close(r),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Color(0xFFFFCDD2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('모집 마감하기'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF191919), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '모집 공고 관리',
          style: TextStyle(
            color: Color(0xFF191919),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : RefreshIndicator(
              color: _green,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_busy) const LinearProgressIndicator(color: _green),
                  if (_items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: Text(
                          '아직 등록한 모집 공고가 없어요.\n아래 버튼으로 첫 공고를 올려 보세요.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: Color(0xFF9E9E9E), height: 1.5),
                        ),
                      ),
                    )
                  else
                    ..._items.map(_card),
                ],
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _busy ? null : _openCreateSheet,
              icon: const Icon(Icons.add),
              label: const Text(
                '새 모집 공고 등록',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
