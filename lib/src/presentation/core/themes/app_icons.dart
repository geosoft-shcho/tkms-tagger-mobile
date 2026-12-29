import 'package:fluent_ui/fluent_ui.dart';

/// Fluent에 없는 앱 아이콘. `scripts/build_app_icons.py`로 만든 `AppIcons` 폰트를 쓴다.
abstract final class AppIcons {
  /// 녹화: 링 안의 작은 점
  static const IconData RECORD = IconData(0xE000, fontFamily: 'AppIcons');

  /// 녹화 끝내기: 같은 링 안의 사각형
  static const IconData STOP = IconData(0xE001, fontFamily: 'AppIcons');
}
