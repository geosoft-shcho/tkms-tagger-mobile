import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/interview.dart';
import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/themes/app_icons.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/accordion_list.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/fullscreen_side_panel.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/media_frame.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/player_controls.dart';
import '../../core/widgets/progress_line.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/waveform_view.dart';
import '../../navigation/app_coordinator.dart';
import '../interview_edit/interview_edit_flow.dart';
import 'replay_dialogs.dart';
import 'replay_view_model.dart';

/// S04. 답변을 하나씩 펼쳐 확인하고 보낸다.
class ReplayView extends StatelessWidget {
  const ReplayView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ReplayViewModel>();
    final interview = viewModel.interview;
    if (interview == null) return const ScreenFrame(step: AppStep.replay, body: SizedBox.shrink());
    final file = viewModel.openedFile;
    return OrientationGuard(
      isActive: viewModel.isActive,
      canEnterFullscreen: file != null && file.type == MediaType.video,
      fullscreenBuilder: (context, onExit) => _buildFullscreen(context, viewModel, onExit),
      builder: (context, onEnterFullscreen) => ScreenFrame(
        step: AppStep.replay,
        onTapMenu: () => showInterviewMenu(context),
        body: interview.annotations.isEmpty
            ? _buildEmpty(context, viewModel)
            : _buildAnswers(context, viewModel, interview, onEnterFullscreen),
        footer: interview.annotations.isEmpty ? null : _buildFooter(context, viewModel, interview),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, ReplayViewModel viewModel) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.GAP_M,
          children: [
            Icon(AppIcons.RECORD, size: AppSizes.TOUCH, color: context.palette.lineStrong),
            Text('아직 녹화한 답변이 없습니다', style: context.typography.bodyLarge),
            ChoiceButton(label: '녹화하러 가기', onPressed: viewModel.didTapGoToStudio),
          ],
        ),
      );

  Widget _buildAnswers(
    BuildContext context,
    ReplayViewModel viewModel,
    Interview interview,
    VoidCallback onEnterFullscreen,
  ) =>
      SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_M,
          children: [
            for (final (index, file) in interview.files.indexed) ...[
              if (interview.hasMultipleFiles) _buildFileTitle(context, index, file),
              for (final question in file.askedQuestions)
                if (file.isAnswered(question.text))
                  _buildAccordion(viewModel, interview, file, onEnterFullscreen, (a) => a.question == question.text)
                else
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M),
                    child: RowButton(
                      title: question.text,
                      detail: [
                        if (question.caroOrder.isNotEmpty) formatCaroOrder(question.caroOrder),
                        '아직 답변이 없습니다',
                        '녹화하기',
                      ].join(' · '),
                      detailColor: context.palette.warning,
                      icon: AppIcons.RECORD,
                      onPressed: () => viewModel.didTapQuestion(file.id, question.text),
                    ),
                  ),
              // 답변한 뒤 준비 화면에서 질문을 고치거나 지웠어도 답변은 보여준다.
              _buildAccordion(
                viewModel,
                interview,
                file,
                onEnterFullscreen,
                (a) => !file.askedQuestions.any((q) => q.text == a.question),
              ),
            ],
          ],
        ),
      );

  Widget _buildAccordion(
    ReplayViewModel viewModel,
    Interview interview,
    SourceFile file,
    VoidCallback onEnterFullscreen,
    bool Function(Annotation annotation) isShown,
  ) =>
      AccordionList(
        openId: viewModel.opened?.id,
        onToggle: viewModel.didTapAnswer,
        items: [
          for (final annotation in file.annotations.where(isShown))
            AccordionItem(
              id: annotation.id,
              title: annotation.question,
              summary: _summaryOf(interview, file, annotation),
              builder: (context) => _AnswerDetail(
                viewModel: viewModel,
                file: file,
                annotation: annotation,
                onEnterFullscreen: onEnterFullscreen,
              ),
            ),
        ],
      );

  Widget _buildFileTitle(BuildContext context, int index, SourceFile file) => Text.rich(
        TextSpan(
          text: '${index + 1}. ${file.type.label} ',
          style: context.typography.bodyStrong,
          children: [TextSpan(text: file.name, style: context.typography.caption)],
        ),
      );

  /// `C → A → R · 박명장 · 영상 답변 00:17 · 원본 00:15~00:32`
  static String _summaryOf(Interview interview, SourceFile file, Annotation annotation) => [
        for (final question in file.questions)
          if (question.text == annotation.question && question.caroOrder.isNotEmpty) formatCaroOrder(question.caroOrder),
        if (interview.info.interviewees.length > 1) annotation.interviewee,
        '${annotation.mode == RecordMode.audio ? '음성' : '영상'} 답변 ${formatTime(annotation.durationMs)}',
        switch (file.type) {
          MediaType.video => '원본 ${formatTime(annotation.startMs)}~${formatTime(annotation.endMs)}',
          MediaType.image => '이미지',
          MediaType.pdf || MediaType.text => '${annotation.page}${file.type.pageUnit}',
        },
      ].join(' · ');

  Widget _buildFooter(BuildContext context, ReplayViewModel viewModel, Interview interview) {
    final notice = viewModel.savedNotice, remainingCount = interview.remainingQuestionCount;
    final durationMs = interview.annotations.fold(0, (sum, a) => sum + a.durationMs);
    return ScreenFooter(
      notes: [
        Wrap(
          spacing: AppSizes.GAP_S,
          runSpacing: AppSizes.GAP_XS,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (interview.status.isSending) StatusBadge.interview(interview.status),
            Text.rich(
              TextSpan(
                text: '답변 ${interview.annotations.length}건 · ${formatTime(durationMs)}',
                style: context.typography.caption,
                children: [
                  if (remainingCount > 0)
                    TextSpan(text: ' · 남은 질문 $remainingCount개', style: TextStyle(color: context.palette.warning)),
                ],
              ),
            ),
          ],
        ),
        if (notice.isNotEmpty) Text(notice, style: context.typography.caption),
      ],
      button: PrimaryButton(label: viewModel.sendLabel, onPressed: () => _handleSend(context, viewModel, interview)),
    );
  }

  Future<void> _handleSend(BuildContext context, ReplayViewModel viewModel, Interview interview) async {
    if (viewModel.isExpired) {
      final shouldLogin = await showAppDialog<bool>(context, (_) => const ReloginDialog());
      if (shouldLogin ?? false) viewModel.didTapRelogin();
      return;
    }
    if (interview.status != InterviewStatus.queued) {
      final isConfirmed = await showAppDialog<bool>(
        context,
        (_) => SendDialog(
          interview: interview,
          byteCount: viewModel.byteCount,
          isBlocked: viewModel.isBlocked,
        ),
      );
      if (isConfirmed != true) return;
      await viewModel.didTapSend();
      if (!context.mounted) return;
    }
    await showAppDialog<void>(
      context,
      (_) => ChangeNotifierProvider.value(value: viewModel, child: const SendStatusDialog()),
    );
  }

  Widget _buildFullscreen(BuildContext context, ReplayViewModel viewModel, VoidCallback onExit) {
    final file = viewModel.openedFile!, annotation = viewModel.opened!;
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              Expanded(
                child: MediaFrame(
                  file: file,
                  path: viewModel.pathOf(file),
                  slot: viewModel.sourceSlot,
                  rois: viewModel.visibleRois,
                  isExpanded: true,
                  overlays: const [Positioned(left: AppSizes.GAP_S, top: AppSizes.GAP_S, child: _NameTag('원본'))],
                ),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _AnswerMedia(viewModel: viewModel, annotation: annotation),
                    const Positioned(left: AppSizes.GAP_S, top: AppSizes.GAP_S, child: _NameTag('답변')),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_L, vertical: AppSizes.GAP_S),
          child: Row(
            spacing: AppSizes.GAP_M,
            children: [
              Expanded(child: _PlaybackBar(viewModel: viewModel, annotation: annotation)),
              ExitFullscreenAction(onExit: onExit),
            ],
          ),
        ),
      ],
    );
  }
}

class _NameTag extends StatelessWidget {
  final String name;

  const _NameTag(this.name);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_S, vertical: 2),
        decoration: BoxDecoration(
          color: context.palette.mediaScrim,
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
        ),
        child: Text(
          name,
          style: context.labelStyle.copyWith(color: context.palette.onMedia),
        ),
      );
}

/// 펼친 답변: 원본과 답변, 함께 재생, 자막, 답변 조작
class _AnswerDetail extends StatelessWidget {
  final ReplayViewModel viewModel;
  final SourceFile file;
  final Annotation annotation;
  final VoidCallback onEnterFullscreen;

  const _AnswerDetail({
    required this.viewModel,
    required this.file,
    required this.annotation,
    required this.onEnterFullscreen,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_M,
        children: [
          _buildMedia(context),
          _PlaybackBar(viewModel: viewModel, annotation: annotation),
          _buildTranscript(context),
          ToolRow(
            children: [
              ChoiceButton(label: '다시 녹화', onPressed: () => viewModel.didTapRedo(annotation.id)),
              ChoiceButton(label: '삭제', onPressed: () => viewModel.didTapDelete(annotation.id)),
            ],
          ),
        ],
      );

  Widget _buildMedia(BuildContext context) {
    final source = MediaFrame(
      file: file,
      path: viewModel.pathOf(file),
      slot: viewModel.sourceSlot,
      page: annotation.page,
      rois: viewModel.visibleRois,
      onEnterFullscreen: onEnterFullscreen,
    );
    final answerMedia = _AnswerMedia(viewModel: viewModel, annotation: annotation);
    final answer = ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
      child: context.isPhoneLandscape && annotation.mode != RecordMode.audio
          ? SizedBox(height: MediaFrame.phoneLandscapeHeightOf(context), child: answerMedia)
          : AspectRatio(
              aspectRatio: annotation.mode == RecordMode.audio ? 5 : MediaFrame.DEFAULT_ASPECT_RATIO,
              child: answerMedia,
            ),
    );
    if (MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_M,
        children: [source, answer],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.GAP_M,
      children: [Expanded(child: source), Expanded(child: answer)],
    );
  }

  Widget _buildTranscript(BuildContext context) {
    if (annotation.transcriptStatus == TranscriptStatus.pending) {
      return Text(viewModel.isBlocked ? '연결되면 자막을 만듭니다.' : 'STT가 자막을 만드는 중입니다.');
    }
    final hasFailed = annotation.transcriptStatus == TranscriptStatus.failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_S,
      children: [
        if (hasFailed)
          Text('자막을 만들지 못했습니다. 직접 입력할 수 있습니다.', style: context.typography.caption)
        else
          Row(
            spacing: AppSizes.GAP_S,
            children: [
              Flexible(child: Text('STT 자막', style: context.typography.bodyStrong)),
              // 서버가 없어 정해진 문장을 보여준다. 실제 결과로 오해하지 않게 모든 빌드에 남긴다.
              const StatusBadge(label: '샘플', icon: FluentIcons.info),
            ],
          ),
        BoundTextBox(
          key: ValueKey('transcript-${annotation.id}'),
          value: annotation.transcript,
          onChanged: (text) => viewModel.didEditTranscript(annotation.id, text),
          semanticsLabel: 'STT 자막',
          maxLines: 6,
        ),
      ],
    );
  }
}

/// 답변 영상 또는 음성 파형
class _AnswerMedia extends StatelessWidget {
  final ReplayViewModel viewModel;
  final Annotation annotation;

  const _AnswerMedia({required this.viewModel, required this.annotation});

  @override
  Widget build(BuildContext context) => PlayerBuilder(
        slot: viewModel.answerSlot,
        builder: (context, player) {
          if (annotation.mode == RecordMode.audio) {
            final hasDuration = player != null && player.durationMs > 0;
            return WaveformView(
              levels: viewModel.waveform,
              progress: hasDuration ? (player.positionMs / player.durationMs).clamp(0, 1).toDouble() : 0,
            );
          }
          return ColoredBox(
            color: context.palette.letterbox,
            child: Center(
              child: player == null
                  ? (viewModel.answerSlot.hasError
                      ? Text('답변을 열 수 없습니다', style: TextStyle(color: context.palette.onMedia))
                      : const ProgressRing())
                  : AspectRatio(aspectRatio: player.aspectRatio, child: player.buildView()),
            ),
          );
        },
      );
}

/// 원본과 답변을 함께 움직이는 재생 버튼 하나와 진행 막대
class _PlaybackBar extends StatelessWidget {
  final ReplayViewModel viewModel;
  final Annotation annotation;

  const _PlaybackBar({required this.viewModel, required this.annotation});

  @override
  Widget build(BuildContext context) => PlayerBuilder(
        slot: viewModel.answerSlot,
        builder: (context, player) {
          final positionMs = player?.positionMs ?? 0, durationMs = player?.durationMs ?? annotation.durationMs;
          return PlaybackRow(
            player: player,
            durationMs: annotation.durationMs,
            playName: '원본과 답변 함께 재생',
            onTapPlay: viewModel.didTapPlay,
            bar: ProgressLine(durationMs == 0 ? 0 : positionMs / durationMs),
          );
        },
      );
}
