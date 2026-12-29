import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 화면에 하나만 두는 강조 버튼. 폰에서는 가로를 채우고 태블릿에서는 오른쪽에 둔다.
class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// 녹화 시작과 끝은 빨강을 쓴다.
  final bool isRecording;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isRecording = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = switch (onPressed) {
      null => palette.sub,
      _ => isRecording ? palette.onRecording : palette.onPrimary,
    };
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: context.isPhoneLandscape ? AppSizes.TOUCH : AppSizes.PRIMARY_BUTTON,
        minWidth: double.infinity,
      ),
      child: Button(
        onPressed: onPressed,
        style: palette.createButtonStyle(
          fill: isRecording ? palette.recording : palette.primary,
          foreground: foreground,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSizes.GAP_S,
          children: [
            if (icon != null) Icon(icon, color: foreground, size: AppSizes.ICON_S),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: context.typography.bodyLarge!.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 값을 고르는 칩. 켜지면 체크 아이콘이 붙는다. 고른 순서가 있으면 체크 대신 순서 번호를 붙인다.
class ChoiceButton extends StatelessWidget {
  /// 폰 폭에 묶는 기준 칩 6개가 한 줄로 들어가는 크기
  static const EdgeInsets _PADDING = EdgeInsets.symmetric(horizontal: 10, vertical: AppSizes.GAP_S);

  final String label;

  /// [label] 아래에 작게 쓰는 뜻
  final String? detail;
  final bool isOn;
  final IconData? icon;

  /// 고른 순서(1부터)
  final int? order;
  final VoidCallback? onPressed;

  const ChoiceButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isOn = false,
    this.icon,
    this.detail,
    this.order,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = onPressed == null ? palette.sub : (isOn ? palette.primary : palette.ink);
    final shownIcon = isOn ? FluentIcons.accept : icon;
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSizes.GAP_XS,
      children: [
        if (order != null)
          Container(
            constraints: const BoxConstraints(minWidth: AppSizes.ICON_S, minHeight: AppSizes.ICON_S),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: palette.primary, shape: BoxShape.circle),
            child: Text(
              '$order',
              semanticsLabel: '$order번째',
              style: context.typography.caption!.copyWith(color: palette.onPrimary),
            ),
          )
        else if (shownIcon != null)
          Icon(shownIcon, color: foreground, size: AppSizes.ICON_XS),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: (isOn ? context.typography.bodyStrong! : context.typography.body!).copyWith(color: foreground),
          ),
        ),
      ],
    );
    return Semantics(
      toggled: isOn,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.TOUCH, minWidth: AppSizes.TOUCH),
        child: Button(
          onPressed: onPressed,
          style: palette.createButtonStyle(
            fill: isOn ? palette.primarySoft : palette.surface,
            foreground: foreground,
            borderColor: isOn ? palette.primary : palette.lineStrong,
            borderWidth: isOn ? AppSizes.BORDER_STRONG : AppSizes.BORDER,
            radius: AppSizes.RADIUS_M,
            padding: _PADDING,
          ),
          child: detail == null
              ? title
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    title,
                    Text(
                      detail!,
                      textAlign: TextAlign.center,
                      style: context.typography.caption!.copyWith(color: foreground),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 아이콘과 글자를 함께 쓰는 메뉴 항목
class MenuButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const MenuButton({super.key, required this.icon, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isEnabled = onPressed != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
      child: Button(
        onPressed: onPressed,
        style: palette.createButtonStyle(fill: palette.neutralSoft, foreground: palette.ink),
        child: Row(
          spacing: AppSizes.GAP_M,
          children: [
            Icon(icon, size: AppSizes.ICON_S, color: isEnabled ? palette.primary : palette.sub),
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.start,
                style: context.typography.body!.copyWith(color: isEnabled ? palette.ink : palette.sub),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 지금 값을 보여주고, 누르면 고르는 시트나 도구를 연다.
class PickerButton extends StatelessWidget {
  final IconData? icon;
  final String label;

  /// 화면 읽기 프로그램에 알리는 이름
  final String name;

  /// 도구를 여는 버튼의 상태. 시트를 여는 버튼은 null이고 아래 화살표가 붙는다.
  final bool? isExpanded;

  /// 0보다 크면 화살표 대신 붙이고 눈에 띄게 한다.
  final int count;
  final VoidCallback? onPressed;

  const PickerButton({
    super.key,
    required this.label,
    required this.name,
    required this.onPressed,
    this.icon,
    this.isExpanded,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isOn = (isExpanded ?? false) || count > 0;
    final foreground = onPressed == null ? palette.sub : (isOn ? palette.primary : palette.ink);
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      expanded: isExpanded,
      label: count > 0 ? '$name: $label $count개' : '$name: $label',
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
        child: Button(
          onPressed: onPressed,
          style: palette.createButtonStyle(
            fill: palette.surface,
            foreground: foreground,
            borderColor: isOn ? palette.primary : palette.line,
            borderWidth: isOn ? AppSizes.BORDER_STRONG : AppSizes.BORDER,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_XS),
          ),
          child: Row(
            spacing: AppSizes.GAP_S,
            children: [
              if (icon != null) Icon(icon, size: AppSizes.ICON_S, color: foreground),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.start,
                  style: context.typography.caption!.copyWith(color: foreground),
                ),
              ),
              if (count > 0)
                CountBadge(count)
              else if (isExpanded == null)
                Icon(FluentIcons.chevron_down, size: AppSizes.ICON_XS, color: palette.sub),
            ],
          ),
        ),
      ),
    );
  }
}

/// 제목과 설명이 있는 목록 한 줄
class RowButton extends StatelessWidget {
  final String title;
  final String? detail;

  /// 설명을 눈에 띄게 할 때의 색
  final Color? detailColor;
  final IconData? leadingIcon;
  final IconData? icon;
  final bool isCurrent;
  final VoidCallback? onPressed;

  const RowButton({
    super.key,
    required this.title,
    required this.onPressed,
    this.detail,
    this.detailColor,
    this.leadingIcon,
    this.icon,
    this.isCurrent = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = isCurrent ? palette.primary : palette.ink;
    return Semantics(
      selected: isCurrent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
        child: Button(
          onPressed: onPressed,
          style: palette.createButtonStyle(
            fill: palette.surface,
            foreground: foreground,
            padding: const EdgeInsets.symmetric(vertical: AppSizes.GAP_S, horizontal: AppSizes.GAP_XS),
          ),
          child: Row(
            spacing: AppSizes.GAP_M,
            children: [
              if (leadingIcon != null) Icon(leadingIcon, size: AppSizes.ICON_S, color: foreground),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.start,
                      style: context.typography.bodyStrong!.copyWith(color: foreground),
                    ),
                    if (detail != null)
                      Text(
                        detail!,
                        textAlign: TextAlign.start,
                        style: context.typography.caption!.copyWith(color: detailColor),
                      ),
                  ],
                ),
              ),
              if (icon != null) Icon(icon, size: AppSizes.ICON_XS, color: isCurrent ? foreground : palette.sub),
            ],
          ),
        ),
      ),
    );
  }
}

/// 카드 제목 옆에 두는 글자 버튼
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const LinkButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.TOUCH, minWidth: AppSizes.TOUCH),
        child: Button(
          onPressed: onPressed,
          style: context.palette.createButtonStyle(
            fill: context.palette.surface.withValues(alpha: 0),
            foreground: context.palette.primary,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_S),
          ),
          child: Text(label, style: context.typography.bodyStrong!.copyWith(color: context.palette.primary)),
        ),
      );
}
