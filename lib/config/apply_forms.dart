/// 동아리별 지원서 질문
///
/// 저장되는 답의 이름(motive, interests, tools, experience, preparation)은 그대로라서
/// 서버·가입 신청 관리 화면은 바꿀 필요 없음. 질문 문구와 선택지만 동아리에 맞게 바뀜.
class ApplyFormSpec {
  final String motiveHint;
  final String interestTitle;
  final List<String> interestOptions;
  final String toolsTitle;
  final String toolsHint;
  final String experienceTitle;
  final String experienceHint;
  final String preparationTitle;
  final String preparationHint;

  const ApplyFormSpec({
    this.motiveHint = '동아리에 지원하게 된 이유와 하고 싶은 활동을 자유롭게 적어 주세요.',
    required this.interestTitle,
    required this.interestOptions,
    required this.toolsTitle,
    required this.toolsHint,
    required this.experienceTitle,
    required this.experienceHint,
    this.preparationTitle = '동아리 활동을 위해 준비된 점',
    required this.preparationHint,
  });

  /// 동아리 이름으로 지원서 고르기 (못 찾으면 기본 지원서)
  static ApplyFormSpec forClub(String clubName) {
    final name = clubName.toLowerCase().replaceAll(' ', '');
    for (final entry in _byKeyword.entries) {
      if (entry.key.any((k) => name.contains(k))) return entry.value;
    }
    return _general;
  }

  static const _general = ApplyFormSpec(
    interestTitle: '관심 있는 활동 (중복 선택 가능)',
    interestOptions: ['정기 모임', '행사 · 대회 참가', '친목 활동', '기획 · 운영', '아직 탐색 중'],
    toolsTitle: '관련 경험이나 할 줄 아는 것',
    toolsHint: "동아리 활동과 관련해 해 본 것이 있다면 적어 주세요. 처음이라면 '없음'도 괜찮아요.",
    experienceTitle: '기억에 남는 단체 활동 경험',
    experienceHint: '학교·동아리·아르바이트 등에서 사람들과 함께했던 경험을 알려 주세요.',
    preparationHint: '꾸준히 참여할 수 있는 시간, 성실함, 협동심 등 자신 있는 점을 적어 주세요.',
  );

  static const Map<List<String>, ApplyFormSpec> _byKeyword = {
    // 개발 동아리
    ['helloworld', '헬로월드']: ApplyFormSpec(
      interestTitle: '관심 분야 (중복 선택 가능)',
      interestOptions: ['프론트엔드', '백엔드', '모바일 앱', 'AI · 데이터', '게임 개발', 'UI / UX', '아직 탐색 중'],
      toolsTitle: '사용해 본 언어 및 도구',
      toolsHint: "예: Python, JavaScript, Git — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '개발 경험',
      experienceHint: '수업, 개인 공부, 프로젝트 등 개발과 관련된 경험을 자유롭게 작성해 주세요. 어떤 문제를 만났고 어떻게 해결했는지도 궁금합니다.',
      preparationHint: '협업 경험, 문제 해결 능력, 꾸준히 공부할 수 있는 시간 등을 알려 주세요.',
    ),
    // 경영·컨설팅 학회
    ['cube', '큐브']: ApplyFormSpec(
      interestTitle: '관심 분야 (중복 선택 가능)',
      interestOptions: ['마케팅', '경영 전략 · 컨설팅', '재무 · 회계', '데이터 분석', '창업', '아직 탐색 중'],
      toolsTitle: '다뤄 본 도구',
      toolsHint: "예: 엑셀, 파워포인트, 노션 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '분석 · 발표 경험',
      experienceHint: '조별 과제, 공모전, 보고서 작성 등에서 자료를 조사하고 발표해 본 경험을 알려 주세요.',
      preparationHint: '토론을 즐기는 자세, 자료 조사 능력, 팀 과제 경험 등을 알려 주세요.',
    ),
    // 등산
    ['오름']: ApplyFormSpec(
      interestTitle: '참여하고 싶은 활동 (중복 선택 가능)',
      interestOptions: ['주말 정기 산행', '가벼운 트레킹', '1박 2일 캠프', '둘레길 걷기', '아직 탐색 중'],
      toolsTitle: '등산 경험',
      toolsHint: "예: 북한산 2번, 지리산 종주 1번 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '체력 · 운동 습관',
      experienceHint: '평소 하는 운동이나 걷기 습관, 체력 상태를 편하게 알려 주세요. (산행 코스를 정할 때 참고해요)',
      preparationHint: '주말에 참여할 수 있는 횟수, 등산화 등 갖고 있는 장비가 있다면 알려 주세요.',
    ),
    // 스포츠·e스포츠
    ['픽셀', 'pixel']: ApplyFormSpec(
      interestTitle: '관심 종목 (중복 선택 가능)',
      interestOptions: ['리그 오브 레전드', 'FC 온라인', '발로란트', '풋살', '배드민턴', '아직 탐색 중'],
      toolsTitle: '즐겨 하는 게임이나 운동',
      toolsHint: '예: 롤 골드 티어, 주 1회 풋살 — 게임 아이디나 티어가 있다면 함께 적어 주세요.',
      experienceTitle: '대회 · 팀 경기 경험',
      experienceHint: '교내외 대회, 동네 리그, 친구들과의 팀 경기 등 함께 겨뤄 본 경험을 알려 주세요.',
      preparationHint: '참여할 수 있는 요일과 시간, 팀워크를 위해 노력할 점을 알려 주세요.',
    ),
    // 농구
    ['orange', '오렌지']: ApplyFormSpec(
      interestTitle: '선호 포지션 (중복 선택 가능)',
      interestOptions: ['가드', '포워드', '센터', '포지션 상관없음', '아직 잘 몰라요'],
      toolsTitle: '농구 경력',
      toolsHint: "예: 고등학교 농구부 2년, 친구들과 주말 농구 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '경기 · 팀 운동 경험',
      experienceHint: '농구나 다른 팀 운동에서 경기를 뛰어 본 경험을 알려 주세요.',
      preparationHint: '정기 연습(평일 저녁)에 참여할 수 있는 횟수, 체력 등을 알려 주세요.',
    ),
    // 러닝
    ['풀코스', 'fullcourse']: ApplyFormSpec(
      interestTitle: '목표 (중복 선택 가능)',
      interestOptions: ['5km 완주', '10km 대회 참가', '하프 마라톤', '풀코스 마라톤', '건강 · 체력 관리', '아직 탐색 중'],
      toolsTitle: '러닝 경험',
      toolsHint: "예: 일주일에 2번 3km, 10km 대회 1회 완주 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '운동 습관',
      experienceHint: '평소 하는 운동, 달리기 페이스나 거리 등 편하게 알려 주세요. (그룹을 나눌 때 참고해요)',
      preparationHint: '야간 그룹 러닝(화·목 저녁)에 참여할 수 있는지, 꾸준히 달리기 위한 다짐을 알려 주세요.',
    ),
    // 댄스
    ['디포스', 'dforce', 'd-force']: ApplyFormSpec(
      interestTitle: '관심 장르 (중복 선택 가능)',
      interestOptions: ['K-POP 커버', '힙합', '걸스힙합', '팝핀 · 락킹', '코레오그래피', '아직 탐색 중'],
      toolsTitle: '춤 경력',
      toolsHint: "예: 학원 1년, 고등학교 댄스부 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '무대 · 공연 경험',
      experienceHint: '축제, 버스킹, 장기자랑 등 무대에 서 본 경험이나 영상 링크가 있다면 알려 주세요.',
      preparationHint: '연습에 참여할 수 있는 시간, 공연을 향한 열정을 자유롭게 알려 주세요.',
    ),
    // 독서
    ['독서삼도', '독서']: ApplyFormSpec(
      interestTitle: '좋아하는 분야 (중복 선택 가능)',
      interestOptions: ['소설', '에세이', '인문 · 철학', '사회 · 역사', '과학', '시', '아직 탐색 중'],
      toolsTitle: '최근에 읽은 책',
      toolsHint: '최근에 읽은 책이나 인생 책 1~3권을 적어 주세요.',
      experienceTitle: '기억에 남는 책과 이유',
      experienceHint: '가장 기억에 남는 책 한 권과, 그 책이 왜 좋았는지 짧게 소개해 주세요.',
      preparationHint: '격주 토론에 꾸준히 참여할 수 있는지, 글쓰기나 토론에 대한 생각을 알려 주세요.',
    ),
    // 사진·영상
    ['오프레임', 'offframe', 'off-frame']: ApplyFormSpec(
      interestTitle: '관심 분야 (중복 선택 가능)',
      interestOptions: ['인물 사진', '풍경 · 여행 사진', '필름 카메라', '영상 촬영 · 편집', '보정 (라이트룸 등)', '아직 탐색 중'],
      toolsTitle: '갖고 있는 장비',
      toolsHint: '예: 미러리스 카메라, 필름 카메라, 스마트폰 — 장비가 없어도 괜찮아요.',
      experienceTitle: '촬영 · 편집 경험',
      experienceHint: '찍어 본 사진이나 영상, 써 본 편집 프로그램을 알려 주세요. 인스타그램 등 작품 링크도 좋아요.',
      preparationHint: '정기 출사(주말)에 참여할 수 있는 횟수, 찍어 보고 싶은 주제를 알려 주세요.',
    ),
    // 문화 교류
    ['버디', 'buddy']: ApplyFormSpec(
      interestTitle: '관심 있는 활동 (중복 선택 가능)',
      interestOptions: ['전시회 관람', '뮤지컬 · 연극', '영화', '문화 교류 · 외국인 친구', '맛집 · 문화 탐방', '아직 탐색 중'],
      toolsTitle: '최근에 본 공연이나 전시',
      toolsHint: '최근에 보고 좋았던 전시, 공연, 영화가 있다면 적어 주세요.',
      experienceTitle: '문화 교류 경험',
      experienceHint: '여행, 교환학생, 외국인 친구 등 다른 문화를 접해 본 경험을 알려 주세요. 할 줄 아는 외국어도 좋아요.',
      preparationHint: '함께 다니고 싶은 곳, 새로운 사람과 어울리는 자신만의 방법을 알려 주세요.',
    ),
    // 밴드·음악
    ['라온', 'laon']: ApplyFormSpec(
      interestTitle: '희망 파트 (중복 선택 가능)',
      interestOptions: ['보컬', '일렉 기타', '어쿠스틱 기타', '베이스', '드럼', '키보드', '아직 탐색 중'],
      toolsTitle: '다룰 수 있는 악기와 경력',
      toolsHint: "예: 기타 2년(코드 반주 가능), 피아노 체르니 30 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '공연 · 합주 경험',
      experienceHint: '밴드 합주, 교회 반주, 버스킹 등 다른 사람과 함께 연주해 본 경험을 알려 주세요.',
      preparationHint: '합주(주 2회 저녁)에 참여할 수 있는지, 해 보고 싶은 곡이나 장르를 알려 주세요.',
    ),
    // 봉사
    ['아리아', 'aria']: ApplyFormSpec(
      interestTitle: '관심 있는 봉사 분야 (중복 선택 가능)',
      interestOptions: ['아동 · 청소년 교육', '어르신 돌봄', '환경 정화', '유기 동물 보호', '재능 기부', '아직 탐색 중'],
      toolsTitle: '봉사 경험',
      toolsHint: "예: 아동센터 학습 봉사 20시간 — 처음이라면 '없음'이라고 적어도 괜찮아요.",
      experienceTitle: '기억에 남는 봉사 경험',
      experienceHint: '봉사하며 느낀 점이나, 누군가를 도왔던 경험을 자유롭게 알려 주세요.',
      preparationHint: '정기 봉사(주말)에 참여할 수 있는 횟수, 1365 봉사시간 인증이 필요한지 알려 주세요.',
    ),
  };
}
