import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/club_fee_models.dart';
import '../../services/club_fee_repository.dart';
import '../../utils/korean_search_utils.dart';

class ClubFeeManageScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final bool? isPresident;

  const ClubFeeManageScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.isPresident,
  });

  @override
  State<ClubFeeManageScreen> createState() => _ClubFeeManageScreenState();
}

class _ClubFeeManageScreenState extends State<ClubFeeManageScreen> {
  static const List<int> _yearOptions = [2025, 2026];
  static const List<int> _monthOptions = [
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
  ];

  // true: 납부 완료 탭, false: 미납 탭
  bool _showPaidTab = true;
  int _selectedYear = 2026;
  int _selectedMonth = 11;
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();

  List<ClubFeeRecordModel> _records = [];
  bool _isLoading = true;
  bool _isSubmitting = false;

  // 일괄 변경(꾹 누르고 드래그) 상태
  bool _isSelectionMode = false;
  final Set<int> _selectedFeeIds = {};
  final Map<int, GlobalKey> _itemKeys = {};
  int? _dragAnchorIndex;
  Set<int> _baseSelectedBeforeDrag = {};

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  int get _paidCount => _records.where((r) => r.isPaid).length;
  int get _unpaidCount => _records.where((r) => !r.isPaid).length;

  List<ClubFeeRecordModel> get _filteredRecords {
    final query = _searchQuery.trim();
    return _records.where((record) {
      if (record.isPaid != _showPaidTab) return false;
      if (query.isEmpty) return true;
      final nameMatched = KoreanSearchUtils.matches(record.memberName, query);
      final idMatched = record.studentId.contains(query);
      return nameMatched || idMatched;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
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
    _loadFeeRecords();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFeeRecords() async {
    setState(() {
      _isLoading = true;
      _exitSelectionModeInternal();
    });

    final data = await ClubFeeRepository.instance.fetchFeeRecords(
      clubId: widget.clubId,
      year: _selectedYear,
      month: _selectedMonth,
    );

    if (!mounted) return;
    setState(() {
      _records = data;
      _isLoading = false;
    });
  }

  void _exitSelectionModeInternal() {
    _isSelectionMode = false;
    _selectedFeeIds.clear();
    _dragAnchorIndex = null;
    _baseSelectedBeforeDrag.clear();
  }

  void _exitSelectionMode() {
    setState(() {
      _exitSelectionModeInternal();
    });
  }

  int? _hitTestItemIndex(
    Offset globalPosition,
    List<ClubFeeRecordModel> items,
  ) {
    for (int i = 0; i < items.length; i++) {
      final key = _itemKeys[items[i].feeId];
      final renderObj = key?.currentContext?.findRenderObject();
      if (renderObj is RenderBox && renderObj.hasSize) {
        final topLeft = renderObj.localToGlobal(Offset.zero);
        final bottom = topLeft.dy + renderObj.size.height;
        if (globalPosition.dy >= topLeft.dy && globalPosition.dy <= bottom) {
          return i;
        }
      }
    }
    return null;
  }

  void _handleLongPressStart(
    LongPressStartDetails details,
    List<ClubFeeRecordModel> items,
  ) {
    final hitIndex = _hitTestItemIndex(details.globalPosition, items);
    if (hitIndex == null) return;

    setState(() {
      _isSelectionMode = true;
      _dragAnchorIndex = hitIndex;
      _baseSelectedBeforeDrag = Set<int>.from(_selectedFeeIds);
      _selectedFeeIds.add(items[hitIndex].feeId);
    });
  }

  void _handleLongPressMoveUpdate(
    LongPressMoveUpdateDetails details,
    List<ClubFeeRecordModel> items,
  ) {
    if (!_isSelectionMode || _dragAnchorIndex == null) return;

    final currentIndex = _hitTestItemIndex(details.globalPosition, items);
    if (currentIndex == null) return;

    final start = math.min(_dragAnchorIndex!, currentIndex);
    final end = math.max(_dragAnchorIndex!, currentIndex);

    final nextSelection = Set<int>.from(_baseSelectedBeforeDrag);
    for (int i = start; i <= end; i++) {
      nextSelection.add(items[i].feeId);
    }

    if (nextSelection.length != _selectedFeeIds.length ||
        !nextSelection.containsAll(_selectedFeeIds)) {
      setState(() {
        _selectedFeeIds
          ..clear()
          ..addAll(nextSelection);
      });
    }
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    _dragAnchorIndex = null;
    _baseSelectedBeforeDrag.clear();
  }

  Future<void> _showStatusChangeConfirmDialog({
    required bool targetPaidStatus,
    required VoidCallback onConfirm,
  }) async {
    final targetLabel = targetPaidStatus ? '납부 완료' : '미납';

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 36.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.0),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 26.0, 20.0, 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "상태를 '$targetLabel'로 변경할까요?",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                const SizedBox(height: 22.0),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44.0,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFFF8F9FA),
                            foregroundColor: const Color(0xFF555555),
                            side: const BorderSide(color: Color(0xFFEEEEEE)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                          ),
                          child: const Text(
                            '취소',
                            style: TextStyle(
                              fontSize: 13.5,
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
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            onConfirm();
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF191919),
                            side: const BorderSide(color: Color(0xFFE0E0E0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                          ),
                          child: const Text(
                            '확인',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _executeSingleStatusChange(ClubFeeRecordModel record) async {
    if (_isSubmitting) return;
    final targetPaidStatus = !record.isPaid;

    await _showStatusChangeConfirmDialog(
      targetPaidStatus: targetPaidStatus,
      onConfirm: () async {
        setState(() {
          _isSubmitting = true;
        });

        final updated = await ClubFeeRepository.instance.updateSingleFeeStatus(
          clubId: widget.clubId,
          feeId: record.feeId,
          isPaid: targetPaidStatus,
        );

        if (!mounted) return;
        setState(() {
          final idx = _records.indexWhere((r) => r.feeId == updated.feeId);
          if (idx != -1) {
            _records[idx] = updated;
          }
          _isSubmitting = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${record.memberName} 부원의 상태가 '${targetPaidStatus ? '납부 완료' : '미납'}'로 변경되었습니다.",
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      },
    );
  }

  Future<void> _executeBatchStatusChange(bool targetPaidStatus) async {
    if (_isSubmitting || _selectedFeeIds.isEmpty) return;
    final targetIds = _selectedFeeIds.toList();

    await _showStatusChangeConfirmDialog(
      targetPaidStatus: targetPaidStatus,
      onConfirm: () async {
        setState(() {
          _isSubmitting = true;
        });

        final updatedList = await ClubFeeRepository.instance
            .updateBatchFeeStatus(
              clubId: widget.clubId,
              feeIds: targetIds,
              isPaid: targetPaidStatus,
            );

        if (!mounted) return;
        final updatedMap = {for (final item in updatedList) item.feeId: item};

        setState(() {
          for (int i = 0; i < _records.length; i++) {
            final replaced = updatedMap[_records[i].feeId];
            if (replaced != null) {
              _records[i] = replaced;
            }
          }
          _isSubmitting = false;
          _exitSelectionModeInternal();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${updatedList.length}명의 회비 상태가 '${targetPaidStatus ? '납부 완료' : '미납'}'로 변경되었습니다.",
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      },
    );
  }

  Future<void> _handleSendUnpaidReminder() async {
    if (_isSubmitting) return;
    if (_unpaidCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('미납 부원이 없습니다.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final sentCount = await ClubFeeRepository.instance.sendUnpaidReminder(
      clubId: widget.clubId,
      year: _selectedYear,
      month: _selectedMonth,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('미납 부원 $sentCount명에게 회비 납부 알림을 보냈습니다.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    return Container(
      height: 40.0,
      padding: const EdgeInsets.all(3.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_showPaidTab) return;
                setState(() {
                  _showPaidTab = true;
                  _exitSelectionModeInternal();
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _showPaidTab ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(8.0),
                  boxShadow: _showPaidTab
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4.0,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '납부 완료',
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: _showPaidTab
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: _showPaidTab
                        ? const Color(0xFF191919)
                        : const Color(0xFF9E9E9E),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (!_showPaidTab) return;
                setState(() {
                  _showPaidTab = false;
                  _exitSelectionModeInternal();
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: !_showPaidTab ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(8.0),
                  boxShadow: !_showPaidTab
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4.0,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '미납',
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: !_showPaidTab
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: !_showPaidTab
                        ? const Color(0xFF191919)
                        : const Color(0xFF9E9E9E),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYearMonthDropdowns() {
    return Row(
      children: [
        Container(
          height: 36.0,
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18.0),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _selectedYear,
              dropdownColor: Colors.white,
              icon: const Icon(
                Icons.keyboard_arrow_down,
                size: 18.0,
                color: Color(0xFF555555),
              ),
              style: const TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.w600,
                color: Color(0xFF191919),
              ),
              items: _yearOptions
                  .map(
                    (y) => DropdownMenuItem<int>(value: y, child: Text('$y')),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null || value == _selectedYear) return;
                setState(() {
                  _selectedYear = value;
                });
                _loadFeeRecords();
              },
            ),
          ),
        ),
        const SizedBox(width: 8.0),
        Container(
          height: 36.0,
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18.0),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _selectedMonth,
              dropdownColor: Colors.white,
              icon: const Icon(
                Icons.keyboard_arrow_down,
                size: 18.0,
                color: Color(0xFF555555),
              ),
              style: const TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.w600,
                color: Color(0xFF191919),
              ),
              items: _monthOptions
                  .map(
                    (m) => DropdownMenuItem<int>(value: m, child: Text('$m월')),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null || value == _selectedMonth) return;
                setState(() {
                  _selectedMonth = value;
                });
                _loadFeeRecords();
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 44.0,
      padding: const EdgeInsets.symmetric(horizontal: 14.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 20.0, color: Color(0xFF9E9E9E)),
          const SizedBox(width: 8.0),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                  if (_isSelectionMode) {
                    _exitSelectionModeInternal();
                  }
                });
              },
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF191919)),
              decoration: const InputDecoration(
                isDense: true,
                hintText: '이름 또는 학번으로 검색',
                hintStyle: TextStyle(fontSize: 13.0, color: Color(0xFFBDBDBD)),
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
              child: const Icon(
                Icons.cancel,
                size: 18.0,
                color: Color(0xFFBDBDBD),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMemberRow(ClubFeeRecordModel record) {
    final itemKey = _itemKeys.putIfAbsent(record.feeId, () => GlobalKey());
    final bool isSelected = _selectedFeeIds.contains(record.feeId);

    return GestureDetector(
      key: itemKey,
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_isSelectionMode) {
          setState(() {
            if (isSelected) {
              _selectedFeeIds.remove(record.feeId);
              if (_selectedFeeIds.isEmpty) {
                _isSelectionMode = false;
              }
            } else {
              _selectedFeeIds.add(record.feeId);
            }
          });
        } else {
          _executeSingleStatusChange(record);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
        decoration: BoxDecoration(
          color: (_isSelectionMode && isSelected)
              ? const Color(0xFFF1F3F5)
              : Colors.white,
          border: const Border(
            bottom: BorderSide(color: Color(0xFFF2F2F2), width: 1.0),
          ),
        ),
        child: Row(
          children: [
            if (_isSelectionMode) ...[
              Container(
                width: 20.0,
                height: 20.0,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF757575) : Colors.white,
                  borderRadius: BorderRadius.circular(5.0),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF757575)
                        : const Color(0xFFCBD5E1),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: isSelected
                    ? const Icon(Icons.check, size: 14.0, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 14.0),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.memberName,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  Text(
                    record.studentId,
                    style: const TextStyle(
                      fontSize: 12.0,
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 6.0,
              ),
              decoration: BoxDecoration(
                color: record.isPaid ? const Color(0xFF8CC63F) : Colors.white,
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(
                  color: record.isPaid
                      ? const Color(0xFF8CC63F)
                      : const Color(0xFFE0E0E0),
                ),
              ),
              child: Text(
                record.isPaid ? '납부 완료' : '미납',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: record.isPaid ? Colors.white : const Color(0xFF757575),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildBottomBar() {
    if (_isSelectionMode) {
      final hasSelection = _selectedFeeIds.isNotEmpty;
      return Container(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(
            top: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8.0,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48.0,
                child: ElevatedButton(
                  onPressed: hasSelection
                      ? () => _executeBatchStatusChange(true)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8CC63F),
                    disabledBackgroundColor: const Color(0xFFE0E0E0),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  child: const Text(
                    '납부 완료',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: SizedBox(
                height: 48.0,
                child: OutlinedButton(
                  onPressed: hasSelection
                      ? () => _executeBatchStatusChange(false)
                      : null,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF555555),
                    side: const BorderSide(color: Color(0xFFE0E0E0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  child: const Text(
                    '미납',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!_showPaidTab) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
        color: Colors.white,
        child: SizedBox(
          width: double.infinity,
          height: 48.0,
          child: ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _handleSendUnpaidReminder,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9AA8B6),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
              ),
            ),
            icon: const Icon(Icons.campaign_outlined, size: 20.0),
            label: const Text(
              '알림 보내기',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectiveIsPresident) {
      return const Scaffold(backgroundColor: Colors.white);
    }

    final visibleItems = _filteredRecords;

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
          onPressed: () {
            if (_isSelectionMode) {
              _exitSelectionMode();
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _isSelectionMode ? '회비 관리 (${_selectedFeeIds.length}명 선택)' : '회비 관리',
          style: const TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
        actions: [
          if (_isSelectionMode)
            TextButton(
              onPressed: _exitSelectionMode,
              child: const Text(
                '선택 해제',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF757575),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 0.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSegmentedTabs(),
                const SizedBox(height: 14.0),
                _buildYearMonthDropdowns(),
                const SizedBox(height: 12.0),
                _buildSearchBar(),
                const SizedBox(height: 10.0),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '완납 $_paidCount · 미납 $_unpaidCount',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                ),
                const SizedBox(height: 6.0),
              ],
            ),
          ),
          const Divider(height: 1.0, thickness: 1.0, color: Color(0xFFF2F2F2)),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : visibleItems.isEmpty
                ? Center(
                    child: Text(
                      _showPaidTab ? '납부 완료된 부원이 없습니다.' : '미납 부원이 없습니다.',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                  )
                : GestureDetector(
                    onLongPressStart: (details) =>
                        _handleLongPressStart(details, visibleItems),
                    onLongPressMoveUpdate: (details) =>
                        _handleLongPressMoveUpdate(details, visibleItems),
                    onLongPressEnd: _handleLongPressEnd,
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24.0),
                      itemCount: visibleItems.length,
                      itemBuilder: (context, index) {
                        return _buildMemberRow(visibleItems[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }
}
