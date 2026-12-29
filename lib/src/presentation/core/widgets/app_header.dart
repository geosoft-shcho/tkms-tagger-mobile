import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 메뉴 첫 화면의 맨 위 줄: 로고, 화면 이름
class AppHeader extends StatelessWidget {
  static const double LOGO_SIZE = 32;

  final String title;

  const AppHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) => _HeaderBar(
        hasBorder: true,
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
          Expanded(child: _HeaderTitle(title)),
        ],
      );
}

/// 인터뷰 화면의 맨 위 줄: 목록으로, 인터뷰 제목, 메뉴. 가로로 든 폰에서는 단계 탭도 이 줄에 둔다.
class InterviewHeader extends StatelessWidget {
  static const double _TABS_WIDTH = 330;

  final String title;
  final VoidCallback onTapHome;
  final VoidCallback? onTapMenu;
  final Widget? tabs;

  const InterviewHeader({
    super.key,
    required this.title,
    required this.onTapHome,
    required this.onTapMenu,
    this.tabs,
  });

  @override
  Widget build(BuildContext context) => _HeaderBar(
        hasBorder: tabs != null,
        children: [
          IconAction(icon: FluentIcons.chevron_left, name: '목록으로', hasFill: false, onPressed: onTapHome),
          Expanded(child: _HeaderTitle(title)),
          if (tabs != null) SizedBox(width: _TABS_WIDTH, child: tabs),
          IconAction(icon: FluentIcons.more_vertical, name: '인터뷰 메뉴', hasFill: false, onPressed: onTapMenu),
        ],
      );
}

class _HeaderBar extends StatelessWidget {
  static const double _HEIGHT = 60;
  static const double _PHONE_LANDSCAPE_HEIGHT = 52;

  final bool hasBorder;
  final List<Widget> children;

  const _HeaderBar({required this.hasBorder, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: context.isPhoneLandscape ? _PHONE_LANDSCAPE_HEIGHT : _HEIGHT),
        padding: EdgeInsets.symmetric(
          horizontal: AppSizes.SCREEN_PADDING,
          vertical: context.isPhoneLandscape ? 0 : AppSizes.GAP_XS,
        ),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: hasBorder
              ? Border(bottom: BorderSide(color: context.palette.line, width: AppSizes.BORDER))
              : null,
        ),
        child: Row(spacing: AppSizes.GAP_M, children: children),
      );
}

class _HeaderTitle extends StatelessWidget {
  final String title;

  const _HeaderTitle(this.title);

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.typography.bodyLarge),
      );
}
