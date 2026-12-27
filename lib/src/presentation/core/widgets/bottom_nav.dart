import 'package:fluent_ui/fluent_ui.dart';

import '../../navigation/app_coordinator.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 업무 화면 4개를 오가는 하단 메뉴. 갈 수 없을 때도 눌리고, 이유를 알려준다.
class BottomNav extends StatelessWidget {
  static const double HEIGHT = 64;
  static const Size _PILL = Size(56, 30);
  static const double DIMMED_OPACITY = 0.55;

  final AppStep current;
  final int answerCount;
  final bool hasOpenInterview;
  final ValueChanged<AppStep> onTap;

  const BottomNav({
    super.key,
    required this.current,
    required this.answerCount,
    required this.hasOpenInterview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: '단계',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.palette.surface,
            border: Border(top: BorderSide(color: context.palette.line, width: AppSizes.BORDER)),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final step in AppStep.values) Expanded(child: _buildItem(context, step))],
            ),
          ),
        ),
      );

  Widget _buildItem(BuildContext context, AppStep step) {
    final isCurrent = step == current;
    final count = step == AppStep.replay ? answerCount : 0;
    final color = isCurrent ? context.palette.primary : context.palette.sub;
    return Semantics(
      container: true,
      button: true,
      selected: isCurrent,
      label: count > 0 ? '${step.label}, 답변 $count건' : step.label,
      onTap: () => onTap(step),
      excludeSemantics: true,
      child: HoverButton(
        onPressed: () => onTap(step),
        builder: (context, states) => Opacity(
          opacity: step == AppStep.home || hasOpenInterview ? 1 : DIMMED_OPACITY,
          child: Container(
            constraints: const BoxConstraints(minHeight: HEIGHT),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: AppSizes.GAP_XS,
              children: [
                AnimatedContainer(
                  duration: FluentTheme.of(context).fastAnimationDuration,
                  width: _PILL.width,
                  height: _PILL.height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrent ? context.palette.primarySoft : context.palette.surface,
                    borderRadius: BorderRadius.circular(AppSizes.RADIUS_FULL),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(step.icon, color: color, size: AppSizes.ICON_S),
                      if (count > 0) Positioned(left: 14, top: -7, child: CountBadge(count)),
                    ],
                  ),
                ),
                Text(
                  step.label,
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
      ),
    );
  }
}
