import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/ledger_models.dart';
import '../../services/ledger_repository.dart';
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

  static const List<int> _yearOptions = [2026, 2025, 2024];
  static final List<int> _monthOptions = List<int>.generate(12, (i) => i + 1);

  int _selectedYear = 2026;
  int _selectedMonth = 12;
  bool _isLoading = true;
  bool _isListenerRegistered = false;
  List<ClubLedgerEntryModel> _entries = [];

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
      setState(() {
        _selectedYear = created.transactionDate.year;
        _selectedMonth = created.transactionDate.month;
      });
      await _loadEntries();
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
              ],
            ),
          ),
          const Divider(height: 1.0, thickness: 1.0, color: Color(0xFFEEEEEE)),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
                  )
                : _entries.isEmpty
                ? const Center(
                    child: Text(
                      '등록된 장부 내역이 없습니다.',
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
                      itemCount: _entries.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1.0,
                        thickness: 1.0,
                        color: Color(0xFFF0F0F0),
                      ),
                      itemBuilder: (context, index) {
                        final entry = _entries[index];
                        final Color amountColor = entry.isIncome
                            ? const Color(0xFF3B66F5)
                            : const Color(0xFFE05A5A);

                        return Padding(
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
                                    Text(
                                      entry.formattedListDate,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF9E9E9E),
                                      ),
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
