import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../themes/app_theme.dart';
import 'app_buttons.dart';
import 'app_dialog.dart';
import 'bound_text_box.dart';
import 'caro_picker.dart';

/// 직접 입력하거나 자주 묻는 것에서 고른 질문을 [ExpectedQuestion]으로 돌려준다. 위치는 비워 둔다.
class AddQuestionDialog extends StatefulWidget {
  static const List<String> COMMON_QUESTIONS = ['왜 그렇게 하셨나요?', '무엇을 보고 판단하나요?', '초보자가 자주 하는 실수는?'];

  /// 이미 있는 질문. 다시 권하지 않는다.
  final List<ExpectedQuestion> questions;

  const AddQuestionDialog({super.key, required this.questions});

  @override
  State<AddQuestionDialog> createState() => _AddQuestionDialogState();
}

class _AddQuestionDialogState extends State<AddQuestionDialog> {
  final TextEditingController _controller = TextEditingController();
  String _caroOrder = '';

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
          Wrap(
            spacing: AppSizes.GAP_S,
            runSpacing: AppSizes.GAP_S,
            children: [
              for (final text in AddQuestionDialog.COMMON_QUESTIONS)
                if (!widget.questions.any((q) => q.text == text))
                  ChoiceButton(label: text, onPressed: () => _handleCommon(text)),
            ],
          ),
          CaroPicker(order: _caroOrder, onChanged: (order) => setState(() => _caroOrder = order)),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, value, _) => PrimaryButton(
              label: '추가',
              onPressed: value.text.trim().isEmpty ? null : _handleAdd,
            ),
          ),
        ],
      );

  /// CARO 인과 범위를 고를 수 있게 바로 추가하지 않고 입력칸을 채운다.
  void _handleCommon(String text) =>
      _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));

  void _handleAdd() => Navigator.of(context).pop(ExpectedQuestion(_controller.text.trim(), caroOrder: _caroOrder));
}
