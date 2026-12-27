import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'surface_card.dart';

class AccordionItem {
  final String id;
  final String title;
  final String summary;

  /// 펼쳤을 때만 부른다.
  final WidgetBuilder builder;

  const AccordionItem({required this.id, required this.title, required this.summary, required this.builder});
}

/// 한 번에 하나만 펼치는 목록. 무엇을 펼쳤는지는 화면이 ID로 기억한다.
class AccordionList extends StatelessWidget {
  final List<AccordionItem> items;
  final String? openId;
  final ValueChanged<String> onToggle;

  const AccordionList({super.key, required this.items, required this.openId, required this.onToggle});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          for (final item in items)
            _AccordionTile(
              key: ValueKey(item.id),
              item: item,
              isOpen: item.id == openId,
              onToggle: () => onToggle(item.id),
            ),
        ],
      );
}

class _AccordionTile extends StatefulWidget {
  final AccordionItem item;
  final bool isOpen;
  final VoidCallback onToggle;

  const _AccordionTile({super.key, required this.item, required this.isOpen, required this.onToggle});

  @override
  State<_AccordionTile> createState() => _AccordionTileState();
}

class _AccordionTileState extends State<_AccordionTile> {
  @override
  void didUpdateWidget(_AccordionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) _showHeader();
  }

  /// 위 항목이 접히면서 제목이 화면 밖으로 밀리지 않게 한다.
  void _showHeader() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(context);
      });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      isHighlighted: widget.isOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          if (widget.isOpen) ...[
            Container(height: AppSizes.BORDER, color: palette.line),
            Padding(padding: const EdgeInsets.all(AppSizes.GAP_M), child: widget.item.builder(context)),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Semantics(
        container: true,
        button: true,
        expanded: widget.isOpen,
        label: '${widget.item.title}, ${widget.item.summary}',
        onTap: widget.onToggle,
        excludeSemantics: true,
        child: HoverButton(
          onPressed: widget.onToggle,
          builder: (context, states) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_L, vertical: AppSizes.GAP_M),
              child: Row(
                spacing: AppSizes.GAP_M,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.item.title, style: context.typography.bodyStrong),
                        Text(widget.item.summary, style: context.typography.caption),
                      ],
                    ),
                  ),
                  Icon(
                    widget.isOpen ? FluentIcons.chevron_up : FluentIcons.chevron_down,
                    size: AppSizes.ICON_XS,
                    color: widget.isOpen ? context.palette.primary : context.palette.sub,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
