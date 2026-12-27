import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

/// 바깥 값과 이어진 입력란. 입력하는 동안에는 커서와 조합 중인 글자를 건드리지 않는다.
class BoundTextBox extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String semanticsLabel;
  final String? placeholder;
  final IconData? prefixIcon;
  final int maxLines;

  /// 입력한 글자를 바깥 값의 모양으로 바꾼다(쉼표 목록 등). 결과가 같으면 다시 쓰지 않는다.
  final String Function(String text)? normalize;

  const BoundTextBox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticsLabel,
    this.placeholder,
    this.prefixIcon,
    this.maxLines = 1,
    this.normalize,
  });

  @override
  State<BoundTextBox> createState() => _BoundTextBoxState();
}

class _BoundTextBoxState extends State<BoundTextBox> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(BoundTextBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = _controller.text;
    if ((widget.normalize?.call(text) ?? text) != widget.value) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextBox(
        controller: _controller,
        onChanged: widget.onChanged,
        semanticsLabel: widget.semanticsLabel,
        placeholder: widget.placeholder,
        prefixIcon: widget.prefixIcon,
        maxLines: widget.maxLines,
      );
}

/// 장갑을 끼고 누를 수 있게 키운 입력란
class AppTextBox extends StatelessWidget {
  final TextEditingController controller;
  final String semanticsLabel;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? placeholder;
  final int maxLines;
  final bool isObscured;
  final bool hasAutofocus;
  final Iterable<String>? autofillHints;
  final IconData? prefixIcon;
  final Widget? suffix;

  const AppTextBox({
    super.key,
    required this.controller,
    required this.semanticsLabel,
    this.onChanged,
    this.onSubmitted,
    this.placeholder,
    this.maxLines = 1,
    this.isObscured = false,
    this.hasAutofocus = false,
    this.autofillHints,
    this.prefixIcon,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final transparent = palette.surface.withValues(alpha: 0);
    return Semantics(
      label: semanticsLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
        child: TextBox(
          controller: controller,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          placeholder: placeholder,
          minLines: maxLines == 1 ? null : 2,
          maxLines: maxLines,
          obscureText: isObscured,
          autofocus: hasAutofocus,
          autofillHints: autofillHints,
          prefix: prefixIcon == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: AppSizes.GAP_L),
                  child: Icon(prefixIcon, size: AppSizes.ICON_S, color: palette.sub),
                ),
          suffix: suffix,
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_M),
          style: context.typography.body,
          placeholderStyle: context.typography.body!.copyWith(color: palette.sub),
          cursorColor: palette.primary,
          // fluent_ui의 아래쪽 선은 감추고 사방 테두리로 바꾼다.
          highlightColor: transparent,
          unfocusedColor: transparent,
          decoration: WidgetStateProperty.resolveWith(
            (states) => BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
              border: Border.all(
                color: states.isFocused ? palette.primary : palette.lineStrong,
                width: states.isFocused ? AppSizes.BORDER_STRONG : AppSizes.BORDER,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 이름을 위에 붙인 입력란
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;

  /// 이름 옆에 `필수`를 붙인다.
  final bool isRequired;

  const LabeledField({super.key, required this.label, required this.child, this.isRequired = false});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          ExcludeSemantics(
            child: Row(
              spacing: AppSizes.GAP_S,
              children: [
                Text(label, style: context.typography.bodyStrong),
                if (isRequired) const RequiredMark(),
              ],
            ),
          ),
          child,
        ],
      );
}

class RequiredMark extends StatelessWidget {
  const RequiredMark({super.key});

  @override
  Widget build(BuildContext context) =>
      Text('필수', style: context.labelStyle.copyWith(color: context.palette.primary));
}
