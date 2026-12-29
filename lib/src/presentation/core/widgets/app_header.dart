import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 목록의 맨 위 줄: 로고, 화면 이름, 계정
class AppHeader extends StatelessWidget {
  static const double LOGO_SIZE = 32;

  final String title;
  final String userName;
  final VoidCallback onTapAccount;

  const AppHeader({super.key, required this.title, required this.userName, required this.onTapAccount});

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
          IconAction(
            icon: FluentIcons.contact,
            name: '계정: $userName',
            isRound: true,
            onPressed: onTapAccount,
          ),
        ],
      );
}

/// 인터뷰 화면의 맨 위 줄: 목록으로, 인터뷰 제목, 메뉴. 바로 아래에 단계 탭이 붙는다.
class InterviewHeader extends StatelessWidget {
  final String title;
  final VoidCallback onTapHome;
  final VoidCallback? onTapMenu;

  const InterviewHeader({super.key, required this.title, required this.onTapHome, required this.onTapMenu});

  @override
  Widget build(BuildContext context) => _HeaderBar(
        hasBorder: false,
        children: [
          IconAction(icon: FluentIcons.chevron_left, name: '목록으로', hasFill: false, onPressed: onTapHome),
          Expanded(child: _HeaderTitle(title)),
          IconAction(icon: FluentIcons.more_vertical, name: '인터뷰 메뉴', hasFill: false, onPressed: onTapMenu),
        ],
      );
}

class _HeaderBar extends StatelessWidget {
  static const double _HEIGHT = 60;

  final bool hasBorder;
  final List<Widget> children;

  const _HeaderBar({required this.hasBorder, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: _HEIGHT),
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.SCREEN_PADDING, vertical: AppSizes.GAP_XS),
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
