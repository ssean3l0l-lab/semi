import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/ledger_models.dart';
import '../../services/ledger_repository.dart';
import '../../widgets/app_image.dart';
import 'club_ledger_write_screen.dart';

class ClubLedgerScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final bool? isPresident;

  const ClubLedgerScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.isPresident,
  });

  @override
  State<ClubLedgerScreen> createState() => _ClubLedgerScreenState();
}

class _ClubLedgerScreenState extends State<ClubLedgerScreen> {
  final TextEditingController _searchController = TextEditingController();

  /// 연도 목록: 올해부터 5년 전까지 + 지금 선택한 연도 (영수증이 오래된 경우에도 보이게)
  List<int> get _yearOptions {
    final thisYear = DateTime.now().year;
    final years = {for (var i = 0; i < 6; i++) thisYear - i, _selectedYear};
    return years.toList()..sort((a, b) => b.compareTo(a));
  }
  static final List<int> _monthOptions = List<int>.generate(12, (i) => i + 1);

  // 처음에는 이번 달 장부
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  bool _isLoading = true;
  bool _isListenerRegistered = false;
  List<ClubLedgerEntryModel> _entries = [];

  /// 보기 필터: null = 전체, income = 수입만, expense = 지출만
  LedgerEntryType? _typeFilter;

  List<ClubLedgerEntryModel> get _visibleEntries => _typeFilter == null
      ? _entries
      : _entries.where((e) => e.type == _typeFilter).toList();

  int _sumOf(LedgerEntryType type) => _entries
      .where((e) => e.type == type)
      .fold(0, (sum, e) => sum + e.amount);

  // ───────── 전체 / 수입 / 지출 탭 ─────────

  Widget _buildTypeFilterTabs() {
    Widget tab(String label, LedgerEntryType? type) {
      final selected = _typeFilter == type;
      final Color activeColor = switch (type) {
        LedgerEntryType.income => const Color(0xFF3B66F5),
        LedgerEntryType.expense => const Color(0xFFE05A5A),
        null => const Color(0xFF191919),
      };
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _typeFilter = type),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 36.0,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(8.0),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected ? activeColor : const Color(0xFF9E9E9E),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F1F3),
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Row(
        children: [
          tab('전체', null),
          tab('수입', LedgerEntryType.income),
          tab('지출', LedgerEntryType.expense),
        ],
      ),
    );
  }

  /// 이번 달 합계 (선택한 탭에 맞게)
  Widget _buildSummary() {
    final income = _sumOf(LedgerEntryType.income);
    final expense = _sumOf(LedgerEntryType.expense);
    String won(int v) => '${ClubLedgerEntryModel.formatNumberWithComma(v)}원';

    final List<Widget> parts = switch (_typeFilter) {
      LedgerEntryType.income => [
        const Text('수입 합계 ', style: TextStyle(color: Color(0xFF757575))),
        Text(
          '+ ${won(income)}',
          style: const TextStyle(
            color: Color(0xFF3B66F5),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
      LedgerEntryType.expense => [
        const Text('지출 합계 ', style: TextStyle(color: Color(0xFF757575))),
        Text(
          '- ${won(expense)}',
          style: const TextStyle(
            color: Color(0xFFE05A5A),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
      null => [
        const Text('수입 ', style: TextStyle(color: Color(0xFF757575))),
        Text(
          '+ ${won(income)}',
          style: const TextStyle(color: Color(0xFF3B66F5)),
        ),
        const Text('   지출 ', style: TextStyle(color: Color(0xFF757575))),
        Text(
          '- ${won(expense)}',
          style: const TextStyle(color: Color(0xFFE05A5A)),
        ),
        const Text('   잔액 ', style: TextStyle(color: Color(0xFF757575))),
        Text(
          won(income - expense),
          style: const TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 4.0),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 12.5),
        child: Wrap(children: parts),
      ),
    );
  }

  // ───────── 장부 상세 (증빙 영수증 보기) ─────────

  void _showEntryDetail(ClubLedgerEntryModel entry) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (sheetContext) {
        final amountColor = entry.isIncome
            ? const Color(0xFF3B66F5)
            : const Color(0xFFE05A5A);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20.0, 14.0, 20.0, 20.0),
              child: Column(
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
                  Text(
                    entry.title,
                    style: const TextStyle(
                      fontSize: 17.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  Text(
                    '${entry.type.label} · ${entry.formattedListDate}',
                    style: const TextStyle(
                      fontSize: 13.0,
                      color: Color(0xFF9E9E9E),
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  Text(
                    '${entry.formattedSignedAmount}원',
                    style: TextStyle(
                      fontSize: 22.0,
                      fontWeight: FontWeight.w800,
                      color: amountColor,
                    ),
                  ),
                  const SizedBox(height: 18.0),
                  const Text(
                    '증빙 영수증',
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF424242),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  if (entry.proofImg != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12.0),
                      child: InteractiveViewer(
                        maxScale: 4.0,
                        child: appImage(
                          entry.proofImg!,
                          width: double.infinity,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Container(
                            height: 120.0,
                            alignment: Alignment.center,
                            color: const Color(0xFFF5F5F5),
                            child: const Text('영수증 사진을 불러오지 못했어요.'),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24.0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7F8),
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      child: const Text(
                        '첨부된 영수증이 없어요.',
                        style: TextStyle(
                          fontSize: 13.0,
                          color: Color(0xFF9E9E9E),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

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

    LedgerRepository.instance.addListener(_onLedgerUpdated);
    _isListenerRegistered = true;
    _loadEntries();
  }

  @override
  void dispose() {
    if (_isListenerRegistered) {
      LedgerRepository.instance.removeListener(_onLedgerUpdated);
    }
    _searchController.dispose();
    super.dispose();
  }

  void _onLedgerUpdated() {
    if (!_effectiveIsPresident) return;
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    if (!_effectiveIsPresident) return;
    try {
      final result = await LedgerRepository.instance.fetchLedgerEntries(
        clubId: widget.clubId,
        year: _selectedYear,
        month: _selectedMonth,
        keyword: _searchController.text,
        isPresident: _effectiveIsPresident,
      );
      if (!mounted) return;
      setState(() {
        _entries = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('장부를 불러오지 못했어요: $e')));
    }
  }

  Future<void> _openWriteScreen() async {
    if (!_effectiveIsPresident) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('동아리 회장만 접근할 수 있는 화면입니다.')));
      return;
    }

    final created = await Navigator.push<ClubLedgerEntryModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ClubLedgerWriteScreen(
          clubId: widget.clubId,
          clubName: widget.clubName,
          isPresident: _effectiveIsPresident,
        ),
      ),
    );

    if (created != null && mounted) {
      final y = created.transactionDate.year;
      final m = created.transactionDate.month;
      final now = DateTime.now();
      setState(() {
        // 저장한 내역이 있는 달로 이동하고, 그 종류(수입/지출) 탭이 가려지지 않게 전체로
        _selectedYear = y;
        _selectedMonth = m;
        if (_typeFilter != null && _typeFilter != created.type) {
          _typeFilter = null;
        }
        _isLoading = true;
      });
      await _loadEntries();
      if (!mounted) return;
      if (y != now.year || m != now.month) {
        // 영수증 날짜가 이번 달이 아니면 어느 달에 저장됐는지 알려줌
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$y년 $m월 장부에 저장했어요. (거래 날짜 기준)'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Widget _buildFilterDropdown<T>({
    required T value,
    required List<T> items,
    required String Function(T) labelBuilder,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 34.0,
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          dropdownColor: Colors.white,
          icon: const Padding(
            padding: EdgeInsets.only(left: 6.0),
            child: Icon(
              Icons.keyboard_arrow_down,
              size: 18.0,
              color: Color(0xFF555555),
            ),
          ),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF191919),
          ),
          items: items
              .map(
                (item) => DropdownMenuItem<T>(
                  value: item,
                  child: Text(labelBuilder(item)),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectiveIsPresident) {
      return const Scaffold(backgroundColor: Colors.white);
    }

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
          '장부 관리',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: const Color(0xFFF2F2F2), height: 1.0),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFFFAFAFB),
            padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildFilterDropdown<int>(
                      value: _selectedYear,
                      items: _yearOptions,
                      labelBuilder: (y) => '$y',
                      onChanged: (newYear) {
                        if (newYear == null) return;
                        setState(() {
                          _selectedYear = newYear;
                          _isLoading = true;
                        });
                        _loadEntries();
                      },
                    ),
                    const SizedBox(width: 8.0),
                    _buildFilterDropdown<int>(
                      value: _selectedMonth,
                      items: _monthOptions,
                      labelBuilder: (m) => '$m월',
                      onChanged: (newMonth) {
                        if (newMonth == null) return;
                        setState(() {
                          _selectedMonth = newMonth;
                          _isLoading = true;
                        });
                        _loadEntries();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10.0),
                Container(
                  height: 40.0,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => _loadEntries(),
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF191919),
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '장부 내역 검색',
                      hintStyle: const TextStyle(
                        fontSize: 13.0,
                        color: Color(0xFFBDBDBD),
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20.0,
                        color: Color(0xFF9E9E9E),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 38.0,
                        minHeight: 38.0,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? GestureDetector(
                              onTap: () {
                                _searchController.clear();
                                _loadEntries();
                              },
                              child: const Icon(
                                Icons.close,
                                size: 17.0,
                                color: Color(0xFF9E9E9E),
                              ),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10.0,
                        horizontal: 12.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10.0),
                _buildTypeFilterTabs(),
              ],
            ),
          ),
          const Divider(height: 1.0, thickness: 1.0, color: Color(0xFFEEEEEE)),
          if (!_isLoading && _entries.isNotEmpty) _buildSummary(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : _visibleEntries.isEmpty
                ? Center(
                    child: Text(
                      switch (_typeFilter) {
                        LedgerEntryType.income => '이번 달 수입 내역이 없습니다.',
                        LedgerEntryType.expense => '이번 달 지출 내역이 없습니다.',
                        null => '등록된 장부 내역이 없습니다.',
                      },
                      style: TextStyle(
                        fontSize: 14.0,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: const Color(0xFF8CC63F),
                    onRefresh: _loadEntries,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 92.0),
                      itemCount: _visibleEntries.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1.0,
                        thickness: 1.0,
                        color: Color(0xFFF0F0F0),
                      ),
                      itemBuilder: (context, index) {
                        final entry = _visibleEntries[index];
                        final Color amountColor = entry.isIncome
                            ? const Color(0xFF3B66F5)
                            : const Color(0xFFE05A5A);

                        return InkWell(
                          onTap: () => _showEntryDetail(entry),
                          child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20.0,
                            vertical: 16.0,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF191919),
                                      ),
                                    ),
                                    const SizedBox(height: 5.0),
                                    Row(
                                      children: [
                                        Text(
                                          entry.formattedListDate,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFF9E9E9E),
                                          ),
                                        ),
                                        // 증빙 영수증이 있으면 표시 (눌러서 보기)
                                        if (entry.proofImg != null) ...[
                                          const SizedBox(width: 6.0),
                                          const Icon(
                                            Icons.receipt_long,
                                            size: 13.0,
                                            color: Color(0xFF8CC63F),
                                          ),
                                          const SizedBox(width: 2.0),
                                          const Text(
                                            '영수증',
                                            style: TextStyle(
                                              fontSize: 11.0,
                                              color: Color(0xFF8CC63F),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12.0),
                              Text(
                                entry.formattedSignedAmount,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: amountColor,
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
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openWriteScreen,
        backgroundColor: const Color(0xFF8CC63F),
        elevation: 4.0,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 28.0),
      ),
    );
  }
}
