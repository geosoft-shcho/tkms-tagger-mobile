import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

import '../themes/app_theme.dart';
import '../widgets/app_buttons.dart';
import 'screen_orientations.dart';

enum PreviewDevice {
  phone('폰', Size(412, 915)),
  tablet('태블릿', Size(800, 1280));

  final String label;

  /// 세로로 들었을 때의 크기
  final Size size;

  const PreviewDevice(this.label, this.size);
}

/// 웹 개발용. 넓은 브라우저 창에서 앱을 폰이나 태블릿 크기의 틀에 넣어 보여준다.
class DevicePreview extends StatefulWidget {
  final Widget child;

  const DevicePreview({super.key, required this.child});

  @override
  State<DevicePreview> createState() => _DevicePreviewState();
}

class _DevicePreviewState extends State<DevicePreview> {
  /// 창 크기가 바뀌어 틀이 생기거나 없어져도 앱의 상태를 지킨다.
  final GlobalKey _childKey = GlobalKey();
  PreviewDevice _device = PreviewDevice.phone;
  bool _isLandscape = false;

  @override
  void initState() {
    super.initState();
    previewOrientations.addListener(_handleOrientations);
  }

  @override
  void dispose() {
    previewOrientations.removeListener(_handleOrientations);
    super.dispose();
  }

  bool _isAllowed({required bool isLandscape}) {
    final orientations = previewOrientations.value;
    if (orientations.isEmpty) return true;
    return orientations.any(
      (o) => isLandscape == (o == DeviceOrientation.landscapeLeft || o == DeviceOrientation.landscapeRight),
    );
  }

  void _handleOrientations() => setState(() {
        if (!_isAllowed(isLandscape: _isLandscape)) _isLandscape = !_isLandscape;
      });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    if (media.size.width < AppSizes.MEDIUM_WIDTH) return child;
    final size = _isLandscape ? _device.size.flipped : _device.size;
    return FluentTheme(
      data: createAppTheme(media.platformBrightness),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) => ColoredBox(
            color: context.palette.neutralSoft,
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.GAP_M),
              child: Column(
                spacing: AppSizes.GAP_M,
                children: [
                  // 앱보다 먼저 포커스를 받지 않게 한다.
                  ExcludeFocus(child: _buildToolbar()),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          border: Border.all(color: context.palette.lineStrong, width: AppSizes.BORDER_STRONG),
                          borderRadius: BorderRadius.circular(AppSizes.GAP_XL),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppSizes.GAP_XL),
                          child: SizedBox.fromSize(
                            size: size,
                            child: MediaQuery(
                              data: media.copyWith(
                                size: size,
                                padding: EdgeInsets.zero,
                                viewPadding: EdgeInsets.zero,
                                viewInsets: EdgeInsets.zero,
                              ),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSizes.GAP_S,
        children: [
          for (final device in PreviewDevice.values)
            ChoiceButton(
              label: device.label,
              isOn: device == _device,
              onPressed: () => setState(() => _device = device),
            ),
          ChoiceButton(
            label: '회전',
            icon: FluentIcons.rotate,
            onPressed: _isAllowed(isLandscape: !_isLandscape)
                ? () => setState(() => _isLandscape = !_isLandscape)
                : null,
          ),
        ],
      );
}
