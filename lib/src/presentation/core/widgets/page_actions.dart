import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 문서의 `‹ 2 / 5쪽 ›`
class PageActions extends StatelessWidget {
  final MediaType type;
  final int page;
  final int pageCount;
  final ValueChanged<int> onStep;

  const PageActions({
    super.key,
    required this.type,
    required this.page,
    required this.pageCount,
    required this.onStep,
  });

  @override
  Widget build(BuildContext context) => Row(
        spacing: AppSizes.GAP_S,
        children: [
          IconAction(
            icon: FluentIcons.chevron_left,
            name: '이전 ${type.pageUnit}',
            onPressed: page > 1 ? () => onStep(-1) : null,
          ),
          Expanded(
            child: Text(
              '$page / $pageCount${type.pageUnit}',
              textAlign: TextAlign.center,
              style: context.typography.bodyStrong,
            ),
          ),
          IconAction(
            icon: FluentIcons.chevron_right,
            name: '다음 ${type.pageUnit}',
            onPressed: page < pageCount ? () => onStep(1) : null,
          ),
        ],
      );
}
