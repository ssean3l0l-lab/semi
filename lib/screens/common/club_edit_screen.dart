import 'package:flutter/material.dart';

import '../../config/app_role.dart';
import '../../models/club_models.dart';
import '../../services/club_repository.dart';

class ClubEditScreen extends StatefulWidget {
  final int clubId;
  final ClubModel? initialClub;
  final bool? isPresident;

  const ClubEditScreen({
    super.key,
    required this.clubId,
    this.initialClub,
    this.isPresident,
  });

  @override
  State<ClubEditScreen> createState() => _ClubEditScreenState();
}

class _ClubEditScreenState extends State<ClubEditScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  final List<TextEditingController> _activityControllers = [];
  final List<_FaqEditControllers> _faqControllers = [];

  ClubModel? _club;
  String _bannerImagePath = '';
  String _logoImagePath = '';
  bool _isRecruiting = true;

  // 정기 모임 선택 요소 (DB: meeting_time, location)
  String _selectedFrequency = '';
  Set<String> _selectedDays = {};
  String _selectedTime = '';
  String _selectedLocation = '';

  bool _isLoading = true;
  bool _isSaving = false;
  bool _showValidationErrors = false;

  bool get _effectiveIsPresident => widget.isPresident ?? AppRole.isPresident;

  static const List<String> _sampleBannerOptions = [
    'assets/images/helloworld.png',
    'assets/images/cube.png',
    'assets/images/oleum.png',
    'assets/images/pixel.png',
    'assets/images/orange.png',
    'assets/images/fullcourse.png',
    'assets/images/dforce.png',
    'assets/images/dokseosamdo.png',
    'assets/images/offframe.png',
    'assets/images/buddy.png',
    'assets/images/laon.png',
    'assets/images/aria.png',
  ];

  static const List<String> _sampleLogoOptions = [
    'assets/images/logo-helloworld.png',
    'assets/images/logo-cube.png',
    'assets/images/logo-oleum.png',
    'assets/images/logo-pixel.png',
    'assets/images/logo-orange.png',
    'assets/images/logo-fullcourse.png',
    'assets/images/logo-dforce.png',
    'assets/images/logo-dokseosamdo.png',
    'assets/images/logo-offframe.png',
    'assets/images/logo-buddy.png',
    'assets/images/logo-laon.png',
    'assets/images/logo-aria.png',
  ];

  static const List<String> _frequencyOptions = ['매주', '격주', '매월', '상시(협의)'];

  static const List<String> _dayOptions = ['월', '화', '수', '목', '금', '토', '일'];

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

    _nameController.addListener(_onFieldChanged);
    _descriptionController.addListener(_onFieldChanged);

    if (widget.initialClub != null) {
      _applyClubToForm(widget.initialClub!);
    }
    _loadClubDetail();
  }

  void _onFieldChanged() {
    if (_showValidationErrors && mounted) {
      setState(() {});
    }
  }

  Future<void> _loadClubDetail() async {
    final detail = await ClubRepository.instance.fetchClubDetail(widget.clubId);
    if (!mounted) return;
    setState(() {
      _applyClubToForm(detail);
      _isLoading = false;
    });
  }

  TextEditingController _createActivityController(String text) {
    final controller = TextEditingController(text: text);
    controller.addListener(_onFieldChanged);
    return controller;
  }

  void _parseMeetingFields(String meetingTime, String location) {
    final trimmedTime = meetingTime.trim();
    _selectedLocation = location.trim();

    if (trimmedTime.isEmpty) {
      _selectedFrequency = '';
      _selectedDays = {};
      _selectedTime = '';
      return;
    }

    if (trimmedTime.startsWith('격주')) {
      _selectedFrequency = '격주';
    } else if (trimmedTime.startsWith('매월')) {
      _selectedFrequency = '매월';
    } else if (trimmedTime.startsWith('상시')) {
      _selectedFrequency = '상시(협의)';
    } else {
      _selectedFrequency = '매주';
    }

    final timeMatch = RegExp(r'(\d{1,2}:\d{2})').firstMatch(trimmedTime);
    _selectedTime = timeMatch?.group(1) ?? '';

    final parsedDays = <String>{};
    for (final day in _dayOptions) {
      if (trimmedTime.contains(day)) {
        parsedDays.add(day);
      }
    }
    _selectedDays = parsedDays;
  }

  String _composeMeetingTime({
    required String frequency,
    required Set<String> days,
    required String time,
  }) {
    if (frequency.isEmpty) return '';
    if (frequency == '상시(협의)') return '상시(협의)';
    if (days.isEmpty || time.isEmpty) return '';

    final orderedDays = _dayOptions.where(days.contains).toList();
    final dayLabel = orderedDays.length == 1
        ? '${orderedDays.first}요일'
        : orderedDays.join('·');

    return '$frequency $dayLabel $time';
  }

  String _formatSelectedDaysLabel(Set<String> days) {
    if (days.isEmpty) return '요일 선택';
    final orderedDays = _dayOptions.where(days.contains).toList();
    if (orderedDays.length == 1) {
      return '${orderedDays.first}요일';
    }
    return '${orderedDays.join(', ')}요일';
  }

  String get _formattedMeetingTime => _composeMeetingTime(
    frequency: _selectedFrequency,
    days: _selectedDays,
    time: _selectedTime,
  );

  String get _formattedMeetingSummary {
    final timePart = _formattedMeetingTime;
    final locPart = _selectedLocation.trim();
    if (timePart.isEmpty || locPart.isEmpty) return '';
    return '$timePart ($locPart)';
  }

  bool get _isMeetingValid =>
      _formattedMeetingTime.isNotEmpty && _selectedLocation.trim().isNotEmpty;

  void _applyClubToForm(ClubModel club) {
    _club = club;
    _isRecruiting = club.isRecruiting;
    _bannerImagePath = club.bannerUrl.isNotEmpty
        ? club.bannerUrl
        : club.logoUrl;
    _logoImagePath = club.logoUrl;
    _nameController.text = club.clubName;
    _descriptionController.text = club.description;

    _parseMeetingFields(club.meetingTime, club.location);

    for (final c in _activityControllers) {
      c.removeListener(_onFieldChanged);
      c.dispose();
    }
    _activityControllers.clear();

    final activities = club.activities.isNotEmpty ? club.activities : [''];
    for (final act in activities) {
      _activityControllers.add(_createActivityController(act));
    }

    for (final faqCtrl in _faqControllers) {
      faqCtrl.dispose();
    }
    _faqControllers.clear();

    final initialFaqs = club.faqs.isNotEmpty
        ? club.faqs
        : const [ClubFaqModel(faqId: 0, question: '', answer: '')];
    for (final faq in initialFaqs) {
      _faqControllers.add(
        _FaqEditControllers(
          faqId: faq.faqId,
          question: faq.question,
          answer: faq.answer,
          onChanged: _onFieldChanged,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onFieldChanged);
    _descriptionController.removeListener(_onFieldChanged);
    _nameController.dispose();
    _descriptionController.dispose();
    for (final c in _activityControllers) {
      c.removeListener(_onFieldChanged);
      c.dispose();
    }
    for (final faqCtrl in _faqControllers) {
      faqCtrl.dispose();
    }
    super.dispose();
  }

  Widget _buildAssetOrNetworkImage(
    String path, {
    double? width,
    double? height,
    required Widget fallback,
  }) {
    if (path.startsWith('http')) {
      return Image.network(
        path,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return Image.asset(
      path,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  void _showBannerPickerSheet() {
    final List<String> options = List<String>.from(_sampleBannerOptions);
    if (_bannerImagePath.isNotEmpty && !options.contains(_bannerImagePath)) {
      options.insert(0, _bannerImagePath);
    }

    showModalBottomSheet(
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
                  '바탕 이미지 변경',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                const SizedBox(height: 14.0),
                SizedBox(
                  height: 84.0,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: options.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10.0),
                    itemBuilder: (context, index) {
                      final path = options[index];
                      final isSelected = _bannerImagePath == path;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _bannerImagePath = path;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: Container(
                          width: 120.0,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.0),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF8CC63F)
                                  : const Color(0xFFEEEEEE),
                              width: isSelected ? 2.5 : 1.0,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10.0),
                            child: _buildAssetOrNetworkImage(
                              path,
                              fallback: Container(
                                color: const Color(0xFF263238),
                                child: const Icon(
                                  Icons.image,
                                  color: Colors.white54,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLogoPickerSheet() {
    final List<String> options = List<String>.from(_sampleLogoOptions);
    if (_logoImagePath.isNotEmpty && !options.contains(_logoImagePath)) {
      options.insert(0, _logoImagePath);
    }

    showModalBottomSheet(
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
                  '프로필 로고 이미지 변경',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                const SizedBox(height: 14.0),
                SizedBox(
                  height: 76.0,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: options.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10.0),
                    itemBuilder: (context, index) {
                      final path = options[index];
                      final isSelected = _logoImagePath == path;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _logoImagePath = path;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: Container(
                          width: 76.0,
                          height: 76.0,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16.0),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF8CC63F)
                                  : const Color(0xFFEEEEEE),
                              width: isSelected ? 2.5 : 1.0,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13.5),
                            child: _buildAssetOrNetworkImage(
                              path,
                              fallback: Container(
                                color: const Color(0xFFF1F8E9),
                                child: const Icon(
                                  Icons.group,
                                  color: Color(0xFF8CC63F),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMeetingSelectorSheet() {
    String tempFreq = _selectedFrequency.isNotEmpty ? _selectedFrequency : '매주';
    final Set<String> tempDays = Set<String>.from(_selectedDays);
    String tempTime = _selectedTime.isNotEmpty ? _selectedTime : '18:00';
    final TextEditingController tempLocationController = TextEditingController(
      text: _selectedLocation,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final bool isFlexible = tempFreq == '상시(협의)';
            final String previewTime = _composeMeetingTime(
              frequency: tempFreq,
              days: tempDays,
              time: tempTime,
            );
            final String currentLocation = tempLocationController.text.trim();
            final bool canConfirm =
                previewTime.isNotEmpty && currentLocation.isNotEmpty;

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20.0,
                  14.0,
                  20.0,
                  MediaQuery.of(context).viewInsets.bottom + 20.0,
                ),
                child: SingleChildScrollView(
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
                        '정기 모임 설정',
                        style: TextStyle(
                          fontSize: 18.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                      const SizedBox(height: 18.0),
                      const Text(
                        '모임 일정',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF666666),
                        ),
                      ),
                      const SizedBox(height: 10.0),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Container(
                              height: 48.0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14.0),
                                border: Border.all(
                                  color: const Color(0xFFE0E0E0),
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: tempFreq,
                                  isExpanded: true,
                                  dropdownColor: Colors.white,
                                  icon: const Icon(
                                    Icons.arrow_drop_down,
                                    color: Color(0xFF555555),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14.0,
                                    color: Color(0xFF191919),
                                  ),
                                  items: _frequencyOptions
                                      .map(
                                        (freq) => DropdownMenuItem<String>(
                                          value: freq,
                                          child: Text(
                                            freq,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setModalState(() {
                                      tempFreq = value;
                                    });
                                  },
                                ),
                              ),
                            ),
                          ),
                          if (!isFlexible) ...[
                            const SizedBox(width: 8.0),
                            Expanded(
                              flex: 4,
                              child: Container(
                                height: 48.0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12.0,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14.0),
                                  border: Border.all(
                                    color: tempDays.isNotEmpty
                                        ? const Color(0xFF8CC63F)
                                        : const Color(0xFFE0E0E0),
                                  ),
                                ),
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _formatSelectedDaysLabel(tempDays),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.0,
                                    fontWeight: tempDays.isNotEmpty
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: tempDays.isNotEmpty
                                        ? const Color(0xFF191919)
                                        : const Color(0xFF9E9E9E),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8.0),
                            Expanded(
                              flex: 3,
                              child: GestureDetector(
                                onTap: () async {
                                  final parts = tempTime.split(':');
                                  final initialHour = parts.length == 2
                                      ? (int.tryParse(parts[0]) ?? 18)
                                      : 18;
                                  final initialMinute = parts.length == 2
                                      ? (int.tryParse(parts[1]) ?? 0)
                                      : 0;

                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(
                                      hour: initialHour,
                                      minute: initialMinute,
                                    ),
                                    builder: (context, child) {
                                      return Theme(
                                        data: Theme.of(context).copyWith(
                                          colorScheme: const ColorScheme.light(
                                            primary: Color(0xFF8CC63F),
                                            onPrimary: Colors.white,
                                            onSurface: Color(0xFF191919),
                                          ),
                                        ),
                                        child: child!,
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    final hh = picked.hour.toString().padLeft(
                                      2,
                                      '0',
                                    );
                                    final mm = picked.minute.toString().padLeft(
                                      2,
                                      '0',
                                    );
                                    setModalState(() {
                                      tempTime = '$hh:$mm';
                                    });
                                  }
                                },
                                child: Container(
                                  height: 48.0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14.0),
                                    border: Border.all(
                                      color: const Color(0xFFE0E0E0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        tempTime,
                                        style: const TextStyle(
                                          fontSize: 14.0,
                                          color: Color(0xFF191919),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.access_time,
                                        size: 18.0,
                                        color: Color(0xFF757575),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (!isFlexible) ...[
                        const SizedBox(height: 10.0),
                        Row(
                          children: _dayOptions.map((day) {
                            final selected = tempDays.contains(day);
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: day == _dayOptions.last ? 0.0 : 6.0,
                                ),
                                child: GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      if (selected) {
                                        tempDays.remove(day);
                                      } else {
                                        tempDays.add(day);
                                      }
                                    });
                                  },
                                  child: Container(
                                    height: 38.0,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFFF1F8E9)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(10.0),
                                      border: Border.all(
                                        color: selected
                                            ? const Color(0xFF8CC63F)
                                            : const Color(0xFFE5E7EB),
                                        width: selected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      day,
                                      style: TextStyle(
                                        fontSize: 13.0,
                                        fontWeight: selected
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        color: selected
                                            ? const Color(0xFF8CC63F)
                                            : const Color(0xFF555555),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 18.0),
                      const Text(
                        '모임 장소',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF666666),
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      TextField(
                        controller: tempLocationController,
                        onChanged: (_) => setModalState(() {}),
                        style: const TextStyle(
                          fontSize: 14.0,
                          color: Color(0xFF191919),
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: '예: 학관 302호',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFFBDBDBD),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14.0,
                            vertical: 14.0,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14.0),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0E0E0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14.0),
                            borderSide: const BorderSide(
                              color: Color(0xFF8CC63F),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20.0),
                      SizedBox(
                        width: double.infinity,
                        height: 48.0,
                        child: ElevatedButton(
                          onPressed: canConfirm
                              ? () {
                                  setState(() {
                                    _selectedFrequency = tempFreq;
                                    _selectedDays = isFlexible
                                        ? <String>{}
                                        : Set<String>.from(tempDays);
                                    _selectedTime = isFlexible ? '' : tempTime;
                                    _selectedLocation = currentLocation;
                                  });
                                  Navigator.pop(sheetContext);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8CC63F),
                            disabledBackgroundColor: const Color(0xFFE0E0E0),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.0),
                            ),
                          ),
                          child: Text(
                            '선택 완료',
                            style: TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.bold,
                              color: canConfirm
                                  ? Colors.white
                                  : const Color(0xFF9E9E9E),
                            ),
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
      },
    ).whenComplete(() {
      tempLocationController.dispose();
    });
  }

  bool _validateAllFields() {
    if (_bannerImagePath.trim().isEmpty) return false;
    if (_logoImagePath.trim().isEmpty) return false;
    if (_nameController.text.trim().isEmpty) return false;
    if (_descriptionController.text.trim().isEmpty) return false;
    if (_activityControllers.isEmpty ||
        _activityControllers.any((c) => c.text.trim().isEmpty)) {
      return false;
    }
    if (!_isMeetingValid) return false;
    if (_faqControllers.isEmpty) return false;
    for (final faqCtrl in _faqControllers) {
      if (faqCtrl.questionController.text.trim().isEmpty ||
          faqCtrl.answerController.text.trim().isEmpty) {
        return false;
      }
    }
    return true;
  }

  Future<void> _saveClubDetail() async {
    if (_isSaving || _club == null) return;

    if (!_validateAllFields()) {
      setState(() {
        _showValidationErrors = true;
      });
      return;
    }

    final clubName = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final activities = _activityControllers.map((c) => c.text.trim()).toList();
    final faqs = _faqControllers
        .map(
          (faqCtrl) => ClubFaqModel(
            faqId: faqCtrl.faqId,
            question: faqCtrl.questionController.text.trim(),
            answer: faqCtrl.answerController.text.trim(),
          ),
        )
        .toList();

    setState(() {
      _isSaving = true;
    });

    final updatedClub = _club!.copyWith(
      clubName: clubName,
      isRecruiting: _isRecruiting,
      description: description,
      logoUrl: _logoImagePath,
      bannerUrl: _bannerImagePath,
      meetingTime: _formattedMeetingTime,
      location: _selectedLocation.trim(),
      activities: activities,
      faqs: faqs,
    );

    final savedClub = await ClubRepository.instance.updateClubDetail(
      updatedClub,
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('동아리 상세 정보가 저장되었습니다.'),
        duration: Duration(seconds: 1),
      ),
    );
    Navigator.pop(context, savedClub);
  }

  // 상세 정보 화면과 동일한 레이아웃: 바탕 이미지(200px) + 좌측 하단 프로필 로고(68x68, 그림자만 유지)
  Widget _buildHeaderImages() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: _showBannerPickerSheet,
          child: SizedBox(
            width: double.infinity,
            height: 200.0,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildAssetOrNetworkImage(
                  _bannerImagePath,
                  width: double.infinity,
                  height: 200.0,
                  fallback: _buildFallbackCover(),
                ),
                Container(color: Colors.black.withValues(alpha: 0.25)),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white.withValues(alpha: 0.92),
                        size: 34.0,
                      ),
                      const SizedBox(height: 6.0),
                      Text(
                        '바탕 이미지 변경',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 20.0,
          bottom: -34.0,
          child: GestureDetector(
            onTap: _showLogoPickerSheet,
            child: Container(
              width: 68.0,
              height: 68.0,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10.0,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16.0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildAssetOrNetworkImage(
                      _logoImagePath,
                      width: 68.0,
                      height: 68.0,
                      fallback: Container(
                        color: const Color(0xFFF1F8E9),
                        child: const Center(
                          child: Icon(
                            Icons.group,
                            color: Color(0xFF8CC63F),
                            size: 28.0,
                          ),
                        ),
                      ),
                    ),
                    Container(color: Colors.black.withValues(alpha: 0.28)),
                    Center(
                      child: Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white.withValues(alpha: 0.95),
                        size: 22.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackCover() {
    return Container(
      width: double.infinity,
      height: 200.0,
      color: const Color(0xFF263238),
    );
  }

  OutlineInputBorder _buildBoxInputBorder({
    required Color color,
    double width = 1.0,
  }) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.0),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_club == null && _isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios,
              color: Color(0xFF191919),
              size: 20.0,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            '동아리 상세 정보',
            style: TextStyle(
              color: Color(0xFF191919),
              fontWeight: FontWeight.bold,
              fontSize: 18.0,
            ),
          ),
          centerTitle: false,
          titleSpacing: 0,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
        ),
      );
    }

    final bool isNameEmpty =
        _showValidationErrors && _nameController.text.trim().isEmpty;
    final bool isDescriptionEmpty =
        _showValidationErrors && _descriptionController.text.trim().isEmpty;
    final bool isMeetingInvalid = _showValidationErrors && !_isMeetingValid;
    final String meetingSummary = _formattedMeetingSummary;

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
          '동아리 상세 정보',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
          ),
        ),
        centerTitle: false,
        titleSpacing: 0,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveClubDetail,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18.0),
            ),
            child: Text(
              _isSaving ? '저장 중...' : '저장하기',
              style: const TextStyle(
                color: Color(0xFF191919),
                fontSize: 15.0,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 48.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderImages(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 46.0, 20.0, 0.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '동아리명',
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF757575),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF191919),
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '동아리명을 입력해 주세요',
                      hintStyle: const TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.normal,
                        color: Color(0xFFBDBDBD),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14.0,
                        vertical: 12.0,
                      ),
                      enabledBorder: _buildBoxInputBorder(
                        color: isNameEmpty
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFE5E7EB),
                        width: isNameEmpty ? 1.5 : 1.0,
                      ),
                      focusedBorder: _buildBoxInputBorder(
                        color: isNameEmpty
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF8CC63F),
                        width: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22.0),
                  // 부원 모집 상태 스위치
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14.0,
                      vertical: 8.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text(
                              '모집 상태',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF757575),
                              ),
                            ),
                            const SizedBox(width: 10.0),
                            Text(
                              _isRecruiting ? '모집 중' : '모집 완료',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: _isRecruiting
                                    ? const Color(0xFF8CC63F)
                                    : const Color(0xFF9E9E9E),
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: _isRecruiting,
                          activeThumbColor: Colors.white,
                          activeTrackColor: const Color(0xFF8CC63F),
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: const Color(0xFFE5E7EB),
                          onChanged: (value) {
                            setState(() {
                              _isRecruiting = value;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22.0),
                  const Text(
                    '동아리 소개',
                    style: TextStyle(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF757575),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  TextField(
                    controller: _descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(
                      fontSize: 14.0,
                      color: Color(0xFF191919),
                      height: 1.45,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '동아리 소개를 입력해 주세요',
                      hintStyle: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFFBDBDBD),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14.0,
                        vertical: 12.0,
                      ),
                      enabledBorder: _buildBoxInputBorder(
                        color: isDescriptionEmpty
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFE5E7EB),
                        width: isDescriptionEmpty ? 1.5 : 1.0,
                      ),
                      focusedBorder: _buildBoxInputBorder(
                        color: isDescriptionEmpty
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF8CC63F),
                        width: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26.0),
                  Container(
                    padding: const EdgeInsets.all(18.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(color: const Color(0xFFEEEEEE)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 10.0),
                              child: SizedBox(
                                width: 72.0,
                                child: Text(
                                  '활동 내용',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF757575),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ...List.generate(
                                    _activityControllers.length,
                                    (index) {
                                      final ctrl = _activityControllers[index];
                                      final isItemEmpty =
                                          _showValidationErrors &&
                                          ctrl.text.trim().isEmpty;

                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8.0,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10.0,
                                          vertical: 6.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            10.0,
                                          ),
                                          border: Border.all(
                                            color: isItemEmpty
                                                ? const Color(0xFFEF4444)
                                                : const Color(0xFFE5E7EB),
                                            width: isItemEmpty ? 1.5 : 1.0,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            const Text(
                                              '•  ',
                                              style: TextStyle(
                                                fontSize: 14.0,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF191919),
                                              ),
                                            ),
                                            Expanded(
                                              child: TextField(
                                                controller: ctrl,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  color: Color(0xFF191919),
                                                  height: 1.35,
                                                ),
                                                decoration:
                                                    const InputDecoration(
                                                      isDense: true,
                                                      hintText:
                                                          '활동 내용을 입력해 주세요',
                                                      hintStyle: TextStyle(
                                                        fontSize: 12.5,
                                                        color: Color(
                                                          0xFFBDBDBD,
                                                        ),
                                                      ),
                                                      contentPadding:
                                                          EdgeInsets.symmetric(
                                                            vertical: 4.0,
                                                          ),
                                                      border: InputBorder.none,
                                                    ),
                                              ),
                                            ),
                                            if (_activityControllers.length > 1)
                                              GestureDetector(
                                                onTap: () {
                                                  setState(() {
                                                    final removed =
                                                        _activityControllers
                                                            .removeAt(index);
                                                    removed.removeListener(
                                                      _onFieldChanged,
                                                    );
                                                    removed.dispose();
                                                  });
                                                },
                                                child: const Padding(
                                                  padding: EdgeInsets.only(
                                                    left: 4.0,
                                                  ),
                                                  child: Icon(
                                                    Icons.close,
                                                    size: 16.0,
                                                    color: Color(0xFFBDBDBD),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 2.0),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _activityControllers.add(
                                          _createActivityController(''),
                                        );
                                      });
                                    },
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.add,
                                          size: 15.0,
                                          color: Color(0xFF8CC63F),
                                        ),
                                        SizedBox(width: 4.0),
                                        Text(
                                          '활동 추가',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF8CC63F),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14.0),
                          child: Divider(height: 1.0, color: Color(0xFFEEEEEE)),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 72.0,
                              child: Text(
                                '정기 모임',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF757575),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: _showMeetingSelectorSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12.0,
                                    vertical: 11.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10.0),
                                    border: Border.all(
                                      color: isMeetingInvalid
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFFE5E7EB),
                                      width: isMeetingInvalid ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          meetingSummary.isNotEmpty
                                              ? meetingSummary
                                              : '정기 모임 일정 및 장소를 선택해 주세요',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: meetingSummary.isNotEmpty
                                                ? const Color(0xFF191919)
                                                : const Color(0xFFBDBDBD),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6.0),
                                      const Icon(
                                        Icons.keyboard_arrow_down,
                                        size: 18.0,
                                        color: Color(0xFF757575),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32.0),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '자주 묻는 질문',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _faqControllers.add(
                              _FaqEditControllers(
                                faqId: 0,
                                question: '',
                                answer: '',
                                onChanged: _onFieldChanged,
                              ),
                            );
                          });
                        },
                        child: const Row(
                          children: [
                            Icon(
                              Icons.add,
                              size: 17.0,
                              color: Color(0xFF8CC63F),
                            ),
                            SizedBox(width: 2.0),
                            Text(
                              '질문 추가',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8CC63F),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12.0),
                  if (_faqControllers.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 28.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFA),
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(
                          color: _showValidationErrors
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFEEEEEE),
                          width: _showValidationErrors ? 1.5 : 1.0,
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          '등록된 자주 묻는 질문이 없습니다.',
                          style: TextStyle(
                            fontSize: 13.0,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ),
                    )
                  else
                    Column(
                      children: List.generate(_faqControllers.length, (index) {
                        final faqItem = _faqControllers[index];
                        final isQEmpty =
                            _showValidationErrors &&
                            faqItem.questionController.text.trim().isEmpty;
                        final isAEmpty =
                            _showValidationErrors &&
                            faqItem.answerController.text.trim().isEmpty;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12.0),
                          padding: const EdgeInsets.all(16.0),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12.0),
                            border: Border.all(
                              color: (isQEmpty || isAEmpty)
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFEEEEEE),
                              width: (isQEmpty || isAEmpty) ? 1.5 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Q. ',
                                    style: TextStyle(
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF191919),
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: faqItem.questionController,
                                      style: const TextStyle(
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF191919),
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: '질문을 입력해 주세요',
                                        hintStyle: TextStyle(
                                          fontSize: 13.0,
                                          fontWeight: FontWeight.normal,
                                          color: Color(0xFFBDBDBD),
                                        ),
                                        contentPadding: EdgeInsets.symmetric(
                                          vertical: 4.0,
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                  if (_faqControllers.length > 1)
                                    GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          final removed = _faqControllers
                                              .removeAt(index);
                                          removed.dispose();
                                        });
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.only(left: 6.0),
                                        child: Icon(
                                          Icons.delete_outline,
                                          size: 19.0,
                                          color: Color(0xFF9E9E9E),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8.0),
                                child: Divider(
                                  height: 1.0,
                                  color: Color(0xFFF2F2F2),
                                ),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4.0),
                                    child: Text(
                                      'A. ',
                                      style: TextStyle(
                                        fontSize: 13.0,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF757575),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: faqItem.answerController,
                                      minLines: 1,
                                      maxLines: 4,
                                      style: const TextStyle(
                                        fontSize: 13.0,
                                        color: Color(0xFF555555),
                                        height: 1.5,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: '답변을 입력해 주세요',
                                        hintStyle: TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFFBDBDBD),
                                        ),
                                        contentPadding: EdgeInsets.symmetric(
                                          vertical: 4.0,
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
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

class _FaqEditControllers {
  final int faqId;
  final TextEditingController questionController;
  final TextEditingController answerController;
  final VoidCallback onChanged;

  _FaqEditControllers({
    required this.faqId,
    required String question,
    required String answer,
    required this.onChanged,
  }) : questionController = TextEditingController(text: question),
       answerController = TextEditingController(text: answer) {
    questionController.addListener(onChanged);
    answerController.addListener(onChanged);
  }

  void dispose() {
    questionController.removeListener(onChanged);
    answerController.removeListener(onChanged);
    questionController.dispose();
    answerController.dispose();
  }
}
