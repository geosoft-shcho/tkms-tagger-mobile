import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

import '../themes/app_theme.dart';

/// 화면 상태에 따라 허용하는 기기 방향을 바꾸고, 동영상 전체 화면을 보여준다.
/// 폰은 동영상을 볼 때만 가로를 허용하고, 태블릿은 방향을 바꾸지 않는다.
class OrientationGuard extends StatefulWidget {
  static const List<DeviceOrientation> _LANDSCAPE = [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  /// 여러 화면이 함께 살아 있으므로 보이는 화면만 방향을 정한다.
  final bool isActive;

  /// 지금 동영상을 보고 있어 가로로 돌려도 되는지
  final bool canRotate;

  /// 녹화 중에는 지금 방향을 고정한다.
  final bool isLocked;
  final Widget Function(BuildContext context, VoidCallback onEnterFullscreen) builder;
  final Widget Function(BuildContext context, VoidCallback onExitFullscreen) fullscreenBuilder;

  const OrientationGuard({
    super.key,
    required this.isActive,
    required this.canRotate,
    required this.builder,
    required this.fullscreenBuilder,
    this.isLocked = false,
  });

  /// 스플래시, 로그인, 동영상이 없는 화면의 방향
  static void applyDefault({required bool isPhone}) => unawaited(
        SystemChrome.setPreferredOrientations(isPhone ? const [DeviceOrientation.portraitUp] : const []),
      );

  @override
  State<OrientationGuard> createState() => _OrientationGuardState();
}

class _OrientationGuardState extends State<OrientationGuard> {
  /// 전체 화면 아이콘으로 들어왔는지
  bool _isRequested = false;

  /// 아이콘으로 끝낸 뒤에는 폰이 가로로 들려 있어도 바로 돌아가지 않게 세로를 유지한다.
  bool _isDismissed = false;
  bool _wasFullscreen = false;
  List<DeviceOrientation>? _applied;

  @override
  void didUpdateWidget(OrientationGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive || !widget.canRotate || widget.isLocked) {
      _isRequested = false;
      _isDismissed = false;
    }
    if (!widget.isActive) _applied = null;
  }

  List<DeviceOrientation> _orientationsFor({required bool isPhone, required bool isLandscape}) {
    if (!isPhone) {
      if (!widget.isLocked) return const [];
      return isLandscape
          ? OrientationGuard._LANDSCAPE
          : const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown];
    }
    if (_isRequested) return OrientationGuard._LANDSCAPE;
    final isFree = widget.canRotate && !widget.isLocked && !_isDismissed;
    return [DeviceOrientation.portraitUp, if (isFree) ...OrientationGuard._LANDSCAPE];
  }

  void _apply(List<DeviceOrientation> orientations, {required bool isFullscreen}) {
    if (!widget.isActive) return;
    if (_applied?.join() != orientations.join()) {
      _applied = orientations;
      unawaited(SystemChrome.setPreferredOrientations(orientations));
    }
    if (_wasFullscreen != isFullscreen) {
      _wasFullscreen = isFullscreen;
      unawaited(SystemChrome.setEnabledSystemUIMode(
        isFullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ));
    }
  }

  void _enterFullscreen() => setState(() {
        _isRequested = true;
        _isDismissed = false;
      });

  void _exitFullscreen() => setState(() {
        _isRequested = false;
        _isDismissed = true;
      });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isPhone = context.isPhone, isLandscape = size.width > size.height;
    final isFullscreen = widget.canRotate && !widget.isLocked && (_isRequested || (isPhone && isLandscape));
    _apply(_orientationsFor(isPhone: isPhone, isLandscape: isLandscape), isFullscreen: isFullscreen);
    if (!isFullscreen) return widget.builder(context, _enterFullscreen);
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
