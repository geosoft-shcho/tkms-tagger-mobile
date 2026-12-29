import 'package:fluent_ui/fluent_ui.dart';

import '../../navigation/app_coordinator.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 앱 전체를 오가는 메뉴. 세로로 든 화면은 아래에, 가로로 든 화면은 왼쪽에 둔다.
class AppMenuBar extends StatelessWidget {
  static const double _ITEM_HEIGHT = 60;
  static const double _ITEM_MAX_WIDTH = 168;
  static const double _SIDE_WIDTH = 88;
  static const double _PHONE_SIDE_WIDTH = 72;
  static const Size _PILL = Size(56, 28);
  static const double _DISABLED_OPACITY = 0.45;

  final AppMenu current;

  /// 아직 다 보내지 못한 인터뷰 수
  final int transferCount;
  final bool hasFailure;

  /// 바로 위에 강조 버튼 줄이 있으면 나눔선을 겹쳐 두지 않는다.
  final bool hasBorder;

  /// 녹화 중에는 null이며 흐리게 보인다.
  final ValueChanged<AppMenu>? onTap;

  const AppMenuBar({
    super.key,
    required this.current,
    required this.transferCount,
    required this.hasFailure,
    required this.hasBorder,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape = context.isLandscape;
    final line = BorderSide(color: context.palette.line, width: AppSizes.BORDER);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '앱 메뉴',
      child: Container(
        width: isLandscape ? (context.isPhone ? _PHONE_SIDE_WIDTH : _SIDE_WIDTH) : null,
        height: isLandscape ? double.infinity : null,
        padding: EdgeInsets.symmetric(
          horizontal: AppSizes.GAP_XS,
          vertical: isLandscape ? AppSizes.GAP_S : AppSizes.GAP_XS,
        ),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: hasBorder ? (isLandscape ? Border(right: line) : Border(top: line)) : null,
        ),
        child: Opacity(
          opacity: onTap == null ? _DISABLED_OPACITY : 1,
          child: isLandscape
              ? SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.GAP_L,
                    children: [for (final menu in AppMenu.values) _buildItem(context, menu)],
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final menu in AppMenu.values)
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: _ITEM_MAX_WIDTH),
                          child: _buildItem(context, menu),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, AppMenu menu) {
    final palette = context.palette;
    final isCurrent = menu == current;
    final color = isCurrent ? palette.primary : palette.sub;
    final count = menu == AppMenu.transfer ? transferCount : 0;
    final handleTap = onTap == null ? null : () => onTap!(menu);
    return Semantics(
      container: true,
      button: true,
      enabled: handleTap != null,
      selected: isCurrent,
      label: count > 0 ? '${menu.label}, 남은 인터뷰 $count개${hasFailure ? ', 실패 있음' : ''}' : menu.label,
      onTap: handleTap,
      excludeSemantics: true,
      child: HoverButton(
        onPressed: handleTap,
        builder: (context, states) => Container(
          constraints: const BoxConstraints(minHeight: _ITEM_HEIGHT),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSizes.GAP_XS,
            children: [
              Container(
                width: _PILL.width,
                height: _PILL.height,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isCurrent ? palette.primarySoft : null,
                  borderRadius: BorderRadius.circular(AppSizes.RADIUS_FULL),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(menu.icon, color: color, size: AppSizes.ICON_S),
                    if (count > 0) Positioned(left: 14, top: -7, child: CountBadge(count, isError: hasFailure)),
                  ],
                ),
              ),
              Text(
                menu.label,
                textAlign: TextAlign.center,
                style: context.navStyle.copyWith(
                  color: color,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
