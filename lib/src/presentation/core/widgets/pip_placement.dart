import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/roi.dart';

/// 카메라 화면의 자리. `전체 화면` 아이콘이 있는 오른쪽 위를 뺀 세 모서리를 쓴다.
class PipPlacement {
  static const double WIDTH_RATIO = 0.25;
  static const double MAX_WIDTH = 150;
  static const double ASPECT_RATIO = 3 / 4;
  static const double MARGIN = 8;

  /// 왼쪽 위에는 녹화 표시가 있다.
  static const double BADGE_HEIGHT = 36;

  const PipPlacement._();

  static List<Rect> cornersOf(Size frame) {
    final width = min(min(frame.width * WIDTH_RATIO, MAX_WIDTH), (frame.height - BADGE_HEIGHT - MARGIN) * ASPECT_RATIO);
    final size = Size(width, width / ASPECT_RATIO);
    final bottom = frame.height - size.height - MARGIN;
    return [
      Offset(frame.width - size.width - MARGIN, bottom) & size,
      Offset(MARGIN, bottom) & size,
      const Offset(MARGIN, BADGE_HEIGHT) & size,
    ];
  }

  /// [preferredCorner]부터 돌며 부위와 겹치지 않는 첫 모서리를 고른다. 모두 겹치면 고른 자리를 쓴다.
  static Rect choose({
    required Size frame,
    required Rect contentRect,
    required List<Roi> rois,
    required int preferredCorner,
  }) {
    final corners = cornersOf(frame);
    final roiRects = [
      for (final roi in rois) _boundsOf([for (final p in roi.points) _toOffset(p, contentRect)]),
    ];
    for (var i = 0; i < corners.length; i++) {
      final corner = corners[(preferredCorner + i) % corners.length];
      if (!roiRects.any(corner.overlaps)) return corner;
    }
    return corners[preferredCorner];
  }

  static Offset _toOffset(RoiPoint point, Rect rect) =>
      Offset(rect.left + point.x * rect.width, rect.top + point.y * rect.height);

  static Rect _boundsOf(List<Offset> points) =>
      points.skip(1).fold(Rect.fromCircle(center: points.first, radius: MARGIN), (rect, point) {
        return rect.expandToInclude(Rect.fromCircle(center: point, radius: MARGIN));
      });
}
