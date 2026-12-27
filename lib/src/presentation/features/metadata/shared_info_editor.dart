import 'package:fluent_ui/fluent_ui.dart';

import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/interviewee_input.dart';
import '../../core/widgets/tool_group.dart';
import '../add_files/add_files_flow.dart';
import 'metadata_view_model.dart';

/// 인터뷰 하나에 하나인 값. 파일을 넘겨도 바뀌지 않는다.
class SharedInfoEditor extends StatelessWidget {
  final MetadataViewModel viewModel;

  const SharedInfoEditor(this.viewModel, {super.key});

  static List<String> _splitKeywords(String text) =>
      [for (final word in text.split(',')) if (word.trim().isNotEmpty) word.trim()];

  static List<String> _splitTags(String text) =>
      [for (final word in text.split(RegExp(r'\s+'))) if (word.isNotEmpty) word];

  @override
  Widget build(BuildContext context) {
    final interview = viewModel.interview!, info = interview.info;
    return ToolGroup(
      icon: FluentIcons.contact,
      title: '공통 정보',
      trailing: interview.hasMultipleFiles
          ? '파일 ${interview.files.length}개 공통 · ${interview.typeSummary}'
          : '${viewModel.file.type.label} · ${viewModel.file.name}',
      semanticsLabel: '인터뷰 공통 정보',
      children: [
        _buildInterviewees(context, info.interviewees),
        _buildField(
          label: '제목',
          isRequired: true,
          value: info.title,
          onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(title: text, isTitleEdited: true)),
        ),
        _buildField(
          label: '질문자',
          isRequired: true,
          value: info.interviewer,
          onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(interviewer: text)),
        ),
        _buildMoreToggle(context),
        if (viewModel.isMoreOpen) ..._buildMoreFields(context),
        MenuButton(
          icon: FluentIcons.add,
          label: '이 인터뷰에 파일 추가',
          onPressed: () => startAddFiles(context, isForOpenInterview: true),
        ),
      ],
    );
  }

  Widget _buildInterviewees(BuildContext context, List<String> interviewees) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Text.rich(
            TextSpan(
              text: '누가 답변하나요? ',
              style: context.typography.bodyStrong,
              children: [
                TextSpan(text: '필수  ', style: context.labelStyle.copyWith(color: context.palette.primary)),
                TextSpan(text: '여러 명이면 모두 고르세요', style: context.typography.caption),
              ],
            ),
          ),
          Wrap(
            spacing: AppSizes.GAP_S,
            runSpacing: AppSizes.GAP_S,
            children: [
              for (final name in viewModel.intervieweeOptions)
                ChoiceButton(
                  label: name,
                  isOn: interviewees.contains(name),
                  onPressed: () => viewModel.didTapInterviewee(name),
                ),
            ],
          ),
          IntervieweeInput(onAdd: viewModel.didAddInterviewee),
          if (interviewees.length > 1)
            Text(
              '답변자 ${interviewees.length}명 · ${interviewees.join(', ')}. '
              '녹화는 질문마다 한 사람씩 하고, 다른 답변자는 같은 질문에 이어서 녹화합니다.',
              style: context.typography.caption,
            ),
        ],
      );

  Widget _buildMoreToggle(BuildContext context) => Semantics(
        button: true,
        expanded: viewModel.isMoreOpen,
        child: HoverButton(
          onPressed: viewModel.didTapMore,
          builder: (context, states) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
            child: Row(
              children: [
                Expanded(child: Text('추가 정보 (선택)', style: context.typography.bodyStrong)),
                Icon(viewModel.isMoreOpen ? FluentIcons.chevron_up : FluentIcons.chevron_down, size: AppSizes.ICON_XS),
              ],
            ),
          ),
        ),
      );

  List<Widget> _buildMoreFields(BuildContext context) {
    final info = viewModel.interview!.info;
    return [
      _buildField(
        label: '주제',
        value: info.subject,
        onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(subject: text)),
      ),
      _buildField(
        label: '상황',
        value: info.situation,
        placeholder: '예: 취부 단차 1.5mm',
        onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(situation: text)),
      ),
      _buildField(
        label: '작업 번호',
        value: info.job,
        onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(job: text)),
      ),
      _buildField(
        label: '키워드',
        value: info.keywords.join(', '),
        placeholder: '쉼표로 구분',
        normalize: (text) => _splitKeywords(text).join(', '),
        onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(keywords: _splitKeywords(text))),
      ),
      _buildField(
        label: '태그',
        value: info.tags.join(' '),
        placeholder: '#태그',
        normalize: (text) => _splitTags(text).join(' '),
        onChanged: (text) => viewModel.didEditInfo((i) => i.copyWith(tags: _splitTags(text))),
      ),
      Text('준비 일시와 인터뷰 일시는 자동 기록됩니다.', style: context.typography.caption),
    ];
  }

  Widget _buildField({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
    bool isRequired = false,
    String? placeholder,
    String Function(String text)? normalize,
  }) =>
      LabeledField(
        label: label,
        isRequired: isRequired,
        child: BoundTextBox(
          key: ValueKey('$label-${viewModel.interview!.id}'),
          value: value,
          onChanged: onChanged,
          semanticsLabel: isRequired ? '$label, 필수' : label,
          placeholder: placeholder,
          normalize: normalize,
        ),
      );
}
