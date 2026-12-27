import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 가로 전체 화면: 왼쪽에 원본, 오른쪽 단에 조작. 넘치면 오른쪽 단만 스크롤한다.
class FullscreenSidePanel extends StatelessWidget {
  static const double PHONE_WIDTH = 270;
  static const double TABLET_WIDTH = 340;

  final Widget media;
  final String title;
  final VoidCallback onExit;
  final List<Widget> children;

  const FullscreenSidePanel({
    super.key,
    required this.media,
    required this.title,
    required this.onExit,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: media),
          SizedBox(
            width: context.isPhone ? PHONE_WIDTH : TABLET_WIDTH,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.GAP_M),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.GAP_M,
                children: [
                  Row(
                    spacing: AppSizes.GAP_S,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodyStrong,
                        ),
                      ),
                      ExitFullscreenAction(onExit: onExit),
                    ],
                  ),
                  ...children,
                ],
              ),
            ),
          ),
        ],
      );
}

class ExitFullscreenAction extends StatelessWidget {
  final VoidCallback onExit;

  const ExitFullscreenAction({super.key, required this.onExit});

  @override
  Widget build(BuildContext context) => IconAction(
        icon: FluentIcons.back_to_window,
        name: context.isPhone ? '세로 화면으로 돌아가기' : '전체 화면 끝내기',
        onPressed: onExit,
      );
}
