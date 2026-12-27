import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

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
      constraints: const BoxConstraints(
        minHeight: AppSizes.PRIMARY_BUTTON,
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

/// 값을 고르는 칩. 켜지면 체크 아이콘이 붙는다.
class ChoiceButton extends StatelessWidget {
  /// 폰 폭에 묶는 기준 칩 6개가 한 줄로 들어가는 크기
  static const EdgeInsets _PADDING = EdgeInsets.symmetric(horizontal: 10, vertical: AppSizes.GAP_S);

  final String label;
  final bool isOn;
  final IconData? icon;
  final VoidCallback? onPressed;

  const ChoiceButton({super.key, required this.label, required this.onPressed, this.isOn = false, this.icon});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = onPressed == null ? palette.sub : (isOn ? palette.primary : palette.ink);
    final shownIcon = isOn ? FluentIcons.accept : icon;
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
            radius: AppSizes.TOUCH / 2,
            padding: _PADDING,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSizes.GAP_XS,
            children: [
              if (shownIcon != null) Icon(shownIcon, color: foreground, size: AppSizes.ICON_XS),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: (isOn ? context.typography.bodyStrong! : context.typography.body!).copyWith(color: foreground),
                ),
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
