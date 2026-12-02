import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/ledger_models.dart';
import '../../services/club_repository.dart';
import '../../services/ledger_repository.dart';
import '../../services/api_client.dart';
import '../../widgets/app_image.dart';

class ClubLedgerWriteScreen extends StatefulWidget {
  final int clubId;
  final String clubName;
  final int currentUserId;
  final bool? isPresident;

  const ClubLedgerWriteScreen({
    super.key,
    required this.clubId,
    required this.clubName,
    this.currentUserId = 1001,
    this.isPresident,
  });

  @override
  State<ClubLedgerWriteScreen> createState() => _ClubLedgerWriteScreenState();
}

class _ClubLedgerWriteScreenState extends State<ClubLedgerWriteScreen> {
  final TextEditingController _titleController = TextEditingController();

  LedgerEntryType _selectedType = LedgerEntryType.income;
  DateTime? _selectedDate;
  String _amountDigits = '';
  bool _isSaving = false;

  bool get _effectiveIsPresident =>
      widget.isPresident ??
      (ClubRepository.instance.isPresidentOf(widget.clubId) ||
          AppRole.isPresident);

  int get _parsedAmount => int.tryParse(_amountDigits) ?? 0;

  bool get _isFormValid =>
      _selectedDate != null &&
      _parsedAmount > 0 &&
      _titleController.text.trim().isNotEmpty;

  String get _formattedSelectedDate {
    if (_selectedDate == null) return '';
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final date = _selectedDate!;
    final weekday = weekdays[date.weekday - 1];
    final yy = (date.year % 100).toString().padLeft(2, '0');
    return '$yy/${date.month}/${date.day}($weekday)';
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

    _titleController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_onInputChanged);
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _openDatePickerDialog() async {
    if (!_effectiveIsPresident) return;
    FocusScope.of(context).unfocus();

    final DateTime baseDate = _selectedDate ?? DateTime.now();

    final picked = await showDialog<DateTime>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) =>
          _LedgerDatePickerDialog(initialDate: baseDate),
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _openAmountInputSheet() async {
    if (!_effectiveIsPresident) return;
    FocusScope.of(context).unfocus();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: Colors.black.withValues(alpha: 0.12),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (sheetContext) {
        return AmountInputBottomSheet(
          initialDigits: _amountDigits,
          onChanged: (updatedDigits) {
            if (!mounted) return;
            setState(() {
              _amountDigits = updatedDigits;
            });
          },
          onComplete: () => Navigator.pop(sheetContext),
        );
      },
    );
  }

  /// 지출 탭: 영수증 스캔하기 모달 열기
  /// 영수증 AI로 채웠을 때 서버에 저장된 영수증 사진 주소
  String? _proofImg;

  Future<void> _openReceiptScanSheet() async {
    if (!_effectiveIsPresident) return;
    FocusScope.of(context).unfocus();

    final result = await showModalBottomSheet<ReceiptScanResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (sheetContext) {
        return _ReceiptScanBottomSheet(
          clubId: widget.clubId,
          isPresident: _effectiveIsPresident,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime(
        result.transactionDate.year,
        result.transactionDate.month,
        result.transactionDate.day,
      );
      _amountDigits = result.amount > 0 ? result.amount.toString() : '';
      _titleController.text = result.title;
      _proofImg = result.proofImg; // 저장할 때 영수증 사진을 증빙으로 같이 저장
    });

    final d = result.transactionDate;
    final now = DateTime.now();
    final notThisMonth = d.year != now.year || d.month != now.month;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          notThisMonth
              ? '영수증 날짜(${d.year}.${d.month}.${d.day})로 입력했어요. 이번 달이 아니라서 ${d.year}년 ${d.month}월 장부에 저장돼요. 날짜가 다르면 바꿔 주세요.'
              : '영수증 분석 결과가 입력되었습니다. 내용을 확인한 후 저장해 주세요.',
        ),
        duration: Duration(seconds: notThisMonth ? 5 : 2),
      ),
    );
  }

  Future<void> _saveEntry() async {
    if (!_effectiveIsPresident || !_isFormValid || _isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final pickedDate = _selectedDate!;
      final entry = ClubLedgerEntryModel(
        ledgerId: 0,
        clubId: widget.clubId,
        createdByUserId: widget.currentUserId,
        type: _selectedType,
        transactionDate: DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
        ),
        amount: _parsedAmount,
        title: _titleController.text.trim(),
        createdAt: DateTime.now(),
      );

      final created = await LedgerRepository.instance.createLedgerEntry(
        entry,
        isPresident: _effectiveIsPresident,
        proofImg: _selectedType == LedgerEntryType.expense ? _proofImg : null,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('장부 내역이 저장되었습니다.'),
          duration: Duration(seconds: 1),
        ),
      );
      Navigator.pop(context, created);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('장부 내역 저장에 실패했습니다. 네트워크 상태를 확인한 후 다시 시도해 주세요.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildTypeTab(LedgerEntryType type) {
    final bool isSelected = _selectedType == type;
    final Color activeColor = type == LedgerEntryType.income
        ? const Color(0xFF4A72FF)
        : const Color(0xFFE05A5A);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedType = type;
          });
        },
        child: Container(
          height: 38.0,
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8.0),
            border: isSelected
                ? Border.all(color: activeColor, width: 1.2)
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            type.label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? activeColor : const Color(0xFF6B7280),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectiveIsPresident) {
      return const Scaffold(backgroundColor: Colors.white);
    }

    final bool isExpense = _selectedType == LedgerEntryType.expense;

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
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: Row(
                        children: [
                          _buildTypeTab(LedgerEntryType.income),
                          _buildTypeTab(LedgerEntryType.expense),
                        ],
                      ),
                    ),
                    if (isExpense) ...[
                      const SizedBox(height: 20.0),
                      SizedBox(
                        width: double.infinity,
                        height: 46.0,
                        child: ElevatedButton(
                          onPressed: _openReceiptScanSheet,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8CE0E8),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                          ),
                          child: const Text(
                            '영수증 스캔하기',
                            style: TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ),
                      // 영수증 AI로 채웠으면 증빙 영수증 사진 미리보기 (저장할 때 같이 저장됨)
                      if (_proofImg != null) ...[
                        const SizedBox(height: 12.0),
                        Container(
                          padding: const EdgeInsets.all(10.0),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F8E9),
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6.0),
                                child: appImage(
                                  _proofImg!,
                                  width: 44.0,
                                  height: 56.0,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.receipt_long,
                                    color: Color(0xFF8CC63F),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10.0),
                              const Expanded(
                                child: Text(
                                  '증빙 영수증이 첨부됐어요.\n저장하면 장부에 같이 저장돼요.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF4B5563),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: '첨부 빼기',
                                onPressed: () =>
                                    setState(() => _proofImg = null),
                                icon: const Icon(
                                  Icons.close,
                                  size: 18.0,
                                  color: Color(0xFF9E9E9E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 24.0),
                    ] else
                      const SizedBox(height: 36.0),
                    // 날짜 입력 행
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 54.0,
                          child: Text(
                            '날짜',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF555555),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: _openDatePickerDialog,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              height: 41.0,
                              alignment: Alignment.centerLeft,
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFD9D9D9),
                                    width: 1.0,
                                  ),
                                ),
                              ),
                              child: Text(
                                _selectedDate == null
                                    ? '날짜를 선택해 주세요'
                                    : _formattedSelectedDate,
                                style: TextStyle(
                                  fontSize: _selectedDate == null ? 14.0 : 15.0,
                                  color: _selectedDate == null
                                      ? const Color(0xFFBDBDBD)
                                      : const Color(0xFF555555),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22.0),
                    // 금액 입력 행 (탭 시 하단 금액 입력 시트 오픈)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 54.0,
                          child: Text(
                            '금액',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF555555),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: _openAmountInputSheet,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              height: 41.0,
                              alignment: Alignment.centerLeft,
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFD9D9D9),
                                    width: 1.0,
                                  ),
                                ),
                              ),
                              child: Text(
                                _amountDigits.isEmpty
                                    ? '금액을 입력해 주세요'
                                    : '${ClubLedgerEntryModel.formatNumberWithComma(_parsedAmount)}원',
                                style: TextStyle(
                                  fontSize: _amountDigits.isEmpty ? 14.0 : 15.0,
                                  color: _amountDigits.isEmpty
                                      ? const Color(0xFFBDBDBD)
                                      : const Color(0xFF555555),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22.0),
                    // 내용 입력 행
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 54.0,
                          child: Text(
                            '내용',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF555555),
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _titleController,
                            style: const TextStyle(
                              fontSize: 15.0,
                              color: Color(0xFF191919),
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '내용을 입력해 주세요',
                              hintStyle: TextStyle(
                                fontSize: 14.0,
                                color: Color(0xFFBDBDBD),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 10.0,
                              ),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFFD9D9D9),
                                  width: 1.0,
                                ),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFF8CC63F),
                                  width: 1.5,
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
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 20.0),
              child: SizedBox(
                width: double.infinity,
                height: 50.0,
                child: ElevatedButton(
                  onPressed: (_isFormValid && !_isSaving) ? _saveEntry : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8CC63F),
                    disabledBackgroundColor: const Color(0xFFE0E0E0),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  child: Text(
                    _isSaving ? '저장 중...' : '저장하기',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: _isFormValid
                          ? Colors.white
                          : const Color(0xFF9E9E9E),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 영수증 스캔 바텀시트 (카메라/갤러리 권한 및 AI 분석 연동)
class _ReceiptScanBottomSheet extends StatefulWidget {
  final int clubId;
  final bool isPresident;

  const _ReceiptScanBottomSheet({
    required this.clubId,
    required this.isPresident,
  });

  @override
  State<_ReceiptScanBottomSheet> createState() =>
      _ReceiptScanBottomSheetState();
}

class _ReceiptScanBottomSheetState extends State<_ReceiptScanBottomSheet> {
  static const Color _scanCyanColor = Color(0xFF8CE0E8);

  PickedReceiptImage? _pickedReceipt;
  bool _isPicking = false;
  bool _isAnalyzing = false;
  String? _statusMessage;

  Future<void> _handleSelectSource(ReceiptImageSource source) async {
    if (_isPicking || _isAnalyzing) return;

    setState(() {
      _isPicking = true;
      _statusMessage = null;
    });

    try {
      final picked = await LedgerRepository.instance.pickReceiptImage(
        source: source,
        isPresident: widget.isPresident,
      );

      if (!mounted) return;
      setState(() {
        _isPicking = false;
        if (picked != null) {
          _pickedReceipt = picked;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPicking = false;
        _statusMessage = source == ReceiptImageSource.camera
            ? '카메라 권한이 필요합니다. 기기 설정에서 카메라 접근을 허용해 주세요.'
            : '사진첩 접근 권한이 필요합니다. 기기 설정에서 사진 접근을 허용해 주세요.';
      });
    }
  }

  Future<void> _handleAnalyzeReceipt() async {
    final image = _pickedReceipt;
    if (image == null || _isAnalyzing) return;

    setState(() {
      _isAnalyzing = true;
      _statusMessage = null;
    });

    try {
      final result = await LedgerRepository.instance.analyzeReceiptImage(
        clubId: widget.clubId,
        image: image,
        isPresident: widget.isPresident,
      );

      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      // 서버(Gemini)가 알려준 이유를 그대로 보여줌 (예: 영수증을 알아볼 수 없어요)
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _statusMessage = '영수증 분석에 실패했습니다. 영수증이 선명하게 보이도록 다시 시도해 주세요.';
      });
    }
  }

  Widget _buildReceiptPreviewBox(PickedReceiptImage receipt) {
    return Container(
      width: 216.0,
      height: 292.0,
      padding: const EdgeInsets.symmetric(horizontal: 34.0, vertical: 14.0),
      color: const Color(0xFFBDBDBD),
      child: receipt.bytes != null
          ? Image.memory(receipt.bytes!, fit: BoxFit.contain)
          : Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 12.0,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '영 수 증',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  SizedBox(height: 6.0),
                  Divider(height: 1.0, color: Color(0xFFCCCCCC)),
                  SizedBox(height: 6.0),
                  Text(
                    '거래일시: 2026-12-15 14:31',
                    style: TextStyle(fontSize: 8.5, color: Color(0xFF444444)),
                  ),
                  SizedBox(height: 4.0),
                  Text(
                    '품목: 동아리 간식 및 소모품',
                    style: TextStyle(fontSize: 8.5, color: Color(0xFF444444)),
                  ),
                  Spacer(),
                  Divider(height: 1.0, color: Color(0xFFCCCCCC)),
                  SizedBox(height: 6.0),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '합계 금액',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                      Text(
                        '8,550원',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildCyanActionButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: SizedBox(
        height: 46.0,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: _scanCyanColor,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10.0),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final hasReceipt = _pickedReceipt != null;

    return Container(
      height: screenHeight * 0.88,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // 상단 헤더: 영수증 스캔 + 우측 원형 X 버튼
            Padding(
              padding: const EdgeInsets.fromLTRB(22.0, 22.0, 20.0, 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '영수증 스캔',
                    style: TextStyle(
                      fontSize: 18.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  GestureDetector(
                    onTap: _isAnalyzing
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Container(
                      width: 28.0,
                      height: 28.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF191919),
                          width: 1.8,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.close,
                        size: 16.0,
                        color: Color(0xFF191919),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_statusMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 10.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3F3),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: const Color(0xFFFFCDD2)),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFD32F2F),
                      height: 1.35,
                    ),
                  ),
                ),
              ),

            // 중앙 콘텐츠 영역
            Expanded(
              child: Center(
                child: !hasReceipt
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.camera_alt_outlined,
                            size: 46.0,
                            color: Color(0xFF757575),
                          ),
                          const SizedBox(height: 14.0),
                          const Text(
                            '영수증 이미지를 촬영하거나 선택하세요',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF757575),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildReceiptPreviewBox(_pickedReceipt!),
                          const SizedBox(height: 18.0),
                          if (_isAnalyzing)
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 15.0,
                                  height: 15.0,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.0,
                                    color: _scanCyanColor,
                                  ),
                                ),
                                SizedBox(width: 8.0),
                                Text(
                                  '영수증 분석 중...',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: Color(0xFF757575),
                                  ),
                                ),
                              ],
                            )
                          else
                            const Text(
                              '영수증이 선명하게 보이나요? 그렇다면 분석 버튼을\n눌러주세요.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: Color(0xFF757575),
                              ),
                            ),
                        ],
                      ),
              ),
            ),

            // 하단 액션 버튼 영역
            Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 24.0),
              child: !hasReceipt
                  ? Row(
                      children: [
                        _buildCyanActionButton(
                          label: '카메라',
                          onPressed: () =>
                              _handleSelectSource(ReceiptImageSource.camera),
                        ),
                        const SizedBox(width: 12.0),
                        _buildCyanActionButton(
                          label: '갤러리',
                          onPressed: () =>
                              _handleSelectSource(ReceiptImageSource.gallery),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        _buildCyanActionButton(
                          label: '다시 촬영',
                          onPressed: () {
                            if (_isAnalyzing) return;
                            _handleSelectSource(ReceiptImageSource.camera);
                          },
                        ),
                        const SizedBox(width: 12.0),
                        _buildCyanActionButton(
                          label: '분석하기',
                          onPressed: () {
                            if (_isAnalyzing) return;
                            _handleAnalyzeReceipt();
                          },
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 금액 입력 커스텀 시트
class AmountInputBottomSheet extends StatefulWidget {
  final String initialDigits;
  final ValueChanged<String> onChanged;
  final VoidCallback onComplete;
  final int maxDigits;

  const AmountInputBottomSheet({
    super.key,
    required this.initialDigits,
    required this.onChanged,
    required this.onComplete,
    this.maxDigits = 10,
  });

  @override
  State<AmountInputBottomSheet> createState() => _AmountInputBottomSheetState();
}

class _AmountInputBottomSheetState extends State<AmountInputBottomSheet> {
  late String _digits;

  static const List<List<String>> _keypadRows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['00', '0', 'BACKSPACE'],
  ];

  @override
  void initState() {
    super.initState();
    _digits = widget.initialDigits;
  }

  void _handleKeyTap(String key) {
    String next = _digits;

    if (key == 'BACKSPACE') {
      if (next.isNotEmpty) {
        next = next.substring(0, next.length - 1);
      }
    } else if (key == '0' || key == '00') {
      if (next.isEmpty) return;
      if (next.length + key.length <= widget.maxDigits) {
        next = '$next$key';
      }
    } else {
      if (next.length < widget.maxDigits) {
        next = '$next$key';
      }
    }

    if (next != _digits) {
      setState(() {
        _digits = next;
      });
      widget.onChanged(_digits);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 상단 연두색 완료 바
          Material(
            color: const Color(0xFF8CC63F),
            child: InkWell(
              onTap: widget.onComplete,
              child: Container(
                width: double.infinity,
                height: 50.0,
                alignment: Alignment.center,
                child: const Text(
                  '완료',
                  style: TextStyle(
                    fontSize: 16.0,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          // 숫자 키패드 영역
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _keypadRows.map((row) {
                return Row(
                  children: row.map((key) {
                    final bool isBackspace = key == 'BACKSPACE';
                    return Expanded(
                      child: Material(
                        color: Colors.white,
                        child: InkWell(
                          onTap: () => _handleKeyTap(key),
                          child: SizedBox(
                            height: 60.0,
                            child: Center(
                              child: isBackspace
                                  ? const Icon(
                                      Icons.arrow_back,
                                      size: 24.0,
                                      color: Color(0xFF222222),
                                    )
                                  : Text(
                                      key,
                                      style: const TextStyle(
                                        fontSize: 25.0,
                                        fontWeight: FontWeight.w400,
                                        color: Color(0xFF222222),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerDatePickerDialog extends StatefulWidget {
  final DateTime initialDate;

  const _LedgerDatePickerDialog({required this.initialDate});

  @override
  State<_LedgerDatePickerDialog> createState() =>
      _LedgerDatePickerDialogState();
}

class _LedgerDatePickerDialogState extends State<_LedgerDatePickerDialog> {
  static const Color _headerTealColor = Color(0xFF4B8B78);
  static const List<String> _weekdayLabels = [
    '일',
    '월',
    '화',
    '수',
    '목',
    '금',
    '토',
  ];

  late DateTime _selectedDate;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
    _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
  }

  String get _selectedWeekdayKorean {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return weekdays[_selectedDate.weekday - 1];
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final int daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    final int firstWeekdayOffset = _displayedMonth.weekday % 7;
    final int totalCells = firstWeekdayOffset + daysInMonth;
    final int rowCount = (totalCells / 7).ceil();

    return Dialog(
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            color: _headerTealColor,
            padding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 22.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_selectedDate.year}년',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6.0),
                Text(
                  '${_selectedDate.month}월 ${_selectedDate.day}일 ($_selectedWeekdayKorean)',
                  style: const TextStyle(
                    fontSize: 27.0,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(
                    Icons.chevron_left,
                    size: 22.0,
                    color: Color(0xFF191919),
                  ),
                ),
                Text(
                  '${_displayedMonth.year}년 ${_displayedMonth.month}월',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                IconButton(
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(
                    Icons.chevron_right,
                    size: 22.0,
                    color: Color(0xFF191919),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18.0),
            child: Row(
              children: _weekdayLabels
                  .map(
                    (label) => Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF757575),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8.0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18.0),
            child: Column(
              children: List.generate(rowCount, (rowIndex) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Row(
                    children: List.generate(7, (colIndex) {
                      final int cellIndex = rowIndex * 7 + colIndex;
                      final int dayNumber = cellIndex - firstWeekdayOffset + 1;

                      if (dayNumber < 1 || dayNumber > daysInMonth) {
                        return const Expanded(child: SizedBox(height: 38.0));
                      }

                      final bool isSelected =
                          _selectedDate.year == _displayedMonth.year &&
                          _selectedDate.month == _displayedMonth.month &&
                          _selectedDate.day == dayNumber;

                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedDate = DateTime(
                                _displayedMonth.year,
                                _displayedMonth.month,
                                dayNumber,
                              );
                            });
                          },
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            height: 38.0,
                            child: Center(
                              child: Container(
                                width: 34.0,
                                height: 34.0,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? _headerTealColor
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$dayNumber',
                                  style: TextStyle(
                                    fontSize: 13.0,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? Colors.white
                                        : const Color(0xFF191919),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 20.0, 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    '취소',
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: _headerTealColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8.0),
                TextButton(
                  onPressed: () => Navigator.pop(context, _selectedDate),
                  child: const Text(
                    '확인',
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.bold,
                      color: _headerTealColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
