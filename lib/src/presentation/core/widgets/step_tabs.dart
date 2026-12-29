import 'package:fluent_ui/fluent_ui.dart';

import '../../navigation/app_coordinator.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 인터뷰의 세 단계를 오가는 탭. 갈 수 없을 때도 눌리고, 이유를 알려준다.
class StepTabs extends StatelessWidget {
  static const List<AppStep> STEPS = [AppStep.metadata, AppStep.studio, AppStep.replay];
  static const double _INDICATOR_HEIGHT = 3;

  final AppStep current;
  final int answerCount;
  final ValueChanged<AppStep> onTap;

  /// 상단 줄 안에 놓으면 그 줄의 나눔선을 쓴다.
  final bool hasBorder;

  const StepTabs({
    super.key,
    required this.current,
    required this.answerCount,
    required this.onTap,
    this.hasBorder = true,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: '단계',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.palette.surface,
            border: hasBorder ? Border(bottom: BorderSide(color: context.palette.line, width: AppSizes.BORDER)) : null,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final step in STEPS) Expanded(child: _buildTab(context, step))],
            ),
          ),
        ),
      );

  Widget _buildTab(BuildContext context, AppStep step) {
    final palette = context.palette;
    final isCurrent = step == current;
    final count = step == AppStep.replay ? answerCount : 0;
    return Semantics(
      container: true,
      button: true,
      selected: isCurrent,
      label: count > 0 ? '${step.label}, 답변 $count건' : step.label,
      onTap: () => onTap(step),
      excludeSemantics: true,
      child: HoverButton(
        onPressed: () => onTap(step),
        builder: (context, states) => Container(
          constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_XS, vertical: AppSizes.GAP_S),
          // 고른 탭이 바뀌어도 글자가 밀리지 않게 밑줄을 위에 그린다.
          foregroundDecoration: BoxDecoration(
            border: isCurrent ? Border(bottom: BorderSide(color: palette.primary, width: _INDICATOR_HEIGHT)) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSizes.GAP_XS,
            children: [
              Flexible(
                child: Text(
                  step.label,
                  textAlign: TextAlign.center,
                  style: context.navStyle.copyWith(
                    color: isCurrent ? palette.primary : palette.sub,
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
              if (count > 0) CountBadge(count),
            ],
          ),
        ),
      ),
    );
  }
}
