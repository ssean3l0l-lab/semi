enum BoardAttachmentType { image, file }

enum BoardNoticeType {
  none,
  pinned, // 필독 공지 (동아리 내 최대 2개)
  board, // 게시판 공지 (제한 없음)
}

class BoardAttachmentModel {
  final int? attachmentId;
  final String fileName;
  final String fileUrl;
  final int fileSizeBytes;
  final String mimeType;
  final BoardAttachmentType type;

  const BoardAttachmentModel({
    this.attachmentId,
    required this.fileName,
    required this.fileUrl,
    required this.fileSizeBytes,
    required this.mimeType,
    required this.type,
  });

  String get formattedSize {
    if (fileSizeBytes < 1024) {
      return '${fileSizeBytes}B';
    } else if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }

  String get fileExtension {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == fileName.length - 1) {
      return 'FILE';
    }
    return fileName.substring(dotIndex + 1).toUpperCase();
  }

  factory BoardAttachmentModel.fromJson(Map<String, dynamic> json) {
    final String rawType = json['type']?.toString() ?? 'file';
    return BoardAttachmentModel(
      attachmentId: json['attachmentId'] as int?,
      fileName: json['fileName']?.toString() ?? '',
      fileUrl: json['fileUrl']?.toString() ?? '',
      fileSizeBytes: json['fileSizeBytes'] as int? ?? 0,
      mimeType: json['mimeType']?.toString() ?? 'application/octet-stream',
      type: rawType == 'image'
          ? BoardAttachmentType.image
          : BoardAttachmentType.file,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (attachmentId != null) 'attachmentId': attachmentId,
      'fileName': fileName,
      'fileUrl': fileUrl,
      'fileSizeBytes': fileSizeBytes,
      'mimeType': mimeType,
      'type': type == BoardAttachmentType.image ? 'image' : 'file',
    };
  }
}

class BoardCommentModel {
  final int commentId;
  final int postId;
  final int? parentCommentId;
  final String authorName;

  /// 댓글 작성자 번호 (프로필 보기용). 익명·삭제 댓글이면 null
  final int? authorId;
  final bool isAnonymous;
  final bool isPostAuthor;
  final String content;
  final DateTime createdAt;
  final int likeCount;
  final bool isLiked;
  final bool isDeleted;

  const BoardCommentModel({
    required this.commentId,
    required this.postId,
    this.parentCommentId,
    required this.authorName,
    this.authorId,
    this.isAnonymous = false,
    this.isPostAuthor = false,
    required this.content,
    required this.createdAt,
    this.likeCount = 0,
    this.isLiked = false,
    this.isDeleted = false,
  });

  String get displayAuthor =>
      isDeleted ? '삭제됨' : (isAnonymous ? '익명' : authorName);

  String get displayContent => isDeleted ? '삭제된 댓글입니다.' : content;

  /// 상세 화면 및 댓글창 포맷: YYYY.MM.DD. HH:mm
  String get formattedFullDateTime {
    final y = createdAt.year.toString().padLeft(4, '0');
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    final hh = createdAt.hour.toString().padLeft(2, '0');
    final mm = createdAt.minute.toString().padLeft(2, '0');
    return '$y.$m.$d. $hh:$mm';
  }

  BoardCommentModel copyWith({
    String? content,
    int? likeCount,
    bool? isLiked,
    bool? isDeleted,
  }) {
    return BoardCommentModel(
      commentId: commentId,
      postId: postId,
      parentCommentId: parentCommentId,
      authorName: authorName,
      authorId: authorId,
      isAnonymous: isAnonymous,
      isPostAuthor: isPostAuthor,
      content: content ?? this.content,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  factory BoardCommentModel.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['createdAt']?.toString();
    return BoardCommentModel(
      commentId: json['commentId'] as int? ?? 0,
      postId: json['postId'] as int? ?? 0,
      parentCommentId: json['parentCommentId'] as int?,
      authorName: json['authorName']?.toString() ?? '익명',
      authorId: json['authorId'] as int?,
      isAnonymous: json['isAnonymous'] as bool? ?? false,
      isPostAuthor: json['isPostAuthor'] as bool? ?? false,
      content: json['content']?.toString() ?? '',
      createdAt: rawCreatedAt != null
          ? DateTime.tryParse(rawCreatedAt)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      likeCount: json['likeCount'] as int? ?? 0,
      isLiked: json['isLiked'] as bool? ?? false,
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'commentId': commentId,
      'postId': postId,
      if (parentCommentId != null) 'parentCommentId': parentCommentId,
      'authorName': authorName,
      'isAnonymous': isAnonymous,
      'isPostAuthor': isPostAuthor,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'likeCount': likeCount,
      'isLiked': isLiked,
      'isDeleted': isDeleted,
    };
  }
}

class BoardPostModel {
  final int postId;
  final int clubId;
  final String boardCategory;
  final String title;
  final String content;
  final String authorName;

  /// 작성자 번호 (프로필 보기용). 익명 글이면 서버가 보내지 않아 null
  final int? authorId;
  final bool isAnonymous;
  final DateTime createdAt;
  final int viewCount;
  final int likeCount;
  final bool isLiked;
  final BoardNoticeType noticeType;
  final List<String> tags;
  final List<BoardAttachmentModel> attachments;
  final List<BoardCommentModel> comments;

  const BoardPostModel({
    required this.postId,
    required this.clubId,
    required this.boardCategory,
    required this.title,
    required this.content,
    required this.authorName,
    this.authorId,
    this.isAnonymous = false,
    required this.createdAt,
    this.viewCount = 0,
    this.likeCount = 0,
    this.isLiked = false,
    this.noticeType = BoardNoticeType.none,
    this.tags = const [],
    this.attachments = const [],
    this.comments = const [],
  });

  String get displayAuthor => isAnonymous ? '익명' : authorName;

  bool get isPinned => noticeType == BoardNoticeType.pinned;
  bool get isBoardNotice => noticeType == BoardNoticeType.board;
  bool get isNotice => noticeType != BoardNoticeType.none;

  /// 삭제되지 않은 활성 댓글 개수
  int get commentCount => comments.where((c) => !c.isDeleted).length;

  /// 상세 화면 및 내 활동 화면 포맷: YYYY.MM.DD. HH:mm
  String get formattedFullDateTime {
    final y = createdAt.year.toString().padLeft(4, '0');
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    final hh = createdAt.hour.toString().padLeft(2, '0');
    final mm = createdAt.minute.toString().padLeft(2, '0');
    return '$y.$m.$d. $hh:$mm';
  }

  /// 게시판 목록 화면 포맷: YY.MM.DD.
  String get formattedShortDate {
    final yy = (createdAt.year % 100).toString().padLeft(2, '0');
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    return '$yy.$m.$d.';
  }

  List<BoardAttachmentModel> get imageAttachments => attachments
      .where((item) => item.type == BoardAttachmentType.image)
      .toList();

  List<BoardAttachmentModel> get fileAttachments => attachments
      .where((item) => item.type == BoardAttachmentType.file)
      .toList();

  BoardPostModel copyWith({
    String? boardCategory,
    String? title,
    String? content,
    bool? isAnonymous,
    int? viewCount,
    int? likeCount,
    bool? isLiked,
    BoardNoticeType? noticeType,
    List<String>? tags,
    List<BoardAttachmentModel>? attachments,
    List<BoardCommentModel>? comments,
  }) {
    return BoardPostModel(
      postId: postId,
      clubId: clubId,
      boardCategory: boardCategory ?? this.boardCategory,
      title: title ?? this.title,
      content: content ?? this.content,
      authorName: authorName,
      authorId: authorId,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      createdAt: createdAt,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      noticeType: noticeType ?? this.noticeType,
      tags: tags ?? this.tags,
      attachments: attachments ?? this.attachments,
      comments: comments ?? this.comments,
    );
  }

  factory BoardPostModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'] as List<dynamic>? ?? const [];
    final rawAttachments = json['attachments'] as List<dynamic>? ?? const [];
    final rawComments = json['comments'] as List<dynamic>? ?? const [];
    final rawNotice = json['noticeType']?.toString() ?? 'none';
    final rawCreatedAt = json['createdAt']?.toString();

    BoardNoticeType parsedNotice = BoardNoticeType.none;
    if (rawNotice == 'pinned') {
      parsedNotice = BoardNoticeType.pinned;
    } else if (rawNotice == 'board' || rawNotice == 'global') {
      parsedNotice = BoardNoticeType.board;
    }

    return BoardPostModel(
      postId: json['postId'] as int? ?? 0,
      clubId: json['clubId'] as int? ?? 1,
      boardCategory: json['boardCategory']?.toString() ?? '자유게시판',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      authorName: json['authorName']?.toString() ?? '익명',
      authorId: json['authorId'] as int?,
      isAnonymous: json['isAnonymous'] as bool? ?? false,
      createdAt: rawCreatedAt != null
          ? DateTime.tryParse(rawCreatedAt)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      viewCount: json['viewCount'] as int? ?? 0,
      likeCount: json['likeCount'] as int? ?? 0,
      isLiked: json['isLiked'] as bool? ?? false,
      noticeType: parsedNotice,
      tags: rawTags.map((e) => e.toString()).toList(),
      attachments: rawAttachments
          .map((e) => BoardAttachmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      comments: rawComments
          .map((e) => BoardCommentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'clubId': clubId,
      'boardCategory': boardCategory,
      'title': title,
      'content': content,
      'authorName': authorName,
      'isAnonymous': isAnonymous,
      'createdAt': createdAt.toIso8601String(),
      'viewCount': viewCount,
      'likeCount': likeCount,
      'isLiked': isLiked,
      'noticeType': noticeType.name,
      'isPinned': isPinned,
      'isNotice': isNotice,
      'tags': tags,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'comments': comments.map((e) => e.toJson()).toList(),
    };
  }
}

typedef PostList = List<BoardPostModel>;

class BoardPostDraftModel {
  final int draftId;
  final int clubId;
  final String? boardCategory;
  final String title;
  final String content;
  final List<String> tags;
  final List<BoardAttachmentModel> attachments;
  final BoardNoticeType noticeType;
  final bool isAnonymous;
  final DateTime savedAt;

  const BoardPostDraftModel({
    required this.draftId,
    required this.clubId,
    this.boardCategory,
    required this.title,
    required this.content,
    this.tags = const [],
    this.attachments = const [],
    this.noticeType = BoardNoticeType.none,
    this.isAnonymous = false,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'draftId': draftId,
      'clubId': clubId,
      'boardCategory': boardCategory,
      'title': title,
      'content': content,
      'tags': tags,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'noticeType': noticeType.name,
      'isAnonymous': isAnonymous,
      'savedAt': savedAt.toIso8601String(),
    };
  }
}

/// 백엔드 POST/PUT /api/clubs/{clubId}/posts 요청용 DTO
class CreatePostRequestDto {
  final int clubId;
  final String boardCategory;
  final String title;
  final String content;
  final List<String> tags;
  final List<BoardAttachmentModel> attachments;
  final BoardNoticeType noticeType;
  final bool isAnonymous;

  const CreatePostRequestDto({
    required this.clubId,
    required this.boardCategory,
    required this.title,
    required this.content,
    this.tags = const [],
    this.attachments = const [],
    this.noticeType = BoardNoticeType.none,
    this.isAnonymous = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'clubId': clubId,
      'boardCategory': boardCategory,
      'title': title,
      'content': content,
      'tags': tags,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'noticeType': noticeType.name,
      'isPinned': noticeType == BoardNoticeType.pinned,
      'isNotice': noticeType != BoardNoticeType.none,
      'isAnonymous': isAnonymous,
    };
  }
}

class UserCommentActivityItem {
  final BoardPostModel post;
  final BoardCommentModel comment;

  const UserCommentActivityItem({required this.post, required this.comment});
}

class UserBoardActivityData {
  final List<BoardPostModel> writtenPosts;
  final List<UserCommentActivityItem> writtenComments;
  final List<BoardPostModel> commentedPosts;
  final List<BoardPostModel> likedPosts;

  /// 프로필 주인 정보 (서버가 보내 줌)
  final String userName;
  final String department;
  final bool isMe;

  const UserBoardActivityData({
    required this.writtenPosts,
    required this.writtenComments,
    required this.commentedPosts,
    required this.likedPosts,
    this.userName = '',
    this.department = '',
    this.isMe = true,
  });
}
