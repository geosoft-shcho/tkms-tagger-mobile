import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'app_buttons.dart';
import 'bound_text_box.dart';

/// 목록에 없는 답변자를 입력해 추가한다.
class IntervieweeInput extends StatefulWidget {
  final ValueChanged<String> onAdd;

  const IntervieweeInput({super.key, required this.onAdd});

  @override
  State<IntervieweeInput> createState() => _IntervieweeInputState();
}

class _IntervieweeInputState extends State<IntervieweeInput> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleAdd() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    _controller.clear();
    widget.onAdd(name);
  }

  @override
  Widget build(BuildContext context) => Row(
        spacing: AppSizes.GAP_S,
        children: [
          Expanded(
            child: AppTextBox(
              controller: _controller,
              semanticsLabel: '답변자 이름 추가',
              placeholder: '다른 이름 입력',
              onSubmitted: (_) => _handleAdd(),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, value, _) => ChoiceButton(
              label: '추가',
              onPressed: value.text.trim().isEmpty ? null : _handleAdd,
            ),
          ),
        ],
      );
}
