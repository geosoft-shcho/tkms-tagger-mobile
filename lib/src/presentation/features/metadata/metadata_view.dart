import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/source_file.dart';
import '../../core/media/media_player.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/file_switcher.dart';
import '../../core/widgets/fullscreen_side_panel.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/media_frame.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/page_actions.dart';
import '../../core/widgets/player_controls.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/swipe_area.dart';
import '../../navigation/app_coordinator.dart';
import '../add_files/add_files_flow.dart';
import '../interview_edit/interview_edit_flow.dart';
import 'interviewee_picker.dart';
import 'metadata_view_model.dart';
import 'question_editor.dart';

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
        onTapMenu: () => showInterviewMenu(context),
        body: _buildBody(context, viewModel, onEnterFullscreen),
        footer: _buildFooter(context, viewModel),
      ),
    );
  }

  Widget _buildBody(BuildContext context, MetadataViewModel viewModel, VoidCallback onEnterFullscreen) {
    final source = [IntervieweePicker(viewModel), _buildSource(context, viewModel, onEnterFullscreen)];
    final editors = [QuestionEditor(viewModel), _buildInfo(context, viewModel)];
    Widget column(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_M,
          children: children,
        );
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
      child: MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH
          ? column([...source, ...editors])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.GAP_XL,
              children: [Expanded(child: column(source)), Expanded(child: column(editors))],
            ),
    );
  }

  /// 원본 하나와 파일 전환 줄. 줄이나 미리보기를 밀면 앞뒤 파일로 넘어간다.
  Widget _buildSource(BuildContext context, MetadataViewModel viewModel, VoidCallback onEnterFullscreen) {
    final file = viewModel.file, files = viewModel.interview!.files;
    final hasMultipleFiles = files.length > 1;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(hasMultipleFiles ? '원본 ${files.length}개' : '원본', style: context.typography.bodyStrong),
              ),
              if (hasMultipleFiles)
                LinkButton(label: '편집', onPressed: () => showFileList(context))
              else
                LinkButton(label: '파일 추가', onPressed: () => startAddFiles(context, isForOpenInterview: true)),
            ],
          ),
          if (hasMultipleFiles)
            FileSwitcher(
              index: viewModel.fileIndex,
              count: files.length,
              summary: '${file.type.label} · 질문 ${file.questions.length}개',
              onStep: viewModel.didStepFile,
              onOpenList: () => showFileList(context),
            ),
          SwipeArea(
            isEnabled: hasMultipleFiles && !viewModel.isZoomed,
            onStep: viewModel.didStepFile,
            child: _buildSkippable(viewModel, _buildFrame(viewModel, onEnterFullscreen: onEnterFullscreen)),
          ),
          if (file.type == MediaType.video) _buildPlayback(viewModel),
          if (file.type.isDocument)
            PageActions(
              type: file.type,
              page: viewModel.page,
              pageCount: viewModel.pageCount,
              onStep: viewModel.didTapPage,
            ),
          Text(
            '${hasMultipleFiles ? '${viewModel.fileIndex + 1}. ' : ''}${file.name}',
            style: context.typography.caption,
          ),
        ],
      ),
    );
  }

  /// 동영상의 왼쪽이나 오른쪽을 두 번 누르면 5초씩 옮긴다. 문서의 두 번 누르기는 확대다.
  Widget _buildSkippable(MetadataViewModel viewModel, Widget frame) {
    if (viewModel.file.type != MediaType.video) return frame;
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        onDoubleTapDown: (details) => viewModel.didTapSkip(
          details.localPosition.dx < constraints.maxWidth / 2 ? -MetadataViewModel.SKIP_MS : MetadataViewModel.SKIP_MS,
        ),
        onDoubleTap: () {},
        child: frame,
      ),
    );
  }

  Widget _buildPlayback(MetadataViewModel viewModel) => PlayerBuilder(
        slot: viewModel.slot,
        builder: (context, player) => PlaybackRow(
          player: player,
          onTapPlay: viewModel.didTapPlay,
          bar: SeekBar(
            positionMs: player?.positionMs ?? 0,
            durationMs: player?.durationMs ?? 0,
            onSeek: viewModel.didSeek,
          ),
        ),
      );

  Widget _buildPlayAction(MetadataViewModel viewModel, MediaPlayer? player) {
    final isPlaying = player?.isPlaying ?? false;
    return IconAction(
      icon: isPlaying ? FluentIcons.pause : FluentIcons.play,
      name: isPlaying ? '정지' : '재생',
      onPressed: player == null ? null : viewModel.didTapPlay,
    );
  }

  Widget _buildInfo(BuildContext context, MetadataViewModel viewModel) {
    final info = viewModel.interview!.info;
    final isComplete = info.title.trim().isNotEmpty && info.interviewer.trim().isNotEmpty;
    return SurfaceCard(
      isHighlighted: !isComplete,
      child: RowButton(
        title: '인터뷰 정보',
        detail: isComplete ? '${info.title} · 질문자 ${info.interviewer}' : '제목과 질문자를 입력하세요',
        detailColor: isComplete ? null : context.palette.recording,
        icon: FluentIcons.chevron_right,
        onPressed: () => showInterviewInfo(context),
      ),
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

  /// 가로 전체 화면의 재생 조작
  List<Widget> _buildFullscreenControls(MetadataViewModel viewModel) => [
        PlayerBuilder(
          slot: viewModel.slot,
          builder: (context, player) => ToolRow(
            children: [
              IconAction(
                icon: FluentIcons.double_chevron_left,
                name: '5초 뒤로',
                onPressed: player == null ? null : () => viewModel.didTapSkip(-MetadataViewModel.SKIP_MS),
              ),
              _buildPlayAction(viewModel, player),
              IconAction(
                icon: FluentIcons.double_chevron_right,
                name: '5초 앞으로',
                onPressed: player == null ? null : () => viewModel.didTapSkip(MetadataViewModel.SKIP_MS),
              ),
            ],
          ),
        ),
        PlayerBuilder(
          slot: viewModel.slot,
          builder: (context, player) => PlayerProgress(
            positionMs: player?.positionMs ?? 0,
            durationMs: player?.durationMs ?? 0,
          ),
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
        ..._buildFullscreenControls(viewModel),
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
      ],
    );
  }
}
