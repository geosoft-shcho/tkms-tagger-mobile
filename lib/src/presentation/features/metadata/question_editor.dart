import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/surface_card.dart';
import '../../core/widgets/tool_group.dart';
import 'metadata_view_model.dart';

/// 지금 파일의 예상 질문과 파일 조작
class QuestionEditor extends StatelessWidget {
  final MetadataViewModel viewModel;

  const QuestionEditor(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final file = viewModel.file;
    final fileCount = viewModel.interview!.files.length;
    final hasMultipleFiles = fileCount > 1;
    final order = viewModel.fileIndex + 1;
    return ToolGroup(
      icon: FluentIcons.bulleted_list,
      title: '예상 질문 (선택)',
      trailing: '${hasMultipleFiles ? '파일 $order / $fileCount · ' : ''}질문 ${file.questions.length}개',
      semanticsLabel: '이 파일의 예상 질문: ${file.name}',
      children: [
        Text(
          '이 파일을 보며 명장에게 물을 질문입니다.'
          '${file.type == MediaType.image ? '' : ' 위치 연결을 누르면 미리보기의 지금 위치를 질문에 연결합니다.'}'
          '${hasMultipleFiles ? ' 파일 순서대로 묻습니다.' : ''}',
          style: context.typography.caption,
        ),
        if (hasMultipleFiles)
          ToolSubgroup(
            title: '파일 조작 · 순서 $order/$fileCount',
            semanticsLabel: '파일 조작: ${file.name}',
            children: [
              IconAction(
                icon: FluentIcons.up,
                name: '파일 앞으로',
                label: '앞으로',
                onPressed: order == 1 ? null : viewModel.didTapMoveFileForward,
              ),
              IconAction(
                icon: FluentIcons.calculator_subtract,
                name: file.annotations.isEmpty ? '이 파일 빼기' : '답변이 있는 파일은 뺄 수 없습니다',
                label: '이 파일 빼기',
                onPressed: file.annotations.isEmpty ? viewModel.didTapRemoveFile : null,
              ),
            ],
          ),
        for (final (index, question) in file.questions.indexed) _buildQuestion(context, index, question),
        Wrap(
          spacing: AppSizes.GAP_S,
          runSpacing: AppSizes.GAP_S,
          children: [
            for (final text in viewModel.suggestedQuestions)
              ChoiceButton(label: '+ $text', onPressed: () => viewModel.didTapAddQuestion(text)),
            ChoiceButton(
              icon: FluentIcons.add,
              label: '직접 입력',
              onPressed: () => viewModel.didTapAddQuestion(''),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuestion(BuildContext context, int index, ExpectedQuestion question) {
    final order = index + 1;
    return SurfaceCard(
      isInset: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          BoundTextBox(
            key: ValueKey('question-${viewModel.file.id}-$index'),
            value: question.text,
            onChanged: (text) => viewModel.didEditQuestion(index, text),
            semanticsLabel: '질문 $order',
            placeholder: '질문을 입력하세요',
            maxLines: 4,
          ),
          ToolSubgroup(
            title: '질문 $order 조작',
            semanticsLabel: '질문 $order 조작',
            children: [
              if (viewModel.file.type != MediaType.image) _buildConnectAction(index, question),
              IconAction(
                icon: FluentIcons.up,
                name: '질문 위로',
                label: '위로',
                onPressed: index == 0 ? null : () => viewModel.didTapMoveQuestionUp(index),
              ),
              IconAction(
                icon: FluentIcons.delete,
                name: '질문 삭제',
                label: '삭제',
                onPressed: () => viewModel.didTapRemoveQuestion(index),
              ),
              if (viewModel.canAskInAllFiles(question))
                IconAction(
                  icon: FluentIcons.copy,
                  name: '모든 파일에 묻기',
                  label: '모든 파일에',
                  onPressed: () => viewModel.didTapAskInAllFiles(index),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConnectAction(int index, ExpectedQuestion question) {
    final position = question.position;
    final text = position == null ? null : viewModel.positionTextOf(position);
    return IconAction(
      icon: FluentIcons.clock,
      name: text == null ? '미리보기의 지금 위치 연결' : '위치 $text 연결됨, 누르면 해제',
      label: text == null ? '위치 연결' : '$text 연결됨',
      isOn: text != null,
      onPressed: () => viewModel.didTapConnectPosition(index),
    );
  }
}
