import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';
import 'surface_card.dart';
import 'swipe_area.dart';

/// 묶은 파일을 하나씩 넘기는 줄. 버튼이 기본이고 밀기는 보조다. 파일이 여러 개일 때만 쓴다.
class FileSwitcher extends StatelessWidget {
  final int index;
  final int count;
  final String summary;

  /// 녹화 중에는 파일을 바꿀 수 없다.
  final bool isLocked;
  final ValueChanged<int> onStep;
  final VoidCallback onOpenList;

  const FileSwitcher({
    super.key,
    required this.index,
    required this.count,
    required this.summary,
    required this.onStep,
    required this.onOpenList,
    this.isLocked = false,
  });

  @override
  Widget build(BuildContext context) => isLocked ? _buildLocked(context) : _buildSwitcher(context);

  Widget _buildLocked(BuildContext context) => Semantics(
        container: true,
        label: '파일 전환',
        child: SurfaceCard(
          child: Row(
            spacing: AppSizes.GAP_S,
            children: [
              const Icon(FluentIcons.lock, size: AppSizes.ICON_S),
              Text('파일 ${index + 1} / $count', style: context.typography.bodyStrong),
              Expanded(child: Text('녹화 중에는 파일을 바꿀 수 없습니다', style: context.typography.caption)),
            ],
          ),
        ),
      );

  Widget _buildSwitcher(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: '파일 전환, 파일 ${index + 1}/$count. 좌우로 미는 대신 이전 파일, 다음 파일 버튼을 써도 됩니다',
        child: SwipeArea(
          onStep: onStep,
          child: Column(
            spacing: AppSizes.GAP_XS,
            children: [
              IntrinsicHeight(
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
              ExcludeSemantics(child: Text('← 밀어서 파일 넘기기 →', style: context.typography.caption)),
            ],
          ),
        ),
      );

  Widget _buildStepButton(IconData icon, String name, int? step) => SizedBox(
        width: 68,
        child: IconAction(
          icon: icon,
          name: name,
          label: name,
          onPressed: step == null ? null : () => onStep(step),
        ),
      );

  Widget _buildListButton(BuildContext context) => Semantics(
        button: true,
        label: '인터뷰 파일 목록, 파일 ${index + 1}/$count, $summary',
        onTap: onOpenList,
        excludeSemantics: true,
        child: Button(
          onPressed: onOpenList,
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
