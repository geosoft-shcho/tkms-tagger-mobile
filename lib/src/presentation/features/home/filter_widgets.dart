import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview_filter.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import 'home_view_model.dart';

String _labelOf(String value) => value == InterviewFilter.UNASSIGNED ? '미지정' : value;

/// 찾은 개수와 걸린 조건. 조건을 누르면 빠진다.
class AppliedFilters extends StatelessWidget {
  final int resultCount;

  const AppliedFilters({super.key, required this.resultCount});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    final filter = viewModel.filter;
    return Wrap(
      spacing: AppSizes.GAP_S,
      runSpacing: AppSizes.GAP_S,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(liveRegion: true, child: Text('인터뷰 $resultCount개', style: context.typography.caption)),
        for (final MapEntry(key: field, value: values) in filter.valuesByField.entries)
          for (final value in values) _buildChip(context, viewModel, field, value),
        if (filter.valueCount > 0) LinkButton(label: '초기화', onPressed: viewModel.didTapClearFilter),
      ],
    );
  }

  Widget _buildChip(BuildContext context, HomeViewModel viewModel, FilterField field, String value) {
    final palette = context.palette;
    void handleRemove() => viewModel.didToggleFilter(field, value);
    // 미지정은 어느 기준인지 함께 적어야 구분된다.
    final label = value == InterviewFilter.UNASSIGNED ? '${field.label} 미지정' : value;
    return Semantics(
      container: true,
      button: true,
      label: '${field.label} ${_labelOf(value)} 조건 빼기',
      onTap: handleRemove,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
        child: Button(
          onPressed: handleRemove,
          style: palette.createButtonStyle(
            fill: palette.primarySoft,
            foreground: palette.primary,
            borderColor: palette.primary,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_S),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSizes.GAP_S,
            children: [
              Flexible(child: Text(label, style: context.typography.caption!.copyWith(color: palette.primary))),
              Icon(FluentIcons.cancel, size: AppSizes.ICON_XS, color: palette.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// 조건을 모두 고르는 시트. 고르는 대로 뒤의 목록과 개수가 바뀐다.
class FilterDialog extends StatefulWidget {
  const FilterDialog({super.key});

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog> {
  /// 값이 많은 기준은 처음에 이만큼만 보인다.
  static const int _SHORT_COUNT = 5;

  final Set<FilterField> _expandedFields = {};

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    return AppDialog(
      title: '필터',
      footer: Row(
        spacing: AppSizes.GAP_S,
        children: [
          ChoiceButton(
            label: '초기화',
            onPressed: viewModel.filter.valueCount == 0 ? null : viewModel.didTapClearFilter,
          ),
          Expanded(
            child: PrimaryButton(
              label: '${viewModel.foundInterviews.length}개 보기',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
      children: [for (final field in FilterField.values) _buildField(context, viewModel, field)],
    );
  }

  Widget _buildField(BuildContext context, HomeViewModel viewModel, FilterField field) {
    final options = viewModel.optionsOf(field);
    final isShort = !_expandedFields.contains(field) && options.length > _SHORT_COUNT + 1;
    final shown = [
      for (final (index, option) in options.indexed)
        if (!isShort || index < _SHORT_COUNT || viewModel.filter.contains(field, option)) option,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.GAP_S,
      children: [
        Semantics(header: true, child: Text(field.label, style: context.typography.bodyStrong)),
        Wrap(
          spacing: AppSizes.GAP_S,
          runSpacing: AppSizes.GAP_S,
          children: [
            for (final option in shown)
              ChoiceButton(
                label: _labelOf(option),
                isOn: viewModel.filter.contains(field, option),
                onPressed: () => viewModel.didToggleFilter(field, option),
              ),
            if (shown.length < options.length)
              LinkButton(
                label: '${options.length - shown.length}개 더 보기',
                onPressed: () => setState(() => _expandedFields.add(field)),
              ),
          ],
        ),
      ],
    );
  }
}
