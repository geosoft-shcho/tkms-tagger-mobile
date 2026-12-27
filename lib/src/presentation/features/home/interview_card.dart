import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/interview.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/surface_card.dart';

/// 목록의 한 줄 = 인터뷰 하나. 파일이 하나든 여럿이든 같은 모양이다.
class InterviewCard extends StatelessWidget {
  final Interview interview;
  final String statusText;
  final bool isSelecting;

  /// 고른 순서(1부터). 고르지 않았으면 0
  final int pickedOrder;
  final String? blockedReason;
  final VoidCallback onTap;
  final VoidCallback onTapMenu;

  const InterviewCard({
    super.key,
    required this.interview,
    required this.statusText,
    required this.isSelecting,
    required this.pickedOrder,
    required this.blockedReason,
    required this.onTap,
    required this.onTapMenu,
  });

  @override
  Widget build(BuildContext context) => SurfaceCard(
        padding: EdgeInsets.zero,
        isHighlighted: pickedOrder > 0,
        child: Row(
          children: [
            Expanded(child: _buildOpenArea(context)),
            if (!isSelecting)
              IconAction(
                icon: FluentIcons.more_vertical,
                name: '${interview.displayName} 메뉴',
                hasFill: false,
                onPressed: onTapMenu,
              ),
          ],
        ),
      );

  Widget _buildOpenArea(BuildContext context) => Semantics(
        button: true,
        enabled: blockedReason == null,
        toggled: isSelecting ? pickedOrder > 0 : null,
        child: HoverButton(
          onPressed: blockedReason == null ? onTap : null,
          builder: (context, states) => Opacity(
            opacity: blockedReason == null ? 1 : 0.55,
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.GAP_M),
              child: Row(
                spacing: AppSizes.GAP_M,
                children: [
                  if (isSelecting) _PickMark(pickedOrder),
                  _Thumbnails(interview),
                  Expanded(child: _buildTexts(context)),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _buildTexts(BuildContext context) {
    final info = interview.info;
    final caption = context.typography.caption!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 2,
      children: [
        Text(
          interview.displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodyStrong!.copyWith(height: 1.3),
        ),
        if (interview.hasMultipleFiles)
          Text('파일 ${interview.files.length}개 · ${interview.typeSummary}', style: caption),
        Text(
          [
            info.interviewees.isEmpty ? '답변자 미지정' : info.interviewees.join(', '),
            ...info.tags,
          ].join(' '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: caption,
        ),
        const SizedBox(height: AppSizes.GAP_XS),
        StatusBadge.interview(interview.status, label: statusText),
        if (blockedReason != null) Text(blockedReason!, style: caption),
      ],
    );
  }
}

class _PickMark extends StatelessWidget {
  final int order;

  const _PickMark(this.order);

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: order > 0 ? context.palette.primary : null,
          border: Border.all(
            color: order > 0 ? context.palette.primary : context.palette.lineStrong,
            width: AppSizes.BORDER_STRONG,
          ),
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
        ),
        child: order > 0
            ? Text(
                '$order',
                textScaler: TextScaler.noScaling,
                style: context.typography.bodyStrong!.copyWith(color: context.palette.onPrimary),
              )
            : null,
      );
}

/// 앞의 3개를 겹쳐 놓고 넘치면 `+2`를 붙인다.
class _Thumbnails extends StatelessWidget {
  static const int MAX_COUNT = 3;
  static const double _SINGLE_SIZE = 56;
  static const double _STACKED_SIZE = 36;
  static const double _STACKED_STEP = 25;
  static const double _STACKED_ICON = 16;

  final Interview interview;

  const _Thumbnails(this.interview);

  @override
  Widget build(BuildContext context) {
    final files = interview.files;
    if (files.length == 1) {
      return _buildTile(context, _SINGLE_SIZE, [
        Icon(files.first.type.icon, size: AppSizes.ICON_S, color: context.palette.primary),
        Text(files.first.type.label, textScaler: TextScaler.noScaling, style: context.labelStyle),
      ]);
    }
    final hiddenCount = files.length - MAX_COUNT;
    final tiles = [
      for (final file in files.take(MAX_COUNT)) 
        [Icon(file.type.icon, size: _STACKED_ICON, color: context.palette.primary)],
      if (hiddenCount > 0)
        [Text('+$hiddenCount', textScaler: TextScaler.noScaling, style: context.typography.bodyStrong)],
    ];
    return SizedBox(
      width: _STACKED_SIZE + _STACKED_STEP * (tiles.length - 1),
      height: _SINGLE_SIZE,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          for (final (index, tile) in tiles.indexed)
            Positioned(left: index * _STACKED_STEP, child: _buildTile(context, _STACKED_SIZE, tile)),
        ],
      ),
    );
  }

  Widget _buildTile(BuildContext context, double size, List<Widget> children) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.palette.primarySoft,
          border: Border.all(color: context.palette.surface, width: AppSizes.BORDER_STRONG),
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 2, children: children),
      );
}
