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

enum _QuestionChoice { askInAllFiles, remove }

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
          if (questions.isNotEmpty) _buildQuestions(context, questions),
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

  Widget _buildQuestions(BuildContext context, List<ExpectedQuestion> questions) => _QuestionList(
        count: questions.length,
        onMoved: viewModel.didMoveQuestion,
        itemBuilder: (context, index) => Container(
          key: ValueKey(index),
          decoration: BoxDecoration(
            border: index == 0 ? null : Border(top: BorderSide(color: context.palette.line)),
          ),
          padding: const EdgeInsets.symmetric(vertical: AppSizes.GAP_XS),
          child: index == viewModel.editingIndex
              ? _EditingFrame(title: '질문 ${index + 1} 편집 중', child: _buildEditing(context, index, questions[index]))
              : _buildRow(index, questions[index], canMove: questions.length > 1),
        ),
      );

  Widget _buildRow(int index, ExpectedQuestion question, {required bool canMove}) => Row(
        children: [
          if (canMove)
            ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Semantics(
                  label: '질문 ${index + 1} 끌어서 옮기기',
                  child: const SizedBox.square(
                    dimension: AppSizes.TOUCH,
                    child: Icon(FluentIcons.hands_free, size: AppSizes.ICON_S),
                  ),
                ),
              ),
            ),
          Expanded(
            child: RowButton(
              title: '${index + 1}. ${question.text.isEmpty ? '질문을 입력하세요' : question.text}',
              detail: _detailOf(question),
              icon: FluentIcons.edit,
              onPressed: () => viewModel.didTapQuestion(index),
            ),
          ),
        ],
      );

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
      case _QuestionChoice.askInAllFiles:
        await viewModel.didTapAskInAllFiles(index);
      case _QuestionChoice.remove:
        await viewModel.didTapRemoveQuestion(index);
      case null:
    }
  }
}

/// 손잡이를 끌어 순서를 바꾸는 목록. 화면 끝으로 끌면 이 목록을 담은 화면이 따라 움직인다.
class _QuestionList extends StatefulWidget {
  final int count;
  final ReorderCallback onMoved;
  final IndexedWidgetBuilder itemBuilder;

  const _QuestionList({required this.count, required this.onMoved, required this.itemBuilder});

  @override
  State<_QuestionList> createState() => _QuestionListState();
}

class _QuestionListState extends State<_QuestionList> {
  static const double _SCROLL_SPEED = 50;

  /// 화면의 스크롤 위치와 저장 자리가 겹치지 않게 위치를 기억하지 않는다.
  final _controller = ScrollController(keepScrollOffset: false);

  /// 끄는 동안에만 있다.
  EdgeDraggingAutoScroller? _pageScroller;

  @override
  void dispose() {
    _pageScroller?.stopAutoScroll();
    _controller.dispose();
    super.dispose();
  }

  void _handleDragEnd() {
    _pageScroller?.stopAutoScroll();
    _pageScroller = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerMove: (event) => _pageScroller?.startAutoScrollIfNecessary(
          Rect.fromCenter(center: event.position, width: AppSizes.TOUCH, height: AppSizes.TOUCH),
        ),
        onPointerUp: (_) => _handleDragEnd(),
        onPointerCancel: (_) => _handleDragEnd(),
        child: ReorderableList(
          controller: _controller,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.count,
          itemBuilder: widget.itemBuilder,
          onReorderStart: (_) => _pageScroller = EdgeDraggingAutoScroller(
            Scrollable.of(this.context),
            velocityScalar: _SCROLL_SPEED,
          ),
          onReorderItem: widget.onMoved,
          proxyDecorator: (child, _, _) => _buildDragged(context, child),
        ),
      );

  /// 끄는 동안 손을 따라다니는 줄
  Widget _buildDragged(BuildContext context, Widget child) => MouseRegion(
        cursor: SystemMouseCursors.grabbing,
        child: AbsorbPointer(
          child: Container(
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
            ),
            foregroundDecoration: BoxDecoration(
              border: Border.all(color: context.palette.primary, width: AppSizes.BORDER_STRONG),
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
            ),
            child: child,
          ),
        ),
      );
}

/// 고치는 질문을 다른 질문과 구분하는 테두리와 제목. 열리면 화면 안으로 들어온다.
class _EditingFrame extends StatefulWidget {
  final String title;
  final Widget child;

  const _EditingFrame({required this.title, required this.child});

  @override
  State<_EditingFrame> createState() => _EditingFrameState();
}

class _EditingFrameState extends State<_EditingFrame> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 화면보다 길면 제목이 보이는 쪽을 따른다.
      Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSizes.GAP_XS),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppSizes.RADIUS_M)),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: palette.primary, width: AppSizes.BORDER_STRONG),
        borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: palette.primary,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_S),
            child: Row(
              spacing: AppSizes.GAP_S,
              children: [
                Icon(FluentIcons.edit, size: AppSizes.ICON_XS, color: palette.onPrimary),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(widget.title, style: context.typography.bodyStrong!.copyWith(color: palette.onPrimary)),
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(AppSizes.GAP_M), child: widget.child),
        ],
      ),
    );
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
