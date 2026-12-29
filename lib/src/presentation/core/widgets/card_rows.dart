import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

/// 화면 폭에 맞춰 카드를 1~3개씩 놓은 줄. 같은 줄의 카드는 높이가 같다. 폰은 가로로 들어도 2개까지만 놓는다.
List<Widget> buildCardRows(BuildContext context, {required double width, required List<Widget> cards}) {
  final columnCount = width >= AppSizes.EXPANDED_WIDTH && !context.isPhone ? 3 : (width >= AppSizes.MEDIUM_WIDTH ? 2 : 1);
  return [
    for (var start = 0; start < cards.length; start += columnCount)
      Padding(
        padding: const EdgeInsets.only(bottom: AppSizes.GAP_S),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.GAP_S,
            children: [
              for (var i = start; i < start + columnCount; i++)
                Expanded(child: i < cards.length ? cards[i] : const SizedBox.shrink()),
            ],
          ),
        ),
      ),
  ];
}
