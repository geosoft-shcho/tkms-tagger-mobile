import 'package:fluent_ui/fluent_ui.dart';

import '../../core/media/answer_recorder.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/interviewee_input.dart';

/// 추가할 답변자 이름을 돌려준다.
class AddIntervieweeDialog extends StatelessWidget {
  final List<String> suggestions;

  const AddIntervieweeDialog({super.key, required this.suggestions});

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '답변자 추가',
        children: [
          const Text('이 인터뷰의 답변자로 추가하고, 지금 질문을 이 사람으로 이어서 녹화합니다. 구간과 부위는 그대로 씁니다.'),
          if (suggestions.isNotEmpty)
            Wrap(
              spacing: AppSizes.GAP_S,
              runSpacing: AppSizes.GAP_S,
              children: [
                for (final name in suggestions)
                  ChoiceButton(label: name, onPressed: () => Navigator.of(context).pop(name)),
              ],
            ),
          IntervieweeInput(onAdd: (name) => Navigator.of(context).pop(name)),
        ],
      );
}

/// 직접 입력한 질문을 돌려준다.
class AddQuestionDialog extends StatefulWidget {
  const AddQuestionDialog({super.key});

  @override
  State<AddQuestionDialog> createState() => _AddQuestionDialogState();
}

class _AddQuestionDialogState extends State<AddQuestionDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '질문 추가',
        children: [
          AppTextBox(
            controller: _controller,
            semanticsLabel: '새 질문',
            placeholder: '예: 이때 손목은 어떻게 하나요?',
            maxLines: 4,
            hasAutofocus: true,
          ),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, value, _) => PrimaryButton(
              label: '추가',
              onPressed: value.text.trim().isEmpty ? null : () => Navigator.of(context).pop(value.text),
            ),
          ),
        ],
      );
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
