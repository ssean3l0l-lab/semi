import 'package:flutter/material.dart';

import '../../config/apply_forms.dart';

import '../../models/club_models.dart';
import '../../services/club_repository.dart';
import '../../services/user_session.dart';
import 'club_apply_complete_screen.dart';
import '../../widgets/app_image.dart';

class ClubApplyScreen extends StatefulWidget {
  final int? clubId;
  final String clubName;
  final String clubLogo;
  final ClubApplicationModel? application;

  const ClubApplyScreen({
    super.key,
    this.clubId,
    required this.clubName,
    required this.clubLogo,
    this.application,
  });

  @override
  State<ClubApplyScreen> createState() => _ClubApplyScreenState();
}

class _ClubApplyScreenState extends State<ClubApplyScreen> {
  final TextEditingController _motiveController = TextEditingController();
  final TextEditingController _toolsController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _preparationController = TextEditingController();

  /// 이 동아리에 맞는 지원서 질문 (동아리 이름으로 고름)
  late final ApplyFormSpec _form = ApplyFormSpec.forClub(widget.clubName);

  /// 선택지 (예전 지원서에 지금 목록에 없는 답이 있으면 그것도 보여 줌)
  List<String> get _interestOptions => [
    ..._form.interestOptions,
    ..._selectedInterests.where((i) => !_form.interestOptions.contains(i)),
  ];
  final Set<String> _selectedInterests = {};

  bool _isFormValid = false;
  bool _isSubmitting = false;

  bool get _isReadOnly => widget.application != null;

  @override
  void initState() {
    super.initState();
    final app = widget.application;
    if (app != null) {
      _motiveController.text = app.motive;
      _selectedInterests.addAll(app.interests);
      _toolsController.text = app.tools;
      _experienceController.text = app.experience;
      _preparationController.text = app.preparation;
    } else {
      _motiveController.addListener(_validateForm);
      _toolsController.addListener(_validateForm);
      _experienceController.addListener(_validateForm);
      _preparationController.addListener(_validateForm);
    }
  }

  @override
  void dispose() {
    _motiveController.dispose();
    _toolsController.dispose();
    _experienceController.dispose();
    _preparationController.dispose();
    super.dispose();
  }

  void _validateForm() {
    setState(() {
      _isFormValid =
          _motiveController.text.trim().isNotEmpty &&
          _selectedInterests.isNotEmpty &&
          _toolsController.text.trim().isNotEmpty &&
          _experienceController.text.trim().isNotEmpty &&
          _preparationController.text.trim().isNotEmpty;
    });
  }

  Future<void> _submitApplication() async {
    if (!_isFormValid || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    // 지원할 동아리 번호 (넘겨받지 못했으면 이름으로 찾기 — 다른 동아리로 잘못 지원되지 않게)
    final clubId =
        widget.clubId ??
        ClubRepository.instance.findClubByName(widget.clubName)?.clubId;
    if (clubId == null) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('동아리 정보를 찾지 못했어요. 다시 시도해 주세요.')),
      );
      return;
    }

    final me = UserSession.currentUser;
    final newApplication = ClubApplicationModel(
      applicationId: 0,
      clubId: clubId,
      userId: me.userId,
      studentId: me.studentId,
      applicantName: me.name,
      department: me.department,
      grade: '',
      appliedAt: DateTime.now(),
      status: JoinApplicationStatus.pending,
      motive: _motiveController.text.trim(),
      interests: _selectedInterests.toList(),
      tools: _toolsController.text.trim(),
      experience: _experienceController.text.trim(),
      preparation: _preparationController.text.trim(),
    );

    try {
      await ClubRepository.instance.submitClubApplication(newApplication);
    } catch (e) {
      // 이미 가입했거나 모집 마감 등 서버가 거절한 경우
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ClubApplyCompleteScreen(clubName: widget.clubName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.application;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8.0),
              child: appImage(
                widget.clubLogo,
                width: 28.0,
                height: 28.0,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 28.0,
                  height: 28.0,
                  color: const Color(0xFF263238),
                ),
              ),
            ),
            const SizedBox(width: 8.0),
            Text(
              _isReadOnly ? '${widget.clubName} 지원서' : widget.clubName,
              style: const TextStyle(
                color: Color(0xFF191919),
                fontWeight: FontWeight.bold,
                fontSize: 18.0,
              ),
            ),
          ],
        ),
        centerTitle: false,
        titleSpacing: 0,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20.0,
              20.0,
              20.0,
              _isReadOnly ? 36.0 : 100.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (app != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 24.0),
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9F9),
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(color: const Color(0xFFEEEEEE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.applicantName,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                          ),
                        ),
                        const SizedBox(height: 6.0),
                        Text(
                          app.departmentAndGrade,
                          style: const TextStyle(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF555555),
                          ),
                        ),
                        if (app.studentId.isNotEmpty) ...[
                          const SizedBox(height: 3.0),
                          Text(
                            '학번 · ${app.studentId}',
                            style: const TextStyle(
                              fontSize: 13.0,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF555555),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4.0),
                        Text(
                          '지원일시 · ${app.formattedAppliedAt}',
                          style: const TextStyle(
                            fontSize: 12.0,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                _buildQuestionTitle('1. 지원 동기'),
                if (!_isReadOnly) ...[
                  const SizedBox(height: 4.0),
                  Text(
                    _form.motiveHint,
                    style: const TextStyle(fontSize: 12.0, color: Color(0xFF757575)),
                  ),
                ],
                const SizedBox(height: 8.0),
                _buildTextField(_motiveController, readOnly: _isReadOnly),
                const SizedBox(height: 24.0),
                _buildQuestionTitle('2. ${_form.interestTitle}'),
                const SizedBox(height: 8.0),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F7),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Column(
                    children: _interestOptions.map((option) {
                      return CheckboxListTile(
                        title: Text(
                          option,
                          style: const TextStyle(fontSize: 14.0),
                        ),
                        value: _selectedInterests.contains(option),
                        activeColor: const Color(0xFF8CC63F),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onChanged: _isReadOnly
                            ? null
                            : (bool? isChecked) {
                                setState(() {
                                  if (isChecked == true) {
                                    _selectedInterests.add(option);
                                  } else {
                                    _selectedInterests.remove(option);
                                  }
                                });
                                _validateForm();
                              },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 24.0),
                _buildQuestionTitle('3. ${_form.toolsTitle}'),
                if (!_isReadOnly) ...[
                  const SizedBox(height: 4.0),
                  Text(
                    _form.toolsHint,
                    style: const TextStyle(fontSize: 12.0, color: Color(0xFF757575)),
                  ),
                ],
                const SizedBox(height: 8.0),
                _buildTextField(
                  _toolsController,
                  maxLines: 3,
                  readOnly: _isReadOnly,
                ),
                const SizedBox(height: 24.0),
                _buildQuestionTitle('4. ${_form.experienceTitle}'),
                if (!_isReadOnly) ...[
                  const SizedBox(height: 4.0),
                  Text(
                    _form.experienceHint,
                    style: const TextStyle(fontSize: 12.0, color: Color(0xFF757575)),
                  ),
                ],
                const SizedBox(height: 8.0),
                _buildTextField(
                  _experienceController,
                  maxLines: 4,
                  readOnly: _isReadOnly,
                ),
                const SizedBox(height: 24.0),
                _buildQuestionTitle('5. ${_form.preparationTitle}'),
                if (!_isReadOnly) ...[
                  const SizedBox(height: 4.0),
                  Text(
                    _form.preparationHint,
                    style: const TextStyle(fontSize: 12.0, color: Color(0xFF757575)),
                  ),
                ],
                const SizedBox(height: 8.0),
                _buildTextField(
                  _preparationController,
                  maxLines: 4,
                  readOnly: _isReadOnly,
                ),
              ],
            ),
          ),
          if (!_isReadOnly)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(20.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52.0,
                  child: ElevatedButton(
                    onPressed: (_isFormValid && !_isSubmitting)
                        ? _submitApplication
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
                      '지원서 제출하기',
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: _isFormValid
                            ? Colors.white
                            : const Color(0xFF9E9E9E),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuestionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15.0,
        fontWeight: FontWeight.bold,
        color: Color(0xFF191919),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller, {
    int maxLines = 1,
    bool readOnly = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        readOnly: readOnly,
        style: const TextStyle(fontSize: 14.0, color: Color(0xFF191919)),
        decoration: const InputDecoration(
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(16.0),
        ),
      ),
    );
  }
}
