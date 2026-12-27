import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 웹의 기기 틀이 따라 도는 방향. 비어 있으면 모든 방향을 허용한다.
final ValueNotifier<List<DeviceOrientation>> previewOrientations = ValueNotifier(const []);

/// 허용하는 기기 방향을 바꾼다. 웹에는 돌릴 기기가 없어 기기 틀에도 알린다.
void setScreenOrientations(List<DeviceOrientation> orientations) {
  unawaited(SystemChrome.setPreferredOrientations(orientations));
  // 화면을 그리는 중에 불릴 수 있어 그린 뒤에 알린다.
  if (kIsWeb) scheduleMicrotask(() => previewOrientations.value = orientations);
}
