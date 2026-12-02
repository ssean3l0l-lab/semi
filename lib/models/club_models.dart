class ClubFaqModel {
  final int faqId;
  final String question;
  final String answer;

  const ClubFaqModel({
    required this.faqId,
    required this.question,
    required this.answer,
  });

  factory ClubFaqModel.fromJson(Map<String, dynamic> json) {
    return ClubFaqModel(
      faqId: json['faq_id'] as int? ?? 0,
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (faqId > 0) 'faq_id': faqId,
      'question': question,
      'answer': answer,
    };
  }

  ClubFaqModel copyWith({int? faqId, String? question, String? answer}) {
    return ClubFaqModel(
      faqId: faqId ?? this.faqId,
      question: question ?? this.question,
      answer: answer ?? this.answer,
    );
  }
}

class ClubModel {
  final int clubId;
  final String clubName;
  final String category;
  final bool isRecruiting;
  final DateTime? recruitDeadline;
  final String description;
  final String logoUrl;
  final String bannerUrl;
  final String meetingTime;
  final String location;
  final int memberCount;
  final List<String> activities;
  final List<ClubFaqModel> faqs;
  final List<String> newsImages;

  const ClubModel({
    required this.clubId,
    required this.clubName,
    required this.category,
    required this.isRecruiting,
    this.recruitDeadline,
    required this.description,
    required this.logoUrl,
    required this.bannerUrl,
    this.meetingTime = '',
    this.location = '',
    this.memberCount = 0,
    this.activities = const [],
    this.faqs = const [],
    this.newsImages = const [],
  });

  String get statusLabel => isRecruiting ? '모집중' : '모집완료';

  String get formattedDeadline {
    if (recruitDeadline == null) return '상시 모집';
    return '~ ${recruitDeadline!.month}월 ${recruitDeadline!.day}일';
  }

  factory ClubModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawRecruiting = json['is_recruiting'];
    final bool parsedRecruiting = rawRecruiting is bool
        ? rawRecruiting
        : (rawRecruiting == 1 || rawRecruiting?.toString() == 'true');

    final String? deadlineStr = json['recruit_deadline']?.toString();
    final DateTime? parsedDeadline = deadlineStr != null
        ? DateTime.tryParse(deadlineStr)
        : null;

    return ClubModel(
      clubId: json['club_id'] as int? ?? 0,
      clubName: json['club_name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      isRecruiting: parsedRecruiting,
      recruitDeadline: parsedDeadline,
      description: json['description']?.toString() ?? '',
      logoUrl: json['logo_url']?.toString() ?? '',
      bannerUrl: json['banner_url']?.toString() ?? '',
      meetingTime: json['meeting_time']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      memberCount: json['member_count'] as int? ?? 0,
      activities:
          (json['activities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      faqs:
          (json['faqs'] as List<dynamic>?)
              ?.map((e) => ClubFaqModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      newsImages:
          (json['news_images'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'club_id': clubId,
      'club_name': clubName,
      'category': category,
      'is_recruiting': isRecruiting,
      'description': description,
      'logo_url': logoUrl,
      'banner_url': bannerUrl,
      'meeting_time': meetingTime,
      'location': location,
      'activities': activities,
      'faqs': faqs.map((e) => e.toJson()).toList(),
    };
  }

  ClubModel copyWith({
    int? clubId,
    String? clubName,
    String? category,
    bool? isRecruiting,
    DateTime? recruitDeadline,
    String? description,
    String? logoUrl,
    String? bannerUrl,
    String? meetingTime,
    String? location,
    int? memberCount,
    List<String>? activities,
    List<ClubFaqModel>? faqs,
    List<String>? newsImages,
  }) {
    return ClubModel(
      clubId: clubId ?? this.clubId,
      clubName: clubName ?? this.clubName,
      category: category ?? this.category,
      isRecruiting: isRecruiting ?? this.isRecruiting,
      recruitDeadline: recruitDeadline ?? this.recruitDeadline,
      description: description ?? this.description,
      logoUrl: logoUrl ?? this.logoUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      meetingTime: meetingTime ?? this.meetingTime,
      location: location ?? this.location,
      memberCount: memberCount ?? this.memberCount,
      activities: activities ?? this.activities,
      faqs: faqs ?? this.faqs,
      newsImages: newsImages ?? this.newsImages,
    );
  }
}

class BoardPostPreviewModel {
  final int postId;
  final String title;
  final String timeAgo;

  const BoardPostPreviewModel({
    required this.postId,
    required this.title,
    required this.timeAgo,
  });

  factory BoardPostPreviewModel.fromJson(Map<String, dynamic> json) {
    return BoardPostPreviewModel(
      postId: json['post_id'] as int? ?? 0,
      title: json['title']?.toString() ?? '',
      timeAgo: json['time_ago']?.toString() ?? '',
    );
  }
}

class BoardSummaryModel {
  final int clubId;
  final String clubName;
  final String category;
  final int memberCount;
  final String logoUrl;
  final int newPostCount;
  final List<BoardPostPreviewModel> recentPosts;

  const BoardSummaryModel({
    required this.clubId,
    required this.clubName,
    required this.category,
    required this.memberCount,
    required this.logoUrl,
    required this.newPostCount,
    required this.recentPosts,
  });

  String get subtitle => '$category • 회원 $memberCount명';
  String get badgeText => newPostCount > 0 ? '+$newPostCount' : '';

  factory BoardSummaryModel.fromJson(Map<String, dynamic> json) {
    return BoardSummaryModel(
      clubId: json['club_id'] as int? ?? 0,
      clubName: json['club_name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      memberCount: json['member_count'] as int? ?? 0,
      logoUrl: json['logo_url']?.toString() ?? '',
      newPostCount: json['new_post_count'] as int? ?? 0,
      recentPosts:
          (json['recent_posts'] as List<dynamic>?)
              ?.map(
                (e) =>
                    BoardPostPreviewModel.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );
  }
}

enum JoinApplicationStatus {
  pending,
  approved,
  rejected;

  static JoinApplicationStatus fromString(String? raw) {
    switch (raw?.toUpperCase()) {
      case 'APPROVED':
        return JoinApplicationStatus.approved;
      case 'REJECTED':
        return JoinApplicationStatus.rejected;
      default:
        return JoinApplicationStatus.pending;
    }
  }

  String toApiValue() {
    switch (this) {
      case JoinApplicationStatus.pending:
        return 'PENDING';
      case JoinApplicationStatus.approved:
        return 'APPROVED';
      case JoinApplicationStatus.rejected:
        return 'REJECTED';
    }
  }
}

class ClubApplicationModel {
  final int applicationId;
  final int clubId;
  final int userId;
  final String studentId;
  final String applicantName;
  final String department;
  final String grade;
  final DateTime appliedAt;
  final JoinApplicationStatus status;
  final DateTime? processedAt;
  final String motive;
  final List<String> interests;
  final String tools;
  final String experience;
  final String preparation;

  const ClubApplicationModel({
    required this.applicationId,
    required this.clubId,
    required this.userId,
    required this.studentId,
    required this.applicantName,
    required this.department,
    required this.grade,
    required this.appliedAt,
    required this.status,
    this.processedAt,
    required this.motive,
    required this.interests,
    required this.tools,
    required this.experience,
    required this.preparation,
  });

  String get departmentAndGrade => '$department · $grade';

  String get departmentGradeAndStudentId => studentId.isNotEmpty
      ? '$department · $grade · $studentId'
      : '$department · $grade';

  String get formattedAppliedAt {
    final y = appliedAt.year.toString().padLeft(4, '0');
    final m = appliedAt.month.toString().padLeft(2, '0');
    final d = appliedAt.day.toString().padLeft(2, '0');
    final hh = appliedAt.hour.toString().padLeft(2, '0');
    final mm = appliedAt.minute.toString().padLeft(2, '0');
    return '$y.$m.$d $hh:$mm';
  }

  factory ClubApplicationModel.fromJson(Map<String, dynamic> json) {
    return ClubApplicationModel(
      applicationId: json['application_id'] as int? ?? 0,
      clubId: json['club_id'] as int? ?? 0,
      userId: json['user_id'] as int? ?? 0,
      studentId: json['student_id']?.toString() ?? '',
      applicantName: json['applicant_name']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      appliedAt:
          DateTime.tryParse(json['applied_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      status: JoinApplicationStatus.fromString(json['status']?.toString()),
      processedAt: json['processed_at'] != null
          ? DateTime.tryParse(json['processed_at'].toString())?.toLocal()
          : null,
      motive: json['motive']?.toString() ?? '',
      interests:
          (json['interests'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      tools: json['tools']?.toString() ?? '',
      experience: json['experience']?.toString() ?? '',
      preparation: json['preparation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toCreateJson() {
    return {
      'club_id': clubId,
      'user_id': userId,
      'student_id': studentId,
      'applicant_name': applicantName,
      'department': department,
      'grade': grade,
      'motive': motive,
      'interests': interests,
      'tools': tools,
      'experience': experience,
      'preparation': preparation,
    };
  }

  ClubApplicationModel copyWith({
    String? studentId,
    JoinApplicationStatus? status,
    DateTime? processedAt,
  }) {
    return ClubApplicationModel(
      applicationId: applicationId,
      clubId: clubId,
      userId: userId,
      studentId: studentId ?? this.studentId,
      applicantName: applicantName,
      department: department,
      grade: grade,
      appliedAt: appliedAt,
      status: status ?? this.status,
      processedAt: processedAt ?? this.processedAt,
      motive: motive,
      interests: interests,
      tools: tools,
      experience: experience,
      preparation: preparation,
    );
  }
}

class UserClubApplicationStatusModel {
  final int applicationId;
  final int clubId;
  final String clubName;
  final String category;
  final String logoUrl;
  final bool isActive;
  final String statusText;
  final List<String> steps;
  final int currentStep;
  final String noticeTitle;
  final String noticeDetail;
  final String result;
  final String appliedDate;

  const UserClubApplicationStatusModel({
    required this.applicationId,
    required this.clubId,
    required this.clubName,
    required this.category,
    required this.logoUrl,
    required this.isActive,
    this.statusText = '',
    this.steps = const [],
    this.currentStep = 0,
    this.noticeTitle = '',
    this.noticeDetail = '',
    this.result = '',
    this.appliedDate = '',
  });

  factory UserClubApplicationStatusModel.fromJson(Map<String, dynamic> json) {
    final bool active = json['is_active'] as bool? ?? true;
    return UserClubApplicationStatusModel(
      applicationId: json['application_id'] as int? ?? 0,
      clubId: json['club_id'] as int? ?? 0,
      clubName: json['club_name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      logoUrl: json['logo_url']?.toString() ?? '',
      isActive: active,
      statusText: json['status_text']?.toString() ?? '',
      steps:
          (json['steps'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      currentStep: json['current_step'] as int? ?? 0,
      noticeTitle: json['notice_title']?.toString() ?? '',
      noticeDetail: json['notice_detail']?.toString() ?? '',
      result: json['result']?.toString() ?? '',
      appliedDate: json['applied_date']?.toString() ?? '',
    );
  }

  UserClubApplicationStatusModel copyWith({
    String? clubName,
    String? category,
    String? logoUrl,
  }) {
    return UserClubApplicationStatusModel(
      applicationId: applicationId,
      clubId: clubId,
      clubName: clubName ?? this.clubName,
      category: category ?? this.category,
      logoUrl: logoUrl ?? this.logoUrl,
      isActive: isActive,
      statusText: statusText,
      steps: steps,
      currentStep: currentStep,
      noticeTitle: noticeTitle,
      noticeDetail: noticeDetail,
      result: result,
      appliedDate: appliedDate,
    );
  }
}
