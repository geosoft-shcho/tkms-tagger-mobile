import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart';

import '../../../domain/entities/roi.dart';
import '../themes/app_theme.dart';

/// 원본 콘텐츠와 크기가 같은 층. 부위를 보여주고, [tool]이 있으면 새로 그린다.
/// 좌표가 콘텐츠 기준이라 여백, 확대, 회전과 상관없이 같은 곳에 표시된다.
class RoiLayer extends StatefulWidget {
  final List<Roi> rois;
  final RoiShape? tool;
  final ValueChanged<Roi>? onDrawn;

  const RoiLayer({super.key, required this.rois, this.tool, this.onDrawn});

  @override
  State<RoiLayer> createState() => _RoiLayerState();
}

class _RoiLayerState extends State<RoiLayer> {
  List<RoiPoint> _stroke = const [];
  int? _pointer;

  RoiPoint _toPoint(Offset position) {
    final size = context.size!;
    return RoiPoint(
      (position.dx / size.width).clamp(0, 1).toDouble(),
      (position.dy / size.height).clamp(0, 1).toDouble(),
    );
  }

  void _handleDown(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    setState(() => _stroke = [_toPoint(event.localPosition)]);
  }

  void _handleMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    setState(() => _stroke = [..._stroke, _toPoint(event.localPosition)]);
  }

  void _handleUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final roi = Roi.fromStroke(widget.tool!, _stroke);
    _clear();
    if (roi != null) widget.onDrawn?.call(roi);
  }

  void _clear() {
    _pointer = null;
    setState(() => _stroke = const []);
  }

  @override
  Widget build(BuildContext context) {
    final drawing = widget.tool == null ? null : Roi.fromStroke(widget.tool!, _stroke);
    final painting = CustomPaint(
      size: Size.infinite,
      painter: _RoiPainter([...widget.rois, ?drawing]),
    );
    if (widget.tool == null) return IgnorePointer(child: painting);
    return RawGestureDetector(
      // 그리는 동안 화면 스크롤과 확대가 터치를 가져가지 않게 한다.
      gestures: {
        EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
          EagerGestureRecognizer.new,
          (_) {},
        ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handleDown,
        onPointerMove: _handleMove,
        onPointerUp: _handleUp,
        onPointerCancel: (_) => _clear(),
        child: painting,
      ),
    );
  }
}

class _RoiPainter extends CustomPainter {
  static const double _STROKE_WIDTH = 4;

  /// 밝은 문서와 어두운 영상 어디서나 보이게 흰 테를 두른다.
  static const double _HALO_WIDTH = 8;
  static const double _PIN_RADIUS = 11;

  final List<Roi> rois;

  _RoiPainter(this.rois);

  @override
  void paint(Canvas canvas, Size size) {
    final color = AppPalette.LIGHT.primary;
    Paint createStroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final halo = createStroke(AppPalette.LIGHT.onMedia, _HALO_WIDTH);
    final stroke = createStroke(color, _STROKE_WIDTH);
    for (final roi in rois) {
      final offsets = [for (final p in roi.points) Offset(p.x * size.width, p.y * size.height)];
      switch (roi.shape) {
        case RoiShape.rect:
          final rect = Rect.fromPoints(offsets.first, offsets.last);
          canvas
            ..drawRect(rect, halo)
            ..drawRect(rect, stroke);
        case RoiShape.freehand:
          final path = Path()..addPolygon(offsets, false);
          canvas
            ..drawPath(path, halo)
            ..drawPath(path, stroke);
        case RoiShape.point:
          canvas
            ..drawCircle(offsets.first, _PIN_RADIUS, Paint()..color = color.withValues(alpha: 0.35))
            ..drawCircle(offsets.first, _PIN_RADIUS, halo)
            ..drawCircle(offsets.first, _PIN_RADIUS, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_RoiPainter oldDelegate) => oldDelegate.rois != rois;
}
