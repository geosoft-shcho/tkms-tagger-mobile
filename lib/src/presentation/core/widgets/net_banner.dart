import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/net_condition.dart';
import '../net_condition_texts.dart';
import '../themes/app_theme.dart';

/// 통신에 문제가 있을 때만 제목 아래에 나오는 띠. 정상일 때는 빈 공간도 남기지 않는다.
/// 가로로 든 폰에서는 본문이 보이도록 위아래 여백을 줄이고 자리가 되면 한 줄에 쓴다.
class NetBanner extends StatelessWidget {
  final NetCondition condition;
  final int pendingCount;

  /// 전송 화면에서는 이미 현황을 보고 있어, 서버를 다시 확인할 때만 누를 수 있다.
  final VoidCallback? onTap;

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
    final isPhoneLandscape = context.isPhoneLandscape;
    final textWidgets = [
      Text(texts.title, style: context.typography.bodyStrong!.copyWith(color: foreground)),
      Text(
        NetConditionTexts.detailOf(condition, pendingCount),
        style: context.typography.caption!.copyWith(color: palette.ink),
      ),
    ];
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSizes.SCREEN_PADDING,
        vertical: isPhoneLandscape ? AppSizes.GAP_XS : AppSizes.GAP_S,
      ),
      child: Semantics(
        liveRegion: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.TOUCH, minWidth: double.infinity),
          child: Button(
            onPressed: onTap,
            style: palette.createButtonStyle(
              fill: background,
              disabledFill: background,
              foreground: foreground,
              borderColor: foreground,
            ),
            child: Row(
              spacing: AppSizes.GAP_M,
              children: [
                Icon(icon, size: AppSizes.ICON_S, color: foreground),
                Expanded(
                  child: isPhoneLandscape
                      ? Wrap(
                          spacing: AppSizes.GAP_M,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: textWidgets,
                        )
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: textWidgets),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
