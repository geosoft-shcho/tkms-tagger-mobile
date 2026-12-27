import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 문서의 `이전 쪽`, `2 / 5쪽`, `다음 쪽`. 도구 줄 안에 다른 버튼과 함께 놓는다.
List<Widget> buildPageActions(
  BuildContext context, {
  required MediaType type,
  required int page,
  required int pageCount,
  required ValueChanged<int> onStep,
}) {
  final unit = type.pageUnit;
  return [
    IconAction(
      icon: FluentIcons.chevron_left,
      name: '이전 $unit',
      label: '이전 $unit',
      onPressed: page > 1 ? () => onStep(-1) : null,
    ),
    Center(
      child: Text('$page / $pageCount$unit', textAlign: TextAlign.center, style: context.typography.bodyStrong),
    ),
    IconAction(
      icon: FluentIcons.chevron_right,
      name: '다음 $unit',
      label: '다음 $unit',
      onPressed: page < pageCount ? () => onStep(1) : null,
    ),
  ];
}
