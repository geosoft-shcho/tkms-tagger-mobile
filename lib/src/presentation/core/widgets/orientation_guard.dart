import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

import '../preview/screen_orientations.dart';
import '../themes/app_theme.dart';

/// 모든 방향을 허용하고, 아이콘으로 들어가는 동영상 가로 전체 화면을 보여준다.
/// 폰의 전체 화면은 가로로, 녹화 중인 화면은 지금 방향으로 고정한다.
class OrientationGuard extends StatefulWidget {
  static const List<DeviceOrientation> _LANDSCAPE = [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  /// 여러 화면이 함께 살아 있으므로 보이는 화면만 방향을 정한다.
  final bool isActive;

  /// 지금 동영상을 보고 있어 전체 화면으로 볼 수 있는지
  final bool canEnterFullscreen;

  /// 녹화 중에는 지금 방향을 고정한다.
  final bool isLocked;
  final Widget Function(BuildContext context, VoidCallback onEnterFullscreen) builder;
  final Widget Function(BuildContext context, VoidCallback onExitFullscreen) fullscreenBuilder;

  const OrientationGuard({
    super.key,
    required this.isActive,
    required this.canEnterFullscreen,
    required this.builder,
    required this.fullscreenBuilder,
    this.isLocked = false,
  });

  /// 전체 화면이나 녹화에서 고정한 방향을 푼다.
  static void allowAll() => setScreenOrientations(const []);

  @override
  State<OrientationGuard> createState() => _OrientationGuardState();
}

class _OrientationGuardState extends State<OrientationGuard> {
  /// 전체 화면 아이콘을 눌렀는지
  bool _isRequested = false;
  bool _wasFullscreen = false;
  List<DeviceOrientation>? _applied;

  @override
  void didUpdateWidget(OrientationGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive || !widget.canEnterFullscreen || widget.isLocked) _isRequested = false;
    if (!widget.isActive) _applied = null;
  }

  List<DeviceOrientation> _orientationsFor({required bool isPhone, required bool isLandscape}) {
    if (_isRequested && isPhone) return OrientationGuard._LANDSCAPE;
    if (!widget.isLocked) return const [];
    if (isLandscape) return OrientationGuard._LANDSCAPE;
    return [DeviceOrientation.portraitUp, if (!isPhone) DeviceOrientation.portraitDown];
  }

  void _apply(List<DeviceOrientation> orientations, {required bool isFullscreen}) {
    if (!widget.isActive) return;
    if (_applied?.join() != orientations.join()) {
      _applied = orientations;
      setScreenOrientations(orientations);
    }
    if (_wasFullscreen != isFullscreen) {
      _wasFullscreen = isFullscreen;
      unawaited(SystemChrome.setEnabledSystemUIMode(
        isFullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ));
    }
  }

  void _enterFullscreen() => setState(() => _isRequested = true);

  void _exitFullscreen() => setState(() => _isRequested = false);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _apply(
      _orientationsFor(isPhone: context.isPhone, isLandscape: size.width > size.height),
      isFullscreen: _isRequested,
    );
    if (!_isRequested) return widget.builder(context, _enterFullscreen);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitFullscreen();
      },
      child: ColoredBox(
        color: context.palette.canvas,
        child: SafeArea(child: widget.fullscreenBuilder(context, _exitFullscreen)),
      ),
    );
  }
}
