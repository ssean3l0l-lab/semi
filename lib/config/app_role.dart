import 'package:flutter/foundation.dart';

class AppRole {
  static final ValueNotifier<bool> presidentNotifier = ValueNotifier<bool>(
    true,
  );

  // true: 회장 UI / false: 회원 UI
  static bool get isPresident => presidentNotifier.value;
  static set isPresident(bool value) {
    if (presidentNotifier.value != value) {
      presidentNotifier.value = value;
    }
  }

  /// 회장 권한 위임 시 즉시 모든 회장 권한을 해제하고 구독 중인 화면에 알립니다.
  static void revokePresident() {
    isPresident = false;
  }
}
