import 'package:fluent_ui/fluent_ui.dart';

/// 좌우로 밀어 앞뒤로 넘긴다. 세로 스크롤이나 확대와 헷갈리지 않게 확실히 밀었을 때만 받는다.
class SwipeArea extends StatefulWidget {
  static const double MIN_DISTANCE = 50;
  static const double MIN_DIRECTION_RATIO = 1.5;

  final ValueChanged<int> onStep;
  final bool isEnabled;
  final Widget child;

  const SwipeArea({super.key, required this.onStep, required this.child, this.isEnabled = true});

  /// 다음이면 1, 이전이면 -1, 밀기가 아니면 0
  static int stepOf(Offset movement) {
    final isSwipe =
        movement.dx.abs() > MIN_DISTANCE && movement.dx.abs() > movement.dy.abs() * MIN_DIRECTION_RATIO;
    return isSwipe ? (movement.dx < 0 ? 1 : -1) : 0;
  }

  @override
  State<SwipeArea> createState() => _SwipeAreaState();
}

class _SwipeAreaState extends State<SwipeArea> {
  final Set<int> _pointers = {};
  Offset? _start;

  /// 손가락 두 개는 확대이므로 밀기로 보지 않는다.
  void _handleDown(PointerDownEvent event) {
    _pointers.add(event.pointer);
    _start = _pointers.length == 1 ? event.position : null;
  }

  void _handleUp(PointerUpEvent event) {
    _pointers.remove(event.pointer);
    final start = _start;
    _start = null;
    if (start == null || !widget.isEnabled) return;
    final step = SwipeArea.stepOf(event.position - start);
    if (step != 0) widget.onStep(step);
  }

  void _handleCancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    _start = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handleDown,
        onPointerUp: _handleUp,
        onPointerCancel: _handleCancel,
        child: widget.child,
      );
}
