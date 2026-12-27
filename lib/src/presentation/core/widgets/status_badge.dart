import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/interview.dart';
import '../themes/app_theme.dart';

enum StatusTone { neutral, primary, success, warning, danger }

/// 상태를 아이콘, 글자, 옅은 바탕으로 함께 보여준다. 색만으로 구분하지 않는다.
class StatusBadge extends StatelessWidget {
  final IconData? icon;
  final String label;
  final StatusTone tone;

  const StatusBadge({super.key, required this.label, this.icon, this.tone = StatusTone.neutral});

  /// [label]을 주면 상태 이름 대신 쓴다(`준비됨 · 서버`).
  StatusBadge.interview(InterviewStatus status, {super.key, String? label})
      : label = label ?? status.label,
        icon = switch (status) {
          InterviewStatus.unset => FluentIcons.circle_ring,
          InterviewStatus.ready => FluentIcons.accept,
          InterviewStatus.tagging => FluentIcons.edit,
          InterviewStatus.queued => FluentIcons.clock,
          InterviewStatus.sent => FluentIcons.completed_solid,
          InterviewStatus.failed => FluentIcons.warning,
        },
        tone = switch (status) {
          InterviewStatus.unset => StatusTone.neutral,
          InterviewStatus.ready || InterviewStatus.tagging => StatusTone.primary,
          InterviewStatus.queued => StatusTone.warning,
          InterviewStatus.sent => StatusTone.success,
          InterviewStatus.failed => StatusTone.danger,
        };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (foreground, background) = switch (tone) {
      StatusTone.neutral => (palette.sub, palette.neutralSoft),
      StatusTone.primary => (palette.primary, palette.primarySoft),
      StatusTone.success => (palette.success, palette.successSoft),
      StatusTone.warning => (palette.warning, palette.warningSoft),
      StatusTone.danger => (palette.recording, palette.recordingSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_S, vertical: AppSizes.GAP_XS),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppSizes.RADIUS_S)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.GAP_XS,
        children: [
          if (icon != null) Icon(icon, size: AppSizes.ICON_XS, color: foreground),
          Flexible(child: Text(label, style: context.labelStyle.copyWith(color: foreground))),
        ],
      ),
    );
  }
}
