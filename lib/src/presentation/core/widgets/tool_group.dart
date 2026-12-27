import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';
import 'surface_card.dart';

/// 무엇에 대한 버튼인지 머리글로 먼저 보여주는 카드
class ToolGroup extends StatelessWidget {
  final IconData icon;
  final String title;
  final String trailing;

  /// 화면 읽기 프로그램에 알리는 묶음 이름
  final String semanticsLabel;
  final List<Widget> children;

  const ToolGroup({
    super.key,
    required this.icon,
    required this.title,
    required this.semanticsLabel,
    this.trailing = '',
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: semanticsLabel,
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.GAP_M,
            children: [
              Row(
                spacing: AppSizes.GAP_S,
                children: [
                  Icon(icon, size: AppSizes.ICON_S, color: context.palette.primary),
                  Text(title, style: context.typography.bodyStrong),
                  Expanded(
                    child: Text(
                      trailing,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.typography.caption,
                    ),
                  ),
                ],
              ),
              ...children,
            ],
          ),
        ),
      );
}

/// 묶음 안에서 선으로 나눈 조작 버튼 한 줄 (`질문 1 조작`, `답변 조작`)
class ToolSubgroup extends StatelessWidget {
  final String title;
  final String semanticsLabel;
  final List<Widget> children;

  const ToolSubgroup({super.key, required this.title, required this.semanticsLabel, required this.children});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: semanticsLabel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: AppSizes.BORDER, color: context.palette.line),
            const SizedBox(height: AppSizes.GAP_S),
            Text(title, style: context.labelStyle),
            const SizedBox(height: AppSizes.GAP_S),
            ToolRow(children: children),
          ],
        ),
      );
}
