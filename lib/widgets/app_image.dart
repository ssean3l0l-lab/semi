import 'package:flutter/material.dart';

import '../config/api_config.dart';

/// 사진 경로에 맞게 보여주기
/// - "/uploads/..." (서버에 올린 사진) 또는 "http..." → 인터넷에서 불러오기
/// - "assets/..." → 앱에 들어 있는 사진
/// (동아리 로고·배경을 회장이 직접 올린 사진으로 바꿀 수 있어서, 사진을 보여주는 곳은 모두 이걸 사용)
Widget appImage(
  String path, {
  double? width,
  double? height,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  Color? color,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  if (path.startsWith('http') || path.startsWith('/')) {
    return Image.network(
      ApiConfig.resolveUrl(path),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      errorBuilder: errorBuilder,
    );
  }
  return Image.asset(
    path,
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    color: color,
    errorBuilder: errorBuilder,
  );
}
