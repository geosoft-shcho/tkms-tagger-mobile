import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/record_phase.dart';
import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/media/answer_recorder.dart';
import '../../core/themes/app_icons.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/add_question_dialog.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/empty_source.dart';
import '../../core/widgets/fullscreen_side_panel.dart';
import '../../core/widgets/file_switcher.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/media_frame.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/swipe_area.dart';
import '../../core/widgets/waveform_view.dart';
import '../../navigation/app_coordinator.dart';
import '../add_files/add_files_flow.dart';
import '../interview_edit/interview_edit_flow.dart';
import 'file_tools.dart';
import 'studio_dialogs.dart';
import 'studio_view_model.dart';

/// S03. 원본을 함께 보며 질문하고 답변을 녹화한다.
class StudioView extends StatelessWidget {
  /// 원본 아래 조작 두 줄과 화면 여백의 높이
  static const double _TOOLS_HEIGHT = 140;

  /// 질문 카드와 답변자·녹화 방식 줄의 높이
  static const double _QUESTION_HEIGHT = 190;
  static const double _SWITCHER_HEIGHT = 56;
  static const double _MIN_PORTRAIT_HEIGHT = 200;

  const StudioView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudioViewModel>();
    if (viewModel.interview == null) {
      return const ScreenFrame(step: AppStep.studio, body: SizedBox.shrink());
    }
    return OrientationGuard(
      isActive: viewModel.isActive,
      canEnterFullscreen: viewModel.hasFile && viewModel.file.type == MediaType.video,
      isLocked: viewModel.isRecording,
      fullscreenBuilder: (context, onExit) => _buildFullscreen(context, viewModel, onExit),
      builder: (context, onEnterFullscreen) => ScreenFrame(
        step: AppStep.studio,
        onTapMenu: () => showInterviewMenu(context, onSelectFile: viewModel.didSelectFile),
        recordingBar: viewModel.isRecording ? _RecordingBar(viewModel) : null,
        body: viewModel.hasFile
            ? _buildBody(context, viewModel, onEnterFullscreen)
            : LayoutBuilder(
                builder: (context, constraints) => _buildPanes(
                  isWide: _isWide(context, constraints),
                  source: const EmptySource(),
                  question: _buildDraftQuestions(context, viewModel),
                ),
              ),
        footer: viewModel.hasFile ? _StudioFooter(viewModel) : _buildAddFooter(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context, StudioViewModel viewModel, VoidCallback onEnterFullscreen) => LayoutBuilder(
        builder: (context, constraints) {
          final isWide = _isWide(context, constraints);
          // 가로로 든 폰은 높이가 낮아 전환 줄을 원본 위 대신 질문 위에 둔다.
          final switcher = viewModel.fileCount > 1 && !viewModel.isRecording ? _buildSwitcher(context, viewModel) : null;
          final isSwitcherOverSource = switcher != null && !context.isPhoneLandscape;
          final usedHeight = _TOOLS_HEIGHT +
              (isWide ? 0 : _QUESTION_HEIGHT) +
              (isSwitcherOverSource ? _SWITCHER_HEIGHT : 0);
          final source = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.GAP_S,
            children: [
              if (isSwitcherOverSource) switcher,
              SwipeArea(
                isEnabled:
                    viewModel.fileCount > 1 && !viewModel.isRecording && !viewModel.isDrawing && !viewModel.isZoomed,
                onStep: viewModel.didStepFile,
                child: _buildFrame(
                  context,
                  viewModel,
                  onEnterFullscreen: onEnterFullscreen,
                  portraitMaxHeight: (constraints.maxHeight - usedHeight)
                      .clamp(_MIN_PORTRAIT_HEIGHT, isWide ? double.infinity : MediaFrame.PORTRAIT_MAX_HEIGHT),
                ),
              ),
              FileTools(viewModel),
              if (viewModel.isRecording) ToolPanel(viewModel),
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
            spacing: AppSizes.GAP_S,
            children: [
              if (switcher != null && !isSwitcherOverSource) switcher,
              _QuestionPanel(viewModel),
            ],
          );
          return _buildPanes(isWide: isWide, source: source, question: question);
        },
      );

  static bool _isWide(BuildContext context, BoxConstraints constraints) =>
      context.isPhoneLandscape || constraints.maxWidth >= AppSizes.EXPANDED_WIDTH;

  /// 태블릿과 폰을 가로로 들면 원본과 질문을 나란히 두고 따로 스크롤한다.
  Widget _buildPanes({required bool isWide, required Widget source, required Widget question}) {
    final padding = EdgeInsets.symmetric(
      horizontal: AppSizes.SCREEN_PADDING,
      vertical: isWide ? AppSizes.GAP_M : AppSizes.GAP_S,
    );
    if (!isWide) {
      return SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_S,
          children: [source, question],
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 3, child: SingleChildScrollView(padding: padding, child: source)),
        Expanded(flex: 2, child: SingleChildScrollView(padding: padding, child: question)),
      ],
    );
  }

  /// 파일이 없을 때 질문 자리. 고치는 일은 준비 화면에서 한다.
  Widget _buildDraftQuestions(BuildContext context, StudioViewModel viewModel) {
    final questions = viewModel.draftQuestions;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Text(
            questions.isEmpty ? '준비한 질문이 없습니다' : '준비한 질문 ${questions.length}개',
            style: context.typography.caption,
          ),
          for (final (index, question) in questions.indexed) ...[
            Text('${index + 1}. ${question.text}', style: context.typography.bodyStrong),
            if (question.caroOrder.isNotEmpty)
              Text(formatCaroOrder(question.caroOrder), style: context.typography.caption),
          ],
        ],
      ),
    );
  }

  Widget _buildAddFooter(BuildContext context) => ScreenFooter(
        notes: [Text('파일을 추가하면 녹화할 수 있습니다', style: context.typography.caption)],
        button: PrimaryButton(
          icon: FluentIcons.add,
          label: '파일 추가',
          onPressed: () => startAddFiles(context, isForOpenInterview: true),
        ),
      );

  Widget _buildSwitcher(BuildContext context, StudioViewModel viewModel) {
    final file = viewModel.file;
    final remainingCount = file.remainingQuestionCount;
    return FileSwitcher(
      index: viewModel.fileIndex,
      count: viewModel.fileCount,
      summary: '${file.type.label} · ${remainingCount > 0 ? '남은 질문 $remainingCount개' : '답변 완료'}',
      isEnabled: !viewModel.isDrawing,
      isCompact: true,
      onStep: viewModel.didStepFile,
      onOpenList: () => showFileList(context, onSelectFile: viewModel.didSelectFile),
    );
  }

  Widget _buildFrame(BuildContext context, StudioViewModel viewModel, {VoidCallback? onEnterFullscreen, double? portraitMaxHeight}) {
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
      portraitMaxHeight: portraitMaxHeight,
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
          ToolPanel(viewModel),
        ],
      );
}

String _questionPositionOf(StudioViewModel viewModel) =>
    '질문 ${viewModel.questionIndex + 1}/${viewModel.questions.length}';

/// `파일 2/3 · 질문 1/2`. 전환 줄이 없는 곳에 쓴다.
String _positionTextOf(StudioViewModel viewModel) {
  final filePosition = viewModel.fileCount > 1 ? '파일 ${viewModel.fileIndex + 1}/${viewModel.fileCount} · ' : '';
  return '$filePosition${_questionPositionOf(viewModel)}';
}

/// 마이크 권한을 확인한 뒤 고르게 한다. 거부했으면 이유를 알린다.
Future<void> _chooseMicrophone(BuildContext context, StudioViewModel viewModel) async {
  final isAllowed = await viewModel.prepareMicrophones();
  if (!context.mounted) return;
  await showAppDialog<void>(
    context,
    (_) => isAllowed
        ? MicrophoneDialog(viewModel)
        : const RecordFailureDialog(failure: RecordFailure.denied, isAudio: true),
  );
  viewModel.didCloseMicrophones();
}

/// 녹화 중 맨 위 줄: `녹화 중 00:12 · 박명장`
class _RecordingBar extends StatelessWidget {
  static const double _HEIGHT = 60;
  static const double _PHONE_LANDSCAPE_HEIGHT = 52;

  final StudioViewModel viewModel;

  const _RecordingBar(this.viewModel);

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: context.isPhoneLandscape ? _PHONE_LANDSCAPE_HEIGHT : _HEIGHT),
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.SCREEN_PADDING, vertical: AppSizes.GAP_S),
        color: viewModel.isPaused ? context.palette.letterbox : AppPalette.LIGHT.recording,
        child: Row(
          spacing: AppSizes.GAP_S,
          children: [
            Icon(
              viewModel.isPaused ? FluentIcons.pause : FluentIcons.circle_fill,
              size: AppSizes.ICON_XS,
              color: context.palette.onMedia,
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: ValueListenableBuilder(
                  valueListenable: viewModel.elapsedMs,
                  builder: (context, elapsedMs, _) => Text(
                    '${viewModel.isPaused ? '일시정지' : '녹화 중'} ${formatTime(elapsedMs)}'
                    '${viewModel.hasMultipleInterviewees ? ' · ${viewModel.interviewee}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodyLarge!.copyWith(
                      color: context.palette.onMedia,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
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

/// 질문과 녹화 설정. 도구를 열면 이 자리에 도구가 들어온다.
class _QuestionPanel extends StatelessWidget {
  final StudioViewModel viewModel;

  const _QuestionPanel(this.viewModel);

  @override
  Widget build(BuildContext context) {
    if (viewModel.panel != null && !viewModel.isRecording) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          ToolPanel(viewModel),
          if (viewModel.fileCount == 1) Text(_questionPositionOf(viewModel), style: context.typography.caption),
          Text(viewModel.question, style: context.typography.bodyStrong),
        ],
      );
    }
    final interviewee = viewModel.interviewee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_S,
      children: [
        SwipeArea(
          isEnabled: !viewModel.isRecording,
          onStep: viewModel.didStepQuestion,
          child: _buildQuestion(context),
        ),
        if (!viewModel.isRecording)
          ToolRow(
            children: [
              PickerButton(
                icon: FluentIcons.contact,
                name: '답변자',
                label: viewModel.hasMultipleInterviewees
                    ? '$interviewee ${viewModel.interviewees.where(viewModel.hasAnswered).length}/${viewModel.interviewees.length}명'
                    : interviewee,
                onPressed: () => _handleInterviewee(context),
              ),
              if (!viewModel.isDone)
                PickerButton(
                  icon: viewModel.mode == RecordMode.audio ? FluentIcons.microphone : FluentIcons.camera,
                  name: '녹화 방식',
                  label: viewModel.mode == RecordMode.audio
                      ? ['음성만', ?viewModel.microphone?.name].join(' · ')
                      : '영상+음성 ${viewModel.facing == CameraFacing.back ? '뒤' : '앞'}',
                  onPressed: () => _handleRecordMode(context),
                ),
            ],
          ),
        if (viewModel.hasAnswered(interviewee) && !viewModel.isDone && !viewModel.isRecording)
          Text('$interviewee님은 이 질문에 이미 답변했습니다. 녹화하면 그 답변을 바꿉니다.', style: context.typography.caption),
      ],
    );
  }

  /// 카드를 누르면 질문 목록이 열린다. 녹화 중에는 읽기만 한다.
  Widget _buildQuestion(BuildContext context) {
    final isRecording = viewModel.isRecording;
    final position = [
      isRecording ? _positionTextOf(viewModel) : _questionPositionOf(viewModel),
      if (viewModel.caroOrder.isNotEmpty) formatCaroOrder(viewModel.caroOrder),
      if (!isRecording && viewModel.isQuestionAnswered) '답변 완료',
    ].join(' · ');
    final content = Padding(
      padding: const EdgeInsets.all(AppSizes.GAP_M),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_XS,
        children: [
          Row(
            children: [
              Expanded(child: Text(position, style: context.typography.caption)),
              if (!isRecording) Icon(FluentIcons.chevron_down, size: AppSizes.ICON_XS, color: context.palette.sub),
            ],
          ),
          Text(viewModel.question, style: context.typography.title),
        ],
      ),
    );
    if (isRecording) return SurfaceCard(padding: EdgeInsets.zero, child: content);
    return Semantics(
      container: true,
      button: true,
      label: '질문 목록 열기. $position, ${viewModel.question}',
      onTap: () => _handleQuestionList(context),
      excludeSemantics: true,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: HoverButton(onPressed: () => _handleQuestionList(context), builder: (_, _) => content),
      ),
    );
  }

  Future<void> _handleInterviewee(BuildContext context) async {
    final name = await showAppDialog<String>(context, (_) => IntervieweeDialog(viewModel));
    if (name != null) await viewModel.didAddInterviewee(name);
  }

  Future<void> _handleRecordMode(BuildContext context) async {
    final shouldChooseMicrophone = await showAppDialog<bool>(context, (_) => RecordModeDialog(viewModel));
    if (shouldChooseMicrophone == true && context.mounted) await _chooseMicrophone(context, viewModel);
  }

  Future<void> _handleQuestionList(BuildContext context) async {
    final choice = await showAppDialog<QuestionChoice>(context, (_) => QuestionListDialog(viewModel));
    if (choice == null || !context.mounted) return;
    final fileId = choice.fileId;
    if (fileId != null) return viewModel.didSelectQuestion(fileId, choice.index);
    final question = await showAppDialog<ExpectedQuestion>(
      context,
      (_) => AddQuestionDialog(questions: viewModel.file.questions),
    );
    if (question != null) await viewModel.didAddQuestion(question);
  }
}

class _StudioFooter extends StatelessWidget {
  final StudioViewModel viewModel;

  const _StudioFooter(this.viewModel);

  @override
  Widget build(BuildContext context) => switch (viewModel.phase) {
        RecordPhase.idle || RecordPhase.error when viewModel.panel != null => ScreenFooter(
            button: PrimaryButton(
              icon: FluentIcons.accept,
              label: viewModel.isDrawing ? '표시 완료' : '구간 조절 완료',
              onPressed: () => viewModel.didTapPanel(viewModel.panel!),
            ),
          ),
        RecordPhase.idle || RecordPhase.error => ScreenFooter(
            button: PrimaryButton(
              icon: AppIcons.RECORD,
              label: '녹화 시작',
              isRecording: true,
              onPressed: () => _handleRecord(context, viewModel.didTapRecord),
            ),
          ),
        RecordPhase.preparing || RecordPhase.recording || RecordPhase.paused || RecordPhase.saving =>
          ScreenFooter(button: _buildRecording(context)),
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
              icon: isPaused ? AppIcons.RECORD : FluentIcons.pause,
              label: isPaused ? '이어서 녹화' : '잠시 멈춤',
              onPressed: canStop ? (isPaused ? viewModel.didTapResume : viewModel.didTapPause) : null,
            ),
          ),
          Expanded(
            child: PrimaryButton(
              icon: AppIcons.STOP,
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
    return ScreenFooter(
      notes: [
        Text(
          viewModel.isInterrupted ? '녹화가 중단됐습니다. 저장된 부분을 확인하세요.' : '$prefix답변을 저장했습니다.',
          style: context.typography.bodyStrong,
        ),
        if (viewModel.isCopyFailed)
          Text('기기에 사본을 저장하지 못했습니다. 답변은 앱에 보관했습니다.', style: context.typography.caption),
        if (savedNotice.isNotEmpty) Text(savedNotice, style: context.typography.caption),
      ],
      actions: ToolRow(
        children: [
          ChoiceButton(label: '다시 녹화', onPressed: viewModel.didTapRecordAgain),
          if (next != null) ChoiceButton(label: '$next 추가 녹화', onPressed: () => viewModel.didTapInterviewee(next)),
        ],
      ),
      button: _buildNext(),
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
    if (failure == RecordFailure.microphoneLost) return _chooseMicrophone(context, viewModel);
    final shouldRecordAudio = await showAppDialog<bool>(
      context,
      (_) => RecordFailureDialog(failure: failure, isAudio: viewModel.mode == RecordMode.audio),
    );
    if (shouldRecordAudio != true || !context.mounted) return;
    await _handleRecord(context, viewModel.didTapRecordAudioOnly);
  }
}
