import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/net_condition.dart';
import '../net_condition_texts.dart';
import '../themes/app_theme.dart';

/// 통신에 문제가 있을 때만 제목 아래에 나오는 띠. 정상일 때는 빈 공간도 남기지 않는다.
class NetBanner extends StatelessWidget {
  final NetCondition condition;
  final int pendingCount;
  final VoidCallback onTap;

  const NetBanner({super.key, required this.condition, required this.pendingCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final texts = NetConditionTexts.of(condition);
    if (texts == null) return const SizedBox.shrink();
    final palette = context.palette;
    final (foreground, background, icon) = switch (condition) {
      _ when texts.isWarning => (palette.recording, palette.recordingSoft, FluentIcons.warning),
      NetCondition.recovering => (palette.success, palette.successSoft, FluentIcons.completed_solid),
      _ => (palette.warning, palette.warningSoft, FluentIcons.info),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.SCREEN_PADDING, AppSizes.GAP_S, AppSizes.SCREEN_PADDING, AppSizes.GAP_S),
      child: Semantics(
        liveRegion: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.TOUCH, minWidth: double.infinity),
          child: Button(
            onPressed: onTap,
            style: palette.createButtonStyle(fill: background, foreground: foreground, borderColor: foreground),
            child: Row(
              spacing: AppSizes.GAP_M,
              children: [
                Icon(icon, size: AppSizes.ICON_S, color: foreground),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(texts.title, style: context.typography.bodyStrong!.copyWith(color: foreground)),
                      Text(
                        NetConditionTexts.detailOf(condition, pendingCount),
                        style: context.typography.caption!.copyWith(color: palette.ink),
                      ),
                    ],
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
