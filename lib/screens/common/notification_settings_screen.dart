import 'package:flutter/material.dart';

import '../../services/notification_settings_store.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State {
  // key: 서버에 저장할 때 쓰는 이름 (불러오기 전에 눌러도 저장되도록 기본값에도 넣어 둠)
  final List _settings = [
    {
      'key': 'applicationResult',
      'title': '지원 결과 알림',
      'subtitle': '서류 심사 및 면접 결과 발표 알림',
      'enabled': true,
    },
    {
      'key': 'schedule',
      'title': '스케줄 알림',
      'subtitle': '다가오는 면접 일정 및 서류 제출 마감 기한',
      'enabled': false,
    },
    {
      'key': 'clubActivity',
      'title': '동아리 활동 알림',
      'subtitle': '내 동아리의 중요 일정 및 공지 사항',
      'enabled': true,
    },
    {
      'key': 'newFeed',
      'title': '새 피드 알림',
      'subtitle': '내 동아리 소식에 새로운 피드가 올라왔을 때',
      'enabled': false,
    },
    {
      'key': 'marketing',
      'title': '마케팅 및 이벤트 알림',
      'subtitle': '새로운 동아리 추천 및 이벤트 알림',
      'enabled': false,
    },
  ];

  // 미리 받아 둔 설정이 있으면 처음부터 그 값으로 그려서, 값이 바뀌는 모습이 안 보이게 함
  late bool _loading = NotificationSettingsStore.cached == null;

  @override
  void initState() {
    super.initState();
    _apply(NotificationSettingsStore.cached);
    _load();
  }

  void _apply(Map<String, bool>? saved) {
    if (saved == null) return;
    for (final item in _settings) {
      final key = item['key'];
      if (saved.containsKey(key)) item['enabled'] = saved[key];
    }
  }

  /// 서버에서 최신 설정을 다시 받아 둠 (다른 기기에서 바꿨을 수도 있으니)
  Future<void> _load() async {
    try {
      final saved = await NotificationSettingsStore.load();
      if (!mounted) return;
      setState(() {
        _apply(saved);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('알림 설정을 불러오지 못했어요: $e')),
      );
    }
  }

  /// PUT /api/notifications/settings — 바꾼 항목만 저장 (실패하면 되돌림)
  Future<void> _toggle(Map item, bool next) async {
    if (_loading) return; // 저장된 설정을 받기 전에는 바꾸지 않음
    setState(() => item['enabled'] = next);
    final key = item['key']?.toString();
    if (key == null) return;
    try {
      await NotificationSettingsStore.save(key, next);
    } catch (e) {
      if (!mounted) return;
      setState(() => item['enabled'] = !next);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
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
          icon: const Icon(
            Icons.arrow_back_ios,
            color: Color(0xFF191919),
            size: 20.0,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '알림 설정',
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
          child: Container(color: const Color(0xFFEEEEEE), height: 1.0),
        ),
      ),
      // 저장된 설정을 아직 못 받았을 때만 잠깐 로딩 표시 (기본값이 보였다가 바뀌지 않게)
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
            )
          : Padding(
        padding: const EdgeInsets.all(20.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: const Color(0xFFEEEEEE)),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _settings.length,
            separatorBuilder: (context, index) => const Divider(
              height: 1.0,
              thickness: 1.0,
              indent: 20.0,
              endIndent: 20.0,
              color: Color(0xFFF2F2F2),
            ),
            itemBuilder: (context, index) {
              final item = _settings[index] as Map;
              final bool isEnabled = item['enabled'] == true;

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 18.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title'].toString(),
                            style: const TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF191919),
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            item['subtitle'].toString(),
                            style: const TextStyle(
                              fontSize: 12.0,
                              color: Color(0xFF757575),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12.0),
                    GestureDetector(
                      onTap: () => _toggle(item, !isEnabled),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 48.0,
                        height: 28.0,
                        padding: const EdgeInsets.all(3.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20.0),
                          color: isEnabled
                              ? const Color(0xFF8CC63F)
                              : const Color(0xFF94A3B8),
                        ),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 180),
                          alignment: isEnabled
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            width: 22.0,
                            height: 22.0,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
