import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/annotation.dart';
import '../../core/format.dart';
import '../../core/media/answer_recorder.dart';
import '../../core/media/microphone.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/interviewee_input.dart';
import 'studio_view_model.dart';

/// 녹화할 답변자의 이름을 돌려준다. 새 이름이면 인터뷰에 더한다.
class IntervieweeDialog extends StatelessWidget {
  final StudioViewModel viewModel;

  const IntervieweeDialog(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    void close(String name) => Navigator.of(context).pop(name);
    return AppDialog(
      title: '답변자',
      children: [
        Wrap(
          spacing: AppSizes.GAP_S,
          runSpacing: AppSizes.GAP_S,
          children: [
            for (final name in viewModel.interviewees)
              ChoiceButton(
                icon: viewModel.hasAnswered(name) ? FluentIcons.completed_solid : FluentIcons.contact,
                label: viewModel.hasAnswered(name) ? '$name · 답변함' : name,
                isOn: name == viewModel.interviewee,
                onPressed: () => close(name),
              ),
          ],
        ),
        Text('답변자 추가', style: context.typography.bodyStrong),
        if (viewModel.intervieweeSuggestions.isNotEmpty)
          Wrap(
            spacing: AppSizes.GAP_S,
            runSpacing: AppSizes.GAP_S,
            children: [
              for (final name in viewModel.intervieweeSuggestions)
                ChoiceButton(icon: FluentIcons.add, label: name, onPressed: () => close(name)),
            ],
          ),
        IntervieweeInput(onAdd: close),
        Text('추가한 사람으로 지금 질문을 이어서 녹화합니다. 구간과 부위는 그대로 씁니다.', style: context.typography.caption),
      ],
    );
  }
}

/// 녹화 방식과 카메라. 고르는 대로 바뀐다. 음성만 녹음하거나 마이크를 바꾸겠다고 하면 true를 돌려준다.
class RecordModeDialog extends StatelessWidget {
  final StudioViewModel viewModel;

  const RecordModeDialog(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final isAudio = viewModel.mode == RecordMode.audio;
          final isBack = viewModel.facing == CameraFacing.back;
          return AppDialog(
            title: '녹화 방식',
            children: [
              ToolRow(
                children: [
                  ChoiceButton(
                    icon: FluentIcons.camera,
                    label: '영상+음성',
                    isOn: !isAudio,
                    onPressed: () => viewModel.didTapMode(RecordMode.videoAudio),
                  ),
                  ChoiceButton(
                    icon: FluentIcons.microphone,
                    label: '음성만',
                    isOn: isAudio,
                    onPressed: isAudio ? () => viewModel.didTapMode(RecordMode.audio) : () => Navigator.of(context).pop(true),
                  ),
                ],
              ),
              if (isAudio) ...[
                Text('마이크', style: context.typography.bodyStrong),
                PickerButton(
                  icon: FluentIcons.microphone,
                  name: '마이크',
                  label: viewModel.microphone?.name ?? '자동',
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ] else ...[
                Text('카메라', style: context.typography.bodyStrong),
                ToolRow(
                  children: [
                    ChoiceButton(
                      label: '뒤 카메라',
                      isOn: isBack,
                      onPressed: () => viewModel.didTapFacing(CameraFacing.back),
                    ),
                    ChoiceButton(
                      label: '앞 카메라',
                      isOn: !isBack,
                      onPressed: () => viewModel.didTapFacing(CameraFacing.front),
                    ),
                  ],
                ),
                Text('마이크는 음성만 녹음할 때 고를 수 있습니다.', style: context.typography.caption),
              ],
              PrimaryButton(label: '완료', onPressed: () => Navigator.of(context).pop()),
            ],
          );
        },
      );
}

/// 음성만 녹음할 마이크. 권한을 받은 뒤에 연다. 열려 있는 동안 꽂거나 뺀 마이크를 반영한다.
class MicrophoneDialog extends StatefulWidget {
  final StudioViewModel viewModel;

  const MicrophoneDialog(this.viewModel, {super.key});

  @override
  State<MicrophoneDialog> createState() => _MicrophoneDialogState();
}

class _MicrophoneDialogState extends State<MicrophoneDialog> {
  static const Duration _REFRESH_INTERVAL = Duration(seconds: 2);

  late final Timer _timer = Timer.periodic(_REFRESH_INTERVAL, (_) => widget.viewModel.refreshMicrophones());

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final viewModel = widget.viewModel, lostName = viewModel.lostMicrophoneName;
          return AppDialog(
            title: '마이크 선택',
            children: [
              if (lostName != null)
                Text(
                  '$lostName 연결이 끊겼습니다. 녹음할 마이크를 다시 고르세요.',
                  style: context.typography.body!.copyWith(color: context.palette.warning),
                ),
              _buildRow(null, title: '자동', detail: '기기가 정한 마이크로 녹음합니다'),
              for (final microphone in viewModel.microphones) _buildRow(microphone, title: microphone.name),
              Text('마이크를 연결하면 여기에 나타납니다.', style: context.typography.caption),
            ],
          );
        },
      );

  Widget _buildRow(Microphone? microphone, {required String title, String? detail}) {
    final isCurrent = widget.viewModel.microphone?.id == microphone?.id;
    return RowButton(
      leadingIcon: FluentIcons.microphone,
      title: title,
      detail: detail,
      icon: isCurrent ? FluentIcons.accept : null,
      isCurrent: isCurrent,
      onPressed: () {
        widget.viewModel.didTapMicrophone(microphone);
        Navigator.of(context).pop();
      },
    );
  }
}

/// 질문 목록에서 고른 것. 질문을 더하겠다고 했으면 [fileId]가 null이다.
class QuestionChoice {
  final String? fileId;
  final int index;

  const QuestionChoice.select(String this.fileId, this.index);

  const QuestionChoice.add()
      : fileId = null,
        index = 0;
}

/// 모든 파일의 질문
class QuestionListDialog extends StatelessWidget {
  final StudioViewModel viewModel;

  const QuestionListDialog(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final files = viewModel.interview!.files;
    return AppDialog(
      title: '질문',
      children: [
        for (final (order, file) in files.indexed) ...[
          if (files.length > 1) Text('${order + 1}. ${file.name}', style: context.typography.caption),
          for (final (index, question) in file.askedQuestions.indexed)
            RowButton(
              title: question.text,
              detail: [
                if (question.caroOrder.isNotEmpty) formatCaroOrder(question.caroOrder),
                file.isAnswered(question.text)
                    ? '답변 완료 · ${file.annotations.where((a) => a.question == question.text).length}건'
                    : '남은 질문',
              ].join(' · '),
              icon: file.isAnswered(question.text) ? FluentIcons.accept : null,
              isCurrent: file.id == viewModel.file.id && index == viewModel.questionIndex,
              onPressed: () => Navigator.of(context).pop(QuestionChoice.select(file.id, index)),
            ),
        ],
        MenuButton(
          icon: FluentIcons.add,
          label: '질문 추가',
          onPressed: () => Navigator.of(context).pop(const QuestionChoice.add()),
        ),
      ],
    );
  }
}

/// 카메라로 녹화하지 못할 때. 음성만 녹음하겠다고 하면 true를 돌려준다.
class RecordFailureDialog extends StatelessWidget {
  final RecordFailure failure;
  final bool isAudio;

  const RecordFailureDialog({super.key, required this.failure, required this.isAudio});

  @override
  Widget build(BuildContext context) {
    final isDenied = failure == RecordFailure.denied;
    if (isAudio) {
      return AppDialog(
        title: isDenied ? '마이크를 쓸 수 없습니다' : '녹음을 시작하지 못했습니다',
        children: [
          Text(isDenied ? '기기 설정에서 마이크를 허용한 뒤 다시 녹음하세요.' : '저장 공간이 부족하거나 다른 앱이 마이크를 쓰고 있을 수 있습니다.'),
        ],
      );
    }
    return AppDialog(
      title: isDenied ? '카메라를 쓸 수 없습니다' : '녹화를 시작하지 못했습니다',
      children: [
        Text(isDenied
            ? '기기 설정에서 직접 카메라를 허용하거나 음성만 녹음하세요.'
            : '저장 공간이 부족하거나 다른 앱이 카메라를 쓰고 있을 수 있습니다. 음성만 녹음하면 계속할 수 있습니다.'),
        PrimaryButton(label: '음성만 녹음', onPressed: () => Navigator.of(context).pop(true)),
      ],
    );
  }
}
