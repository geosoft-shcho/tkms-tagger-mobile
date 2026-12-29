import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

/// 뜻이 아이콘으로 분명한 버튼. 이름은 툴팁과 화면 읽기 프로그램에 항상 알린다.
class IconAction extends StatelessWidget {
  final IconData icon;

  /// 화면 읽기 프로그램과 툴팁에 쓰는 이름
  final String name;
  final VoidCallback? onPressed;

  /// 아이콘 아래에 함께 쓰는 이름
  final String? label;

  /// 켜고 끄는 버튼의 상태
  final bool? isOn;

  /// 상세 도구를 여는 버튼의 상태
  final bool? isExpanded;

  /// 0보다 크면 오른쪽 위에 붙이는 개수
  final int count;

  /// 켜짐이 아니어도 채운 배경으로 강조한다.
  final bool isFilled;

  /// 카드 안의 메뉴처럼 바탕 없이 아이콘만 둘 때 끈다.
  final bool hasFill;

  const IconAction({
    super.key,
    required this.icon,
    required this.name,
    required this.onPressed,
    this.label,
    this.isOn,
    this.isExpanded,
    this.count = 0,
    this.isFilled = false,
    this.hasFill = true,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isHighlighted = isFilled || (isOn ?? false) || (isExpanded ?? false);
    final isEnabled = onPressed != null;
    final foreground = !isEnabled ? palette.sub : (isHighlighted ? palette.onPrimary : palette.ink);
    final transparent = palette.surface.withValues(alpha: 0);
    return Semantics(
      container: true,
      button: true,
      enabled: isEnabled,
      label: name,
      toggled: isOn,
      expanded: isExpanded,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: AppSizes.TOUCH,
            minHeight: label == null ? AppSizes.TOUCH : AppSizes.LABELED_TOUCH,
          ),
          child: IconButton(
            onPressed: onPressed,
            style: palette.createButtonStyle(
              fill: isHighlighted ? palette.primary : (hasFill ? palette.neutralSoft : transparent),
              foreground: foreground,
              // 누를 수 없는 버튼은 바탕을 없애 누를 수 있는 버튼과 구분한다.
              disabledFill: transparent,
              radius: AppSizes.RADIUS_M,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: AppSizes.GAP_XS),
            ),
            icon: Opacity(opacity: isEnabled ? 1 : 0.6, child: _buildContent(context, foreground)),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, Color foreground) => Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(icon, size: AppSizes.ICON_S, color: foreground),
              if (count > 0) Positioned(left: 16, top: -7, child: CountBadge(count)),
            ],
          ),
          if (label != null) ...[
            const SizedBox(height: AppSizes.GAP_XS),
            Text(
              label!,
              textAlign: TextAlign.center,
              style: context.labelStyle.copyWith(color: foreground),
            ),
          ],
        ],
      );
}

/// 아이콘 오른쪽 위에 붙이는 작은 숫자
class CountBadge extends StatelessWidget {
  final int count;

  /// 확인할 문제가 있을 때 빨강을 쓴다.
  final bool isError;

  const CountBadge(this.count, {super.key, this.isError = false});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: isError ? context.palette.recording : context.palette.primary,
          border: Border.all(color: context.palette.surface),
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_FULL),
        ),
        child: Text(
          '$count',
          textAlign: TextAlign.center,
          style: context.labelStyle.copyWith(
            color: isError ? context.palette.onRecording : context.palette.onPrimary,
          ),
        ),
      );
}

/// 도구 버튼 한 줄. 남는 폭을 똑같이 나눠 가진다.
class ToolRow extends StatelessWidget {
  final List<Widget> children;

  const ToolRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_S,
          children: [for (final child in children) Expanded(child: child)],
        ),
      );
}
