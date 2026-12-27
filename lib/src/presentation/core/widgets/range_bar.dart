import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/time_range.dart';
import '../themes/app_theme.dart';

enum _Grip { start, end, position }

/// 원본 구간과 지금 위치를 보여주고 끌어서 바꾼다.
class RangeBar extends StatefulWidget {
  static const double HANDLE_TOUCH_WIDTH = 48;
  static const double HEIGHT = 52;

  final TimeRange range;
  final int positionMs;

  /// 녹화 중에는 구간을 바꾸지 않고 위치만 옮긴다.
  final bool canEditRange;
  final ValueChanged<TimeRange> onRangeChanged;
  final ValueChanged<int> onSeek;

  const RangeBar({
    super.key,
    required this.range,
    required this.positionMs,
    required this.onRangeChanged,
    required this.onSeek,
    this.canEditRange = true,
  });

  @override
  State<RangeBar> createState() => _RangeBarState();
}

class _RangeBarState extends State<RangeBar> {
  _Grip _grip = _Grip.position;

  /// 손잡이가 화면 끝에서 잘리지 않게 둔 여백
  static const double _INSET = 14;

  double get _trackWidth => context.size!.width - _INSET * 2;

  int _toMs(double x) => ((x - _INSET) / _trackWidth * widget.range.totalMs).round().clamp(0, widget.range.totalMs);

  double _toX(int ms) => _INSET + ms / widget.range.totalMs * _trackWidth;

  void _handleDown(DragDownDetails details) {
    final x = details.localPosition.dx;
    final startDistance = (x - _toX(widget.range.startMs)).abs();
    final endDistance = (x - _toX(widget.range.endMs)).abs();
    final isNearHandle =
        startDistance < RangeBar.HANDLE_TOUCH_WIDTH / 2 || endDistance < RangeBar.HANDLE_TOUCH_WIDTH / 2;
    _grip = !widget.canEditRange || !isNearHandle
        ? _Grip.position
        : (startDistance < endDistance ? _Grip.start : _Grip.end);
  }

  void _handleMove(Offset position) {
    final ms = _toMs(position.dx);
    switch (_grip) {
      case _Grip.start:
        widget.onRangeChanged(widget.range.dragStart(ms));
      case _Grip.end:
        widget.onRangeChanged(widget.range.dragEnd(ms));
      case _Grip.position:
        widget.onSeek(ms);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: '구간 막대',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => widget.onSeek(_toMs(details.localPosition.dx)),
          onHorizontalDragDown: _handleDown,
          onHorizontalDragUpdate: (details) => _handleMove(details.localPosition),
          child: CustomPaint(
            size: const Size(double.infinity, RangeBar.HEIGHT),
            painter: _RangePainter(widget.range, widget.positionMs, context.palette, _INSET),
          ),
        ),
      );
}

class _RangePainter extends CustomPainter {
  final TimeRange range;
  final int positionMs;
  final AppPalette palette;
  final double inset;

  _RangePainter(this.range, this.positionMs, this.palette, this.inset);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - inset * 2, centerY = size.height / 2;
    double toX(int ms) => inset + (ms / range.totalMs).clamp(0, 1) * width;
    void drawBar(double left, double right, double height, Color color, double radius) => canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(left, centerY - height / 2, right, centerY + height / 2),
            Radius.circular(radius),
          ),
          Paint()..color = color,
        );
    final startX = toX(range.startMs), endX = toX(range.endMs), positionX = toX(positionMs);
    drawBar(inset, size.width - inset, 8, palette.neutralSoft, 4);
    drawBar(startX, endX, 16, palette.primary.withValues(alpha: 0.35), 0);
    drawBar(startX - 5, startX + 5, 36, palette.primary, 5);
    drawBar(endX - 5, endX + 5, 36, palette.primary, 5);
    drawBar(positionX - 1.5, positionX + 1.5, 46, palette.ink, 0);
  }

  @override
  bool shouldRepaint(_RangePainter oldDelegate) =>
      oldDelegate.range != range || oldDelegate.positionMs != positionMs || oldDelegate.palette != palette;
}
