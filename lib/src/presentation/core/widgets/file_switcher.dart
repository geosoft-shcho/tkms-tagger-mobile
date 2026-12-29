import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';
import 'swipe_area.dart';

/// 묶은 파일을 하나씩 넘기는 줄. 버튼이 기본이고 밀기는 보조다. 파일이 여러 개일 때만 쓴다.
class FileSwitcher extends StatelessWidget {
  final int index;
  final int count;
  final String summary;

  final ValueChanged<int> onStep;
  final VoidCallback onOpenList;

  /// 끄면 자리는 지키고 넘길 수 없다.
  final bool isEnabled;

  /// 높이가 빠듯한 화면에서 줄의 위아래 여백을 줄인다.
  final bool isCompact;

  const FileSwitcher({
    super.key,
    required this.index,
    required this.count,
    required this.summary,
    required this.onStep,
    required this.onOpenList,
    this.isEnabled = true,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: '파일 전환, 파일 ${index + 1}/$count. 좌우로 미는 대신 이전 파일, 다음 파일 버튼을 써도 됩니다',
        child: SwipeArea(
          isEnabled: isEnabled,
          onStep: onStep,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.GAP_S,
              children: [
                _buildStepButton(FluentIcons.chevron_left, '이전 파일', index > 0 ? -1 : null),
                Expanded(child: _buildListButton(context)),
                _buildStepButton(FluentIcons.chevron_right, '다음 파일', index < count - 1 ? 1 : null),
              ],
            ),
          ),
        ),
      );

  Widget _buildStepButton(IconData icon, String name, int? step) => IconAction(
        icon: icon,
        name: name,
        onPressed: step == null || !isEnabled ? null : () => onStep(step),
      );

  Widget _buildListButton(BuildContext context) => Semantics(
        button: true,
        enabled: isEnabled,
        label: '인터뷰 파일 목록, 파일 ${index + 1}/$count, $summary',
        onTap: isEnabled ? onOpenList : null,
        excludeSemantics: true,
        child: Button(
          onPressed: isEnabled ? onOpenList : null,
          style: isCompact
              ? const ButtonStyle(
                  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: AppSizes.GAP_S, vertical: 2)),
                )
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('파일 ${index + 1} / $count', style: context.typography.bodyStrong),
              Text(
                summary,
                textAlign: TextAlign.center,
                style: context.typography.caption,
              ),
            ],
          ),
        ),
      );
}
