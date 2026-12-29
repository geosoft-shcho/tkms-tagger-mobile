import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../../core/format.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/add_question_dialog.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/caro_picker.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/surface_card.dart';
import 'metadata_view_model.dart';

enum _QuestionChoice { moveUp, askInAllFiles, remove }

/// 지금 파일의 예상 질문. 파일이 없으면 첫 파일에 물을 질문이다. 누른 질문만 펼쳐서 고친다.
class QuestionEditor extends StatelessWidget {
  final MetadataViewModel viewModel;

  const QuestionEditor(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final questions = viewModel.questions;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Text.rich(
            TextSpan(
              text: viewModel.interview!.hasMultipleFiles ? '${viewModel.fileIndex + 1}번 파일 질문 ' : '예상 질문 ',
              style: context.typography.bodyStrong,
              children: [TextSpan(text: '선택', style: context.typography.caption)],
            ),
          ),
          if (questions.isEmpty) Text('질문 없이 시작하면 자유롭게 설명을 듣습니다', style: context.typography.caption),
          for (final (index, question) in questions.indexed) ...[
            if (index > 0) Container(height: AppSizes.BORDER, color: context.palette.line),
            if (index == viewModel.editingIndex)
              _buildEditing(context, index, question)
            else
              RowButton(
                title: '${index + 1}. ${question.text.isEmpty ? '질문을 입력하세요' : question.text}',
                detail: _detailOf(question),
                icon: FluentIcons.edit,
                onPressed: () => viewModel.didTapQuestion(index),
              ),
          ],
          MenuButton(icon: FluentIcons.add, label: '질문 추가', onPressed: () => _handleAdd(context)),
        ],
      ),
    );
  }

  /// `C → A → R · 00:15에서 묻기`
  String? _detailOf(ExpectedQuestion question) {
    final details = [
      if (question.caroOrder.isNotEmpty) formatCaroOrder(question.caroOrder),
      if (question.position != null) '${viewModel.positionTextOf(question.position!)}에서 묻기',
    ];
    return details.isEmpty ? null : details.join(' · ');
  }

  Widget _buildEditing(BuildContext context, int index, ExpectedQuestion question) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          BoundTextBox(
            key: ValueKey('question-${viewModel.hasFile ? viewModel.file.id : viewModel.interview!.id}-$index'),
            value: question.text,
            onChanged: (text) => viewModel.didEditQuestion(index, text),
            semanticsLabel: '질문 ${index + 1}',
            placeholder: '질문을 입력하세요',
            maxLines: 4,
          ),
          CaroPicker(order: question.caroOrder, onChanged: (order) => viewModel.didEditCaroOrder(index, order)),
          Row(
            spacing: AppSizes.GAP_S,
            children: [
              Expanded(
                child: !viewModel.hasFile || viewModel.file.type == MediaType.image
                    ? const SizedBox.shrink()
                    : ChoiceButton(
                        icon: FluentIcons.clock,
                        label: question.position == null
                            ? '지금 위치 연결'
                            : '${viewModel.positionTextOf(question.position!)} 연결됨',
                        isOn: question.position != null,
                        onPressed: () => viewModel.didTapConnectPosition(index),
                      ),
              ),
              IconAction(
                icon: FluentIcons.more_vertical,
                name: '질문 메뉴',
                onPressed: () => _handleMenu(context, index, question),
              ),
              ChoiceButton(label: '완료', onPressed: () => viewModel.didTapQuestion(null)),
            ],
          ),
        ],
      );

  Future<void> _handleAdd(BuildContext context) async {
    final question = await showAppDialog<ExpectedQuestion>(
      context,
      (_) => AddQuestionDialog(questions: viewModel.questions),
    );
    if (question != null) await viewModel.didTapAddQuestion(question);
  }

  Future<void> _handleMenu(BuildContext context, int index, ExpectedQuestion question) async {
    final choice = await showAppDialog<_QuestionChoice>(
      context,
      (_) => _QuestionMenuDialog(
        order: index + 1,
        hasMultipleFiles: viewModel.interview!.hasMultipleFiles,
        canAskInAllFiles: viewModel.canAskInAllFiles(question),
      ),
    );
    switch (choice) {
      case _QuestionChoice.moveUp:
        await viewModel.didTapMoveQuestionUp(index);
      case _QuestionChoice.askInAllFiles:
        await viewModel.didTapAskInAllFiles(index);
      case _QuestionChoice.remove:
        await viewModel.didTapRemoveQuestion(index);
      case null:
    }
  }
}

class _QuestionMenuDialog extends StatelessWidget {
  final int order;
  final bool hasMultipleFiles;
  final bool canAskInAllFiles;

  const _QuestionMenuDialog({
    required this.order,
    required this.hasMultipleFiles,
    required this.canAskInAllFiles,
  });

  @override
  Widget build(BuildContext context) {
    void close(_QuestionChoice choice) => Navigator.of(context).pop(choice);
    return AppDialog(
      title: '질문 $order',
      children: [
        MenuButton(
          icon: FluentIcons.up,
          label: '위로 옮기기',
          onPressed: order == 1 ? null : () => close(_QuestionChoice.moveUp),
        ),
        if (hasMultipleFiles)
          MenuButton(
            icon: FluentIcons.copy,
            label: '모든 파일에 묻기',
            onPressed: canAskInAllFiles ? () => close(_QuestionChoice.askInAllFiles) : null,
          ),
        MenuButton(icon: FluentIcons.delete, label: '삭제', onPressed: () => close(_QuestionChoice.remove)),
      ],
    );
  }
}
