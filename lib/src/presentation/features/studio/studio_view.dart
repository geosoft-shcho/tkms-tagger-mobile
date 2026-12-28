import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/record_phase.dart';
import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/media/answer_recorder.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/file_list_dialog.dart';
import '../../core/widgets/file_switcher.dart';
import '../../core/widgets/fullscreen_side_panel.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/media_frame.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/swipe_area.dart';
import '../../core/widgets/tool_group.dart';
import '../../core/widgets/waveform_view.dart';
import '../../navigation/app_coordinator.dart';
import 'file_tools.dart';
import 'studio_dialogs.dart';
import 'studio_view_model.dart';

/// S03. 원본을 함께 보며 질문하고 답변을 녹화한다.
class StudioView extends StatelessWidget {
  const StudioView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudioViewModel>();
    if (viewModel.interview == null) {
      return const ScreenFrame(step: AppStep.studio, body: SizedBox.shrink());
    }
    return OrientationGuard(
      isActive: viewModel.isActive,
      canRotate: viewModel.file.type == MediaType.video,
      isLocked: viewModel.isRecording,
      fullscreenBuilder: (context, onExit) => _buildFullscreen(context, viewModel, onExit),
      builder: (context, onEnterFullscreen) => ScreenFrame(
        step: AppStep.studio,
        title: viewModel.isRecording ? (viewModel.isPaused ? '일시정지' : '녹화 중') : null,
        isRecording: viewModel.isRecording,
        body: _buildBody(context, viewModel, onEnterFullscreen),
        footer: _StudioFooter(viewModel),
      ),
    );
  }

  Widget _buildBody(BuildContext context, StudioViewModel viewModel, VoidCallback onEnterFullscreen) {
    final source = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.SCREEN_PADDING,
      children: [
        if (viewModel.fileCount > 1)
          FileSwitcher(
            index: viewModel.fileIndex,
            count: viewModel.fileCount,
            summary: '${viewModel.file.type.label} · ${_summaryOf(viewModel.file)}',
            isLocked: viewModel.isRecording,
            onStep: viewModel.didStepFile,
            onOpenList: () => _handleOpenList(context, viewModel),
          ),
        SwipeArea(
          isEnabled: viewModel.fileCount > 1 && !viewModel.isRecording && !viewModel.isDrawing && !viewModel.isZoomed,
          onStep: viewModel.didStepFile,
          child: _buildFrame(context, viewModel, onEnterFullscreen: onEnterFullscreen),
        ),
        FileTools(viewModel),
        if (viewModel.isRecording && viewModel.mode == RecordMode.audio)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
            child: SizedBox(
              height: 72,
              child: ValueListenableBuilder(
                valueListenable: viewModel.levels,
                builder: (context, levels, _) => WaveformView(levels: levels),
              ),
            ),
          ),
      ],
    );
    final question = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.SCREEN_PADDING,
      children: [
        _QuestionGroup(viewModel),
        if (!viewModel.isRecording || viewModel.hasMultipleInterviewees) _IntervieweeGroup(viewModel),
        if (viewModel.phase == RecordPhase.idle || viewModel.phase == RecordPhase.error) _ModeGroup(viewModel),
      ],
    );
    const padding = EdgeInsets.all(AppSizes.SCREEN_PADDING);
    if (MediaQuery.sizeOf(context).width < AppSizes.EXPANDED_WIDTH) {
      return SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.SCREEN_PADDING,
          children: [source, question],
        ),
      );
    }
    // 태블릿 가로에서는 원본과 질문을 나란히 두고 따로 스크롤한다.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 3, child: SingleChildScrollView(padding: padding, child: source)),
        Expanded(flex: 2, child: SingleChildScrollView(padding: padding, child: question)),
      ],
    );
  }

  Widget _buildFrame(BuildContext context, StudioViewModel viewModel, {VoidCallback? onEnterFullscreen}) {
    final isExpanded = onEnterFullscreen == null;
    final canShowPip = !isExpanded && viewModel.mode == RecordMode.videoAudio && !viewModel.isDrawing;
    final isLocked = viewModel.isRecording || viewModel.isDrawing;
    return MediaFrame(
      file: viewModel.file,
      path: viewModel.filePath,
      slot: viewModel.slot,
      page: viewModel.page,
      onPageCount: viewModel.didLoadPageCount,
      onZoomChanged: viewModel.didChangeZoom,
      rois: viewModel.rois,
      drawingTool: viewModel.isDrawing ? viewModel.tool : null,
      onDrawn: viewModel.didDrawRoi,
      onEnterFullscreen: isLocked ? null : onEnterFullscreen,
      isExpanded: isExpanded,
      pip: canShowPip ? _CameraPip(viewModel) : null,
      pipCorner: viewModel.pipCorner,
      overlays: [if (viewModel.isRecording) Positioned(left: AppSizes.GAP_S, top: AppSizes.GAP_S, child: _RecordingBadge(viewModel))],
    );
  }

  Widget _buildFullscreen(BuildContext context, StudioViewModel viewModel, VoidCallback onExit) =>
      FullscreenSidePanel(
        media: _buildFrame(context, viewModel),
        title: _positionTextOf(viewModel),
        onExit: onExit,
        children: [
          Text(viewModel.question, maxLines: 2, overflow: TextOverflow.ellipsis),
          FileTools(viewModel),
          Text(
            context.isPhone ? '녹화는 세로로 돌리면 시작할 수 있습니다.' : '녹화하려면 전체 화면을 끝내세요.',
            style: context.typography.caption,
          ),
        ],
      );

  Future<void> _handleOpenList(BuildContext context, StudioViewModel viewModel) async {
    final fileId = await showAppDialog<String>(
      context,
      (_) => FileListDialog(
        files: viewModel.interview!.files,
        currentFileId: viewModel.file.id,
        summaryOf: _summaryOf,
      ),
    );
    if (fileId != null) viewModel.didSelectFile(fileId);
  }

  static String _summaryOf(SourceFile file) {
    final remaining = file.remainingQuestionCount;
    return '${remaining > 0 ? '남은 질문 $remaining개' : '답변 완료'} · 답변 ${file.annotations.length}건';
  }
}

/// `파일 2/3 · 질문 1 / 2`
String _positionTextOf(StudioViewModel viewModel) {
  final filePosition = viewModel.fileCount > 1 ? '파일 ${viewModel.fileIndex + 1}/${viewModel.fileCount} · ' : '';
  return '$filePosition질문 ${viewModel.questionIndex + 1} / ${viewModel.questions.length}';
}

Future<void> _handleAddInterviewee(BuildContext context, StudioViewModel viewModel) async {
  final name = await showAppDialog<String>(
    context,
    (_) => AddIntervieweeDialog(suggestions: viewModel.intervieweeSuggestions),
  );
  if (name != null) await viewModel.didAddInterviewee(name);
}

class _RecordingBadge extends StatelessWidget {
  final StudioViewModel viewModel;

  const _RecordingBadge(this.viewModel);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_XS),
        decoration: BoxDecoration(
          color: AppPalette.LIGHT.recording,
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_FULL),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.GAP_S,
          children: [
            Icon(
              viewModel.isPaused ? FluentIcons.pause : FluentIcons.circle_fill,
              size: AppSizes.GAP_S,
              color: context.palette.onMedia,
            ),
            ValueListenableBuilder(
              valueListenable: viewModel.elapsedMs,
              builder: (context, elapsedMs, _) => Text(
                '${viewModel.isPaused ? '일시정지' : '녹화'} ${formatTime(elapsedMs)}'
                '${viewModel.hasMultipleInterviewees ? ' · ${viewModel.interviewee}' : ''}',
                style: context.typography.bodyStrong!.copyWith(
                  color: context.palette.onMedia,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
}

class _CameraPip extends StatelessWidget {
  final StudioViewModel viewModel;

  const _CameraPip(this.viewModel);

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '카메라 화면 위치 옮기기',
        onTap: viewModel.didTapPip,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: viewModel.didTapPip,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: context.palette.letterbox,
              border: Border.all(color: context.palette.onMedia, width: AppSizes.BORDER_STRONG),
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
            ),
            child: ClipRect(
              child: viewModel.buildCameraPreview() ??
                  Center(child: Icon(FluentIcons.contact, color: context.palette.onMedia)),
            ),
          ),
        ),
      );
}

class _QuestionGroup extends StatelessWidget {
  final StudioViewModel viewModel;

  const _QuestionGroup(this.viewModel);

  @override
  Widget build(BuildContext context) => ToolGroup(
        icon: FluentIcons.bulleted_list,
        title: '질문',
        trailing: '${_positionTextOf(viewModel)}${viewModel.isQuestionAnswered ? ' · 답변 완료' : ''}',
        semanticsLabel: '질문 조작',
        children: [
          Text(viewModel.question, style: context.typography.title),
          if (!viewModel.isRecording)
            ToolRow(
              children: [
                if (!viewModel.hasSingleQuestion) ...[
                  IconAction(
                    icon: FluentIcons.chevron_left,
                    name: '이전 질문',
                    label: '이전 질문',
                    onPressed: viewModel.canGoPreviousQuestion ? () => viewModel.didStepQuestion(-1) : null,
                  ),
                  IconAction(
                    icon: FluentIcons.chevron_right,
                    name: '다음 질문',
                    label: '다음 질문',
                    onPressed: viewModel.canGoNextQuestion ? () => viewModel.didStepQuestion(1) : null,
                  ),
                ],
                IconAction(
                  icon: FluentIcons.add,
                  name: '질문 추가',
                  label: '질문 추가',
                  onPressed: () => _handleAddQuestion(context),
                ),
              ],
            ),
        ],
      );

  Future<void> _handleAddQuestion(BuildContext context) async {
    final question = await showAppDialog<String>(context, (_) => const AddQuestionDialog());
    if (question != null) await viewModel.didAddQuestion(question);
  }
}

class _IntervieweeGroup extends StatelessWidget {
  final StudioViewModel viewModel;

  const _IntervieweeGroup(this.viewModel);

  @override
  Widget build(BuildContext context) {
    final selected = viewModel.interviewee;
    if (viewModel.isRecording) {
      return ToolGroup(
        icon: FluentIcons.contact,
        title: '답변자',
        trailing: '$selected 녹화 중',
        semanticsLabel: '답변자',
      );
    }
    final interviewees = viewModel.interviewees;
    return ToolGroup(
      icon: FluentIcons.contact,
      title: '답변자',
      trailing: viewModel.hasMultipleInterviewees
          ? '이 질문 답변 ${interviewees.where(viewModel.hasAnswered).length} / ${interviewees.length}명'
          : selected,
      semanticsLabel: '답변자 선택',
      children: [
        Wrap(
          spacing: AppSizes.GAP_S,
          runSpacing: AppSizes.GAP_S,
          children: [
            if (viewModel.hasMultipleInterviewees)
              for (final name in interviewees) _buildInterviewee(name, isSelected: name == selected),
            _buildSized(IconAction(
              icon: FluentIcons.add,
              name: '답변자 추가',
              label: '답변자 추가',
              onPressed: () => _handleAddInterviewee(context, viewModel),
            )),
          ],
        ),
        if (viewModel.hasAnswered(selected) && !viewModel.isDone)
          Text('$selected님은 이 질문에 이미 답변했습니다. 녹화하면 그 답변을 바꿉니다.', style: context.typography.caption),
      ],
    );
  }

  Widget _buildInterviewee(String name, {required bool isSelected}) {
    final hasAnswered = viewModel.hasAnswered(name);
    return _buildSized(IconAction(
      icon: hasAnswered ? FluentIcons.accept : FluentIcons.contact,
      name: hasAnswered ? '$name, 이 질문 답변함' : name,
      label: name,
      isOn: isSelected,
      onPressed: () => viewModel.didTapInterviewee(name),
    ));
  }

  Widget _buildSized(Widget action) =>
      ConstrainedBox(constraints: const BoxConstraints(minWidth: 88, maxWidth: 160), child: action);
}

class _ModeGroup extends StatelessWidget {
  final StudioViewModel viewModel;

  const _ModeGroup(this.viewModel);

  @override
  Widget build(BuildContext context) {
    final isAudio = viewModel.mode == RecordMode.audio;
    final isBack = viewModel.facing == CameraFacing.back;
    return ToolGroup(
      icon: FluentIcons.record2,
      title: '녹화 방식',
      trailing: isAudio ? '음성만 녹음' : '영상+음성 녹화 · ${isBack ? '뒤' : '앞'} 카메라',
      semanticsLabel: '녹화 방식',
      children: [
        ToolRow(
          children: [
            IconAction(
              icon: FluentIcons.camera,
              name: '영상+음성으로 녹화',
              label: '영상+음성',
              isOn: !isAudio,
              onPressed: () => viewModel.didTapMode(RecordMode.videoAudio),
            ),
            IconAction(
              icon: FluentIcons.microphone,
              name: '음성만 녹음',
              label: '음성만',
              isOn: isAudio,
              onPressed: () => viewModel.didTapMode(RecordMode.audio),
            ),
          ],
        ),
        if (!isAudio)
          ToolRow(
            children: [
              IconAction(
                icon: FluentIcons.camera,
                name: '뒤 카메라로 녹화',
                label: '뒤 카메라',
                isOn: isBack,
                onPressed: () => viewModel.didTapFacing(CameraFacing.back),
              ),
              IconAction(
                icon: FluentIcons.front_camera,
                name: '앞 카메라로 녹화',
                label: '앞 카메라',
                isOn: !isBack,
                onPressed: () => viewModel.didTapFacing(CameraFacing.front),
              ),
            ],
          ),
        if (viewModel.shouldSuggestAudio)
          Text('음성만 녹음하면 더 빨리 전송됩니다.', style: context.typography.caption),
      ],
    );
  }
}

class _StudioFooter extends StatelessWidget {
  final StudioViewModel viewModel;

  const _StudioFooter(this.viewModel);

  @override
  Widget build(BuildContext context) => switch (viewModel.phase) {
        RecordPhase.idle || RecordPhase.error => PrimaryButton(
            icon: FluentIcons.circle_fill,
            label: '녹화 시작',
            isRecording: true,
            onPressed: () => _handleRecord(context, viewModel.didTapRecord),
          ),
        RecordPhase.preparing || RecordPhase.recording || RecordPhase.paused || RecordPhase.saving =>
          _buildRecording(context),
        RecordPhase.done => _buildDone(context),
      };

  Widget _buildRecording(BuildContext context) {
    final phase = viewModel.phase;
    final isPaused = viewModel.isPaused;
    final canStop = phase == RecordPhase.recording || isPaused;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Expanded(
            child: ChoiceButton(
              icon: isPaused ? FluentIcons.circle_fill : FluentIcons.pause,
              label: isPaused ? '이어서 녹화' : '잠시 멈춤',
              onPressed: canStop ? (isPaused ? viewModel.didTapResume : viewModel.didTapPause) : null,
            ),
          ),
          Expanded(
            child: PrimaryButton(
              icon: FluentIcons.stop,
              label: '녹화 끝내기',
              isRecording: true,
              onPressed: canStop ? () => _handleRecord(context, viewModel.didTapStop) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDone(BuildContext context) {
    final prefix = viewModel.hasMultipleInterviewees ? '${viewModel.interviewee}님 ' : '';
    final savedNotice = viewModel.savedNotice;
    final next = viewModel.nextInterviewee;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_S,
      children: [
        Text(
          viewModel.isInterrupted ? '녹화가 중단됐습니다. 저장된 부분을 확인하세요.' : '$prefix답변을 저장했습니다.',
          style: context.typography.bodyStrong,
        ),
        if (viewModel.isCopyFailed)
          Text('기기에 사본을 저장하지 못했습니다. 답변은 앱에 보관했습니다.', style: context.typography.caption),
        if (savedNotice.isNotEmpty) Text(savedNotice, style: context.typography.caption),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.GAP_S,
            children: [
              IconAction(
                icon: FluentIcons.refresh,
                name: viewModel.hasMultipleInterviewees ? '${viewModel.interviewee} 다시 녹화' : '다시 녹화',
                onPressed: viewModel.didTapRecordAgain,
              ),
              Expanded(
                child: ChoiceButton(
                  icon: FluentIcons.contact,
                  label: next == null ? '다른 답변자' : '$next 추가 녹화',
                  onPressed: () => next == null
                      ? _handleAddInterviewee(context, viewModel)
                      : viewModel.didTapInterviewee(next),
                ),
              ),
              Expanded(child: _buildNext()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNext() {
    if (viewModel.file.remainingQuestionCount > 0) {
      return PrimaryButton(label: '다음 질문', onPressed: viewModel.didTapNextQuestion);
    }
    final nextFileIndex = viewModel.nextFileIndex;
    return nextFileIndex == null
        ? PrimaryButton(label: '확인하러 가기', onPressed: viewModel.didTapReview)
        : PrimaryButton(
            label: '다음 파일 질문 (${nextFileIndex + 1}/${viewModel.fileCount})',
            onPressed: viewModel.didTapNextQuestion,
          );
  }

  Future<void> _handleRecord(BuildContext context, Future<RecordFailure?> Function() action) async {
    final failure = await action();
    if (failure == null || !context.mounted) return;
    final shouldRecordAudio = await showAppDialog<bool>(
      context,
      (_) => RecordFailureDialog(failure: failure, isAudio: viewModel.mode == RecordMode.audio),
    );
    if (shouldRecordAudio != true || !context.mounted) return;
    await _handleRecord(context, viewModel.didTapRecordAudioOnly);
  }
}
