import 'package:fluent_ui/fluent_ui.dart';

import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/interviewee_input.dart';
import '../../core/widgets/surface_card.dart';
import 'metadata_view_model.dart';

/// 시작하려면 꼭 골라야 하는 답변자
class IntervieweePicker extends StatelessWidget {
  final MetadataViewModel viewModel;

  const IntervieweePicker(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final interviewees = viewModel.interview!.info.interviewees;
    return SurfaceCard(
      isHighlighted: interviewees.isEmpty,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Row(
            spacing: AppSizes.GAP_S,
            children: [
              Flexible(child: Text('누가 답변하나요?', style: context.typography.bodyStrong)),
              const RequiredMark(),
            ],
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
              ChoiceButton(icon: FluentIcons.add, label: '다른 사람', onPressed: () => _handleAdd(context)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleAdd(BuildContext context) async {
    final name = await showAppDialog<String>(
      context,
      (context) => AppDialog(
        title: '답변자 추가',
        children: [IntervieweeInput(onAdd: (name) => Navigator.of(context).pop(name))],
      ),
    );
    if (name != null) await viewModel.didAddInterviewee(name);
  }
}
