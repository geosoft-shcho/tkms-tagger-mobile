import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 업무 화면 4개가 함께 쓰는 맨 위 줄. 녹화 중에는 잘못 누르지 않게 아이콘을 숨긴다.
class AppHeader extends StatelessWidget {
  static const double HEIGHT = 60;
  static const double LOGO_SIZE = 32;

  final String title;
  final String userName;
  final List<Widget> actions;
  final bool isRecording;
  final VoidCallback onTapAccount;

  const AppHeader({
    super.key,
    required this.title,
    required this.userName,
    required this.onTapAccount,
    this.actions = const [],
    this.isRecording = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: HEIGHT),
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.SCREEN_PADDING, vertical: AppSizes.GAP_XS),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: Border(bottom: BorderSide(color: context.palette.line, width: AppSizes.BORDER)),
        ),
        child: Row(
          spacing: AppSizes.GAP_M,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
              child: Image.asset(
                'assets/logo/app_icon.png',
                width: LOGO_SIZE,
                height: LOGO_SIZE,
                cacheWidth: 128,
                excludeFromSemantics: true,
              ),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TKMS Tagger', style: context.labelStyle.copyWith(color: context.palette.sub)),
                    Text(title, style: context.typography.bodyLarge),
                  ],
                ),
              ),
            ),
            if (!isRecording) ...[
              ...actions,
              IconAction(
                icon: FluentIcons.contact,
                name: '계정: $userName',
                isRound: true,
                onPressed: onTapAccount,
              ),
            ],
          ],
        ),
      );
}
