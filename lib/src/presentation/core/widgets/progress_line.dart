import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

/// 0~1 진행 막대
class ProgressLine extends StatelessWidget {
  final double value;

  const ProgressLine(this.value, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '진행률',
        value: '${(value * 100).round()}%',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_FULL),
          child: Container(
            height: AppSizes.GAP_S,
            color: context.palette.line,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value.clamp(0, 1).toDouble(),
              heightFactor: 1,
              child: ColoredBox(color: context.palette.primary),
            ),
          ),
        ),
      );
}
