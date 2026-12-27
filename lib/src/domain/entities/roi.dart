import 'dart:math';

enum RoiShape { rect, freehand, point }

/// 원본 콘텐츠 영역을 기준으로 0~1로 정규화한 좌표
class RoiPoint {
  final double x;
  final double y;

  const RoiPoint(this.x, this.y);

  @override
  bool operator ==(Object other) => other is RoiPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// 화면에 표시한 부위 하나.
/// 사각형은 왼쪽 위와 오른쪽 아래 두 점, 핀은 한 점, 자유 곡선은 지나간 점을 모두 담는다.
class Roi {
  static const double MIN_RECT_SIZE = 0.02;
  static const int MIN_FREEHAND_POINT_COUNT = 3;

  final RoiShape shape;
  final List<RoiPoint> points;

  const Roi({required this.shape, required this.points});

  /// 끌어서 그린 점들로 부위를 만든다. 너무 작으면 잘못 누른 것으로 보고 null을 돌려준다.
  static Roi? fromStroke(RoiShape shape, List<RoiPoint> stroke) {
    if (stroke.isEmpty) return null;
    switch (shape) {
      case RoiShape.point:
        return Roi(shape: shape, points: [stroke.last]);
      case RoiShape.freehand:
        if (stroke.length < MIN_FREEHAND_POINT_COUNT) return null;
        return Roi(shape: shape, points: List.unmodifiable(stroke));
      case RoiShape.rect:
        final a = stroke.first, b = stroke.last;
        final topLeft = RoiPoint(min(a.x, b.x), min(a.y, b.y));
        final bottomRight = RoiPoint(max(a.x, b.x), max(a.y, b.y));
        final isTooSmall = bottomRight.x - topLeft.x < MIN_RECT_SIZE ||
            bottomRight.y - topLeft.y < MIN_RECT_SIZE;
        return isTooSmall ? null : Roi(shape: shape, points: [topLeft, bottomRight]);
    }
  }
}
