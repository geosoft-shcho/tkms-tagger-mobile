import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import 'interview_edit_view_model.dart';

/// 인터뷰 하나에 하나인 값. 고치는 대로 저장한다.
class InterviewInfoDialog extends StatelessWidget {
  const InterviewInfoDialog({super.key});

  static List<String> _splitKeywords(String text) =>
      [for (final word in text.split(',')) if (word.trim().isNotEmpty) word.trim()];

  static List<String> _splitTags(String text) =>
      [for (final word in text.split(RegExp(r'\s+'))) if (word.isNotEmpty) word];

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<InterviewEditViewModel>();
    final info = viewModel.interview!.info;
    return AppDialog(
      title: '인터뷰 정보',
      children: [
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
        PrimaryButton(label: '완료', onPressed: () => Navigator.of(context).pop()),
      ],
    );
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
          value: value,
          onChanged: onChanged,
          semanticsLabel: isRequired ? '$label, 필수' : label,
          placeholder: placeholder,
          normalize: normalize,
        ),
      );
}
