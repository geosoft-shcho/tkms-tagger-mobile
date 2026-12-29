import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/page_actions.dart';
import '../../core/widgets/player_controls.dart';
import '../../core/widgets/range_bar.dart';
import 'studio_view_model.dart';

/// 원본 바로 아래의 조작: 재생 줄이나 쪽 넘기기, 그리고 도구를 여는 버튼
class FileTools extends StatelessWidget {
  final StudioViewModel viewModel;

  const FileTools(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final file = viewModel.file;
    final isVideo = file.type == MediaType.video;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_S,
      children: [
        if (isVideo) _buildPlayback(),
        if (file.type.isDocument)
          PageActions(
            type: file.type,
            page: viewModel.page,
            pageCount: viewModel.pageCount,
            onStep: viewModel.didTapPage,
          ),
        ToolRow(children: [if (isVideo) _buildRangeButton(), _buildRoiButton()]),
      ],
    );
  }

  Widget _buildPlayback() => PlayerBuilder(
        slot: viewModel.slot,
        builder: (context, player) {
          final range = viewModel.range;
          return PlaybackRow(
            player: player,
            onTapPlay: viewModel.didTapPlay,
            bar: player == null || range == null
                ? const SizedBox(height: RangeBar.HEIGHT)
                : RangeBar(
                    range: range,
                    positionMs: player.positionMs,
                    canEditRange: !viewModel.isRecording,
                    onRangeChanged: viewModel.didChangeRange,
                    onSeek: viewModel.didSeek,
                  ),
          );
        },
      );

  Widget _buildRangeButton() {
    final range = viewModel.range;
    return PickerButton(
      icon: FluentIcons.slider,
      name: '구간 조절',
      label: range == null ? '구간' : '구간 ${formatTime(range.startMs)}~${formatTime(range.endMs)}',
      isExpanded: viewModel.panel == StudioPanel.range,
      onPressed: range == null ? null : () => viewModel.didTapPanel(StudioPanel.range),
    );
  }

  Widget _buildRoiButton() => PickerButton(
        icon: FluentIcons.edit,
        name: '부위 표시',
        label: viewModel.rois.isEmpty ? '부위 표시' : '부위 표시 ${viewModel.rois.length}',
        isExpanded: viewModel.panel == StudioPanel.roi,
        onPressed: () => viewModel.didTapPanel(StudioPanel.roi),
      );
}

/// 열어 둔 도구. 닫혀 있으면 아무것도 그리지 않는다.
class ToolPanel extends StatelessWidget {
  final StudioViewModel viewModel;

  const ToolPanel(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final isRange = viewModel.panel == StudioPanel.range;
    if (viewModel.panel == null || (isRange && viewModel.file.type != MediaType.video)) return const SizedBox.shrink();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: isRange ? '구간 조절 도구' : '부위 표시 도구',
      child: Container(
        padding: const EdgeInsets.all(AppSizes.GAP_M),
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: Border.all(color: context.palette.primary, width: AppSizes.BORDER_STRONG),
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_L),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_S,
          children: [for (final row in isRange ? _buildRangeRows() : _buildRoiRows()) ToolRow(children: row)],
        ),
      ),
    );
  }

  List<List<Widget>> _buildRoiRows() {
    final hasRois = viewModel.rois.isNotEmpty;
    return [
      [
        for (final (shape, icon, name) in const [
          (RoiShape.rect, FluentIcons.rectangle_shape, '박스'),
          (RoiShape.freehand, FluentIcons.inking_tool, '곡선'),
          (RoiShape.point, FluentIcons.poi, '핀'),
        ])
          ChoiceButton(
            icon: icon,
            label: name,
            isOn: viewModel.tool == shape,
            onPressed: () => viewModel.didTapTool(shape),
          ),
      ],
      [
        ChoiceButton(icon: FluentIcons.undo, label: '되돌리기', onPressed: hasRois ? viewModel.didTapUndoRoi : null),
        ChoiceButton(
          icon: FluentIcons.erase_tool,
          label: '모두 지우기',
          onPressed: hasRois ? viewModel.didTapClearRois : null,
        ),
      ],
    ];
  }

  List<List<Widget>> _buildRangeRows() {
    final canEdit = viewModel.slot.player != null && viewModel.range != null;
    final rate = viewModel.rate == viewModel.rate.roundToDouble() ? viewModel.rate.toInt() : viewModel.rate;
    return [
      if (!viewModel.isRecording)
        [
          ChoiceButton(
            icon: FluentIcons.trim_start,
            label: '여기부터',
            onPressed: canEdit ? viewModel.didTapRangeStart : null,
          ),
          ChoiceButton(
            icon: FluentIcons.trim_end,
            label: '여기까지',
            onPressed: canEdit ? viewModel.didTapRangeEnd : null,
          ),
        ],
      [
        ChoiceButton(
          icon: FluentIcons.rewind,
          label: '0.1초 뒤로',
          onPressed: canEdit ? () => viewModel.didTapNudge(-1) : null,
        ),
        ChoiceButton(
          icon: FluentIcons.fast_forward,
          label: '0.1초 앞으로',
          onPressed: canEdit ? () => viewModel.didTapNudge(1) : null,
        ),
      ],
      [
        ChoiceButton(
          icon: FluentIcons.speed_high,
          label: '속도 $rate×',
          onPressed: canEdit ? viewModel.didTapRate : null,
        ),
        ChoiceButton(
          icon: FluentIcons.repeat_all,
          label: '반복',
          isOn: viewModel.isLooping,
          onPressed: viewModel.didTapLoop,
        ),
      ],
    ];
  }
}
