import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/source_file.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/file_list_dialog.dart';
import '../../core/widgets/file_switcher.dart';
import '../../core/widgets/fullscreen_side_panel.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/media_frame.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/page_actions.dart';
import '../../core/widgets/player_controls.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/swipe_area.dart';
import '../../core/widgets/tool_group.dart';
import '../../navigation/app_coordinator.dart';
import 'metadata_view_model.dart';
import 'question_editor.dart';
import 'shared_info_editor.dart';

/// S02. 인터뷰 준비. 한 번에 파일 하나를 미리보며 질문을 준비한다.
class MetadataView extends StatefulWidget {
  const MetadataView({super.key});

  @override
  State<MetadataView> createState() => _MetadataViewState();
}

class _MetadataViewState extends State<MetadataView> {
  final ScrollController _scrollController = ScrollController();
  String? _shownFileId;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 파일을 넘기면 맨 위의 미리보기부터 보이게 한다.
  void _scrollToTopOnFileChange(String fileId) {
    if (_shownFileId == fileId) return;
    _shownFileId = fileId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    });
  }

  Future<void> _handleOpenList(MetadataViewModel viewModel) async {
    final fileId = await showAppDialog<String>(
      context,
      (_) => FileListDialog(
        files: viewModel.interview!.files,
        currentFileId: viewModel.file.id,
        summaryOf: (file) =>
            '질문 ${file.questions.length}개${file.questions.any((q) => q.position != null) ? ' · 위치 연결 있음' : ''}',
      ),
    );
    if (fileId != null) viewModel.didSelectFile(fileId);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MetadataViewModel>();
    if (viewModel.interview == null) {
      return const ScreenFrame(step: AppStep.metadata, body: SizedBox.shrink());
    }
    _scrollToTopOnFileChange(viewModel.file.id);
    return OrientationGuard(
      isActive: viewModel.isActive,
      canRotate: viewModel.file.type == MediaType.video,
      fullscreenBuilder: (context, onExit) => _buildFullscreen(context, viewModel, onExit),
      builder: (context, onEnterFullscreen) => ScreenFrame(
        step: AppStep.metadata,
        body: _buildBody(context, viewModel, onEnterFullscreen),
        footer: _buildFooter(context, viewModel),
      ),
    );
  }

  Widget _buildBody(BuildContext context, MetadataViewModel viewModel, VoidCallback onEnterFullscreen) {
    final preview = [
      if (viewModel.interview!.hasMultipleFiles) _buildSwitcher(viewModel),
      _buildPreview(context, viewModel, onEnterFullscreen),
    ];
    final editors = [QuestionEditor(viewModel), SharedInfoEditor(viewModel)];
    Widget column(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.SCREEN_PADDING,
          children: children,
        );
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
      child: MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH
          ? column([...preview, ...editors])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.GAP_XL,
              children: [Expanded(child: column(preview)), Expanded(child: column(editors))],
            ),
    );
  }

  Widget _buildSwitcher(MetadataViewModel viewModel) => FileSwitcher(
        index: viewModel.fileIndex,
        count: viewModel.interview!.files.length,
        summary: '${viewModel.file.type.label} · 질문 ${viewModel.file.questions.length}개',
        onStep: viewModel.didStepFile,
        onOpenList: () => _handleOpenList(viewModel),
      );

  Widget _buildPreview(BuildContext context, MetadataViewModel viewModel, VoidCallback onEnterFullscreen) {
    final file = viewModel.file;
    final order = viewModel.interview!.hasMultipleFiles ? '${viewModel.fileIndex + 1}. ' : '';
    return ToolGroup(
      icon: file.type.icon,
      title: '미리보기',
      trailing: '$order${file.name}',
      semanticsLabel: '미리보기: ${file.name}',
      children: [
        SwipeArea(
          isEnabled: viewModel.interview!.hasMultipleFiles && !viewModel.isZoomed,
          onStep: viewModel.didStepFile,
          child: _buildFrame(viewModel, onEnterFullscreen: onEnterFullscreen),
        ),
        if (file.type == MediaType.video) ..._buildVideoControls(viewModel, hasLabels: true),
        if (file.type.isDocument)
          ToolRow(
            children: buildPageActions(
              context,
              type: file.type,
              page: viewModel.page,
              pageCount: viewModel.pageCount,
              onStep: viewModel.didTapPage,
            ),
          ),
      ],
    );
  }

  Widget _buildFrame(MetadataViewModel viewModel, {VoidCallback? onEnterFullscreen}) => MediaFrame(
        file: viewModel.file,
        path: viewModel.filePath,
        slot: viewModel.slot,
        page: viewModel.page,
        onPageCount: viewModel.didLoadPageCount,
        onZoomChanged: viewModel.didChangeZoom,
        onEnterFullscreen: onEnterFullscreen,
        isExpanded: onEnterFullscreen == null,
      );

  List<Widget> _buildVideoControls(MetadataViewModel viewModel, {required bool hasLabels}) => [
        PlayerBuilder(
          slot: viewModel.slot,
          builder: (context, player) => PlayerProgress(
            positionMs: player?.positionMs ?? 0,
            durationMs: player?.durationMs ?? 0,
          ),
        ),
        PlayerBuilder(
          slot: viewModel.slot,
          builder: (context, player) {
            final isPlaying = player?.isPlaying ?? false;
            final playName = isPlaying ? '정지' : '재생';
            return ToolRow(
              children: [
                IconAction(
                  icon: isPlaying ? FluentIcons.pause : FluentIcons.play,
                  name: playName,
                  label: hasLabels ? playName : null,
                  onPressed: player == null ? null : viewModel.didTapPlay,
                ),
                IconAction(
                  icon: FluentIcons.double_chevron_left,
                  name: '5초 뒤로',
                  label: hasLabels ? '5초 뒤로' : null,
                  onPressed: player == null ? null : () => viewModel.didTapSkip(-MetadataViewModel.SKIP_MS),
                ),
                IconAction(
                  icon: FluentIcons.double_chevron_right,
                  name: '5초 앞으로',
                  label: hasLabels ? '5초 앞으로' : null,
                  onPressed: player == null ? null : () => viewModel.didTapSkip(MetadataViewModel.SKIP_MS),
                ),
              ],
            );
          },
        ),
      ];

  Widget _buildFooter(BuildContext context, MetadataViewModel viewModel) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Text(viewModel.startSummary, style: context.typography.caption),
          PrimaryButton(label: '인터뷰 시작', onPressed: viewModel.canStart ? viewModel.didTapStart : null),
        ],
      );

  Widget _buildFullscreen(BuildContext context, MetadataViewModel viewModel, VoidCallback onExit) {
    final files = viewModel.interview!.files;
    final order = files.length > 1 ? '${viewModel.fileIndex + 1}. ' : '';
    return FullscreenSidePanel(
      media: _buildFrame(viewModel),
      title: '$order${viewModel.file.name}',
      onExit: onExit,
      children: [
        ..._buildVideoControls(viewModel, hasLabels: false).reversed,
        if (files.length > 1)
          Wrap(
            spacing: AppSizes.GAP_S,
            runSpacing: AppSizes.GAP_S,
            children: [
              for (final (index, file) in files.indexed)
                IconAction(
                  icon: file.type.icon,
                  name: '${index + 1}. ${file.name} 미리보기',
                  isOn: file.id == viewModel.file.id,
                  onPressed: () => viewModel.didSelectFile(file.id),
                ),
            ],
          ),
        Text('질문 위치 연결은 세로 화면에서 합니다.', style: context.typography.caption),
      ],
    );
  }
}
