import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../themes/app_theme.dart';
import 'app_buttons.dart';
import 'icon_action.dart';

/// 질문에 붙이는 CARO 인과 범위. 누른 순서대로 이어 붙이고, 다시 누르면 뺀다. 같은 글자는 한 번만 들어간다.
class CaroPicker extends StatefulWidget {
  /// 지금까지 누른 순서. 예: `CAR`
  final String order;
  final ValueChanged<String> onChanged;

  const CaroPicker({super.key, required this.order, required this.onChanged});

  @override
  State<CaroPicker> createState() => _CaroPickerState();
}

class _CaroPickerState extends State<CaroPicker> {
  bool _isHelpOpen = false;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'CARO 인과 범위 ',
                    style: context.typography.bodyStrong,
                    children: [TextSpan(text: '선택', style: context.typography.caption)],
                  ),
                ),
              ),
              IconAction(
                icon: FluentIcons.info,
                name: 'CARO 뜻',
                isExpanded: _isHelpOpen,
                hasFill: false,
                onPressed: () => setState(() => _isHelpOpen = !_isHelpOpen),
              ),
            ],
          ),
          if (_isHelpOpen)
            for (final code in CaroCode.values) _buildHelp(context, code),
          Row(
            spacing: AppSizes.GAP_S,
            children: [for (final code in CaroCode.values) Expanded(child: _buildCode(code))],
          ),
          _buildPreview(context),
        ],
      );

  /// `C 조건 Context` 아래에 무엇이 들어가는지 적는다.
  Widget _buildHelp(BuildContext context, CaroCode code) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: '${code.title} ',
              style: context.typography.bodyStrong,
              children: [TextSpan(text: code.englishName, style: context.typography.caption)],
            ),
          ),
          Text(code.description, style: context.typography.caption),
        ],
      );

  Widget _buildCode(CaroCode code) {
    final order = widget.order, letter = code.letter;
    final index = order.indexOf(letter);
    return ChoiceButton(
      label: letter,
      detail: code.label,
      isOn: index >= 0,
      order: index < 0 ? null : index + 1,
      onPressed: () => widget.onChanged(index < 0 ? '$order$letter' : order.replaceAll(letter, '')),
    );
  }

  /// 서버로 보낼 값
  Widget _buildPreview(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_M, vertical: AppSizes.GAP_S),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: context.palette.neutralSoft,
            borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
          ),
          child: widget.order.isEmpty
              ? Text('보낼 값이 여기에 보입니다', style: context.typography.caption)
              : Text.rich(
                  TextSpan(
                    text: '보낼 값 ',
                    style: context.typography.caption,
                    children: [TextSpan(text: widget.order, style: context.typography.bodyStrong)],
                  ),
                ),
        ),
      );
}
