import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/media/media_player.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/page_actions.dart';
import '../../core/widgets/player_controls.dart';
import '../../core/widgets/progress_line.dart';
import '../../core/widgets/range_bar.dart';
import '../../core/widgets/tool_group.dart';
import 'studio_view_model.dart';

/// 지금 보고 있는 원본 파일에 대한 조작. 세로 화면과 전체 화면이 함께 쓴다.
class FileTools extends StatelessWidget {
  final StudioViewModel viewModel;

  const FileTools(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final file = viewModel.file;
    return ToolGroup(
      icon: file.type.icon,
      title: '파일 조작',
      trailing: file.name,
      semanticsLabel: '파일 조작: ${file.name}',
      children: [
        if (file.type == MediaType.video) _buildRange(),
        if (file.type.isDocument) ProgressLine(viewModel.page / viewModel.pageCount),
        PlayerBuilder(
          slot: viewModel.slot,
          builder: (context, player) => ToolRow(children: _buildMainActions(context, player)),
        ),
        if (viewModel.panel == StudioPanel.roi) _buildRoiPanel(),
        if (viewModel.panel == StudioPanel.range && file.type == MediaType.video) _buildRangePanel(),
      ],
    );
  }

  Widget _buildRange() => PlayerBuilder(
        slot: viewModel.slot,
        builder: (context, player) {
          final range = viewModel.range;
          if (player == null || range == null) return const SizedBox(height: RangeBar.HEIGHT);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RangeBar(
                range: range,
                positionMs: player.positionMs,
                canEditRange: !viewModel.isRecording,
                onRangeChanged: viewModel.didChangeRange,
                onSeek: viewModel.didSeek,
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSizes.GAP_S,
                children: [
                  Text('구간 ${formatTime(range.startMs)} ~ ${formatTime(range.endMs)}', style: context.timeStyle),
                  Text('${formatTime(player.positionMs)} / ${formatTime(player.durationMs)}', style: context.timeStyle),
                ],
              ),
            ],
          );
        },
      );

  List<Widget> _buildMainActions(BuildContext context, MediaPlayer? player) {
    final file = viewModel.file;
    final isPlaying = player?.isPlaying ?? false;
    return [
      if (file.type == MediaType.video) ...[
        IconAction(
          icon: isPlaying ? FluentIcons.pause : FluentIcons.play,
          name: isPlaying ? '정지' : '재생',
          label: isPlaying ? '정지' : '재생',
          onPressed: player == null ? null : viewModel.didTapPlay,
        ),
        IconAction(
          icon: FluentIcons.slider,
          name: '구간 조절',
          label: '구간 조절',
          isExpanded: viewModel.panel == StudioPanel.range,
          onPressed: player == null ? null : () => viewModel.didTapPanel(StudioPanel.range),
        ),
      ],
      if (file.type.isDocument)
        ...buildPageActions(
          context,
          type: file.type,
          page: viewModel.page,
          pageCount: viewModel.pageCount,
          onStep: viewModel.didTapPage,
        ),
      IconAction(
        icon: FluentIcons.edit,
        name: viewModel.rois.isEmpty ? '부위 표시' : '부위 표시, ${viewModel.rois.length}개',
        label: '부위 표시',
        count: viewModel.rois.length,
        isExpanded: viewModel.panel == StudioPanel.roi,
        onPressed: () => viewModel.didTapPanel(StudioPanel.roi),
      ),
    ];
  }

  Widget _buildRoiPanel() {
    final hasRois = viewModel.rois.isNotEmpty;
    return _ToolPanel(
      title: '부위 표시 도구',
      tailX: switch (viewModel.file.type) {
        MediaType.video => 5 / 6,
        MediaType.image => 1 / 2,
        MediaType.pdf || MediaType.text => 7 / 8,
      },
      rows: [
        [
          for (final (shape, icon, name) in const [
            (RoiShape.rect, FluentIcons.rectangle_shape, '박스'),
            (RoiShape.freehand, FluentIcons.inking_tool, '곡선'),
            (RoiShape.point, FluentIcons.poi, '핀'),
          ])
            IconAction(
              icon: icon,
              name: name,
              label: name,
              isOn: viewModel.tool == shape,
              onPressed: () => viewModel.didTapTool(shape),
            ),
        ],
        [
          IconAction(
            icon: FluentIcons.undo,
            name: '되돌리기',
            label: '되돌리기',
            onPressed: hasRois ? viewModel.didTapUndoRoi : null,
          ),
          IconAction(
            icon: FluentIcons.erase_tool,
            name: '모두 지우기',
            label: '모두 지우기',
            onPressed: hasRois ? viewModel.didTapClearRois : null,
          ),
          IconAction(
            icon: FluentIcons.accept,
            name: '표시 완료',
            label: '표시 완료',
            isFilled: true,
            onPressed: () => viewModel.didTapPanel(StudioPanel.roi),
          ),
        ],
      ],
    );
  }

  Widget _buildRangePanel() {
    final canEdit = viewModel.slot.player != null && viewModel.range != null;
    final rate = viewModel.rate == viewModel.rate.roundToDouble() ? viewModel.rate.toInt() : viewModel.rate;
    return _ToolPanel(
      title: '구간 조절 도구',
      tailX: 1 / 2,
      rows: [
        if (!viewModel.isRecording)
          [
            IconAction(
              icon: FluentIcons.trim_start,
              name: '여기부터',
              label: '여기부터',
              onPressed: canEdit ? viewModel.didTapRangeStart : null,
            ),
            IconAction(
              icon: FluentIcons.trim_end,
              name: '여기까지',
              label: '여기까지',
              onPressed: canEdit ? viewModel.didTapRangeEnd : null,
            ),
          ],
        [
          IconAction(
            icon: FluentIcons.rewind,
            name: '0.1초 뒤로',
            label: '0.1초 뒤로',
            onPressed: canEdit ? () => viewModel.didTapNudge(-1) : null,
          ),
          IconAction(
            icon: FluentIcons.fast_forward,
            name: '0.1초 앞으로',
            label: '0.1초 앞으로',
            onPressed: canEdit ? () => viewModel.didTapNudge(1) : null,
          ),
          IconAction(
            icon: FluentIcons.speed_high,
            name: '재생 속도 $rate배',
            label: '속도 $rate×',
            onPressed: canEdit ? viewModel.didTapRate : null,
          ),
          IconAction(
            icon: FluentIcons.repeat_all,
            name: '구간 반복',
            label: '반복',
            isOn: viewModel.isLooping,
            onPressed: viewModel.didTapLoop,
          ),
        ],
      ],
    );
  }
}

/// 누른 버튼을 꼬리로 가리키는 상세 도구 패널
class _ToolPanel extends StatelessWidget {
  static const double _TAIL_SIZE = 14;

  final String title;

  /// 꼬리의 가로 위치(0~1)
  final double tailX;
  final List<List<Widget>> rows;

  const _ToolPanel({required this.title, required this.tailX, required this.rows});

  @override
  Widget build(BuildContext context) {
    final border = BorderSide(color: context.palette.primary, width: AppSizes.BORDER_STRONG);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSizes.GAP_M),
            decoration: BoxDecoration(
              color: context.palette.surface,
              border: Border.fromBorderSide(border),
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.GAP_S,
              children: [
                Text(title, style: context.typography.bodyStrong),
                for (final row in rows) ToolRow(children: row),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: -_TAIL_SIZE / 2 + 1,
            child: Align(
              alignment: Alignment(tailX * 2 - 1, 0),
              child: Transform.rotate(
                angle: 0.785398,
                child: Container(
                  width: _TAIL_SIZE,
                  height: _TAIL_SIZE,
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    border: Border(left: border, top: border),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
