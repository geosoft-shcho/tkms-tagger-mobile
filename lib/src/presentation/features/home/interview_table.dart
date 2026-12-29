import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/interview.dart';
import '../../core/format.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/surface_card.dart';

/// 표에 보이는 열. 좁으면 뒤로 뺀 값을 이름 아래에 적는다.
enum _Layout {
  /// 이름, 상태
  narrow,

  /// 이름, 답변자, 날짜, 상태
  medium,

  /// 이름, 주제, 답변자, 태그, 날짜, 상태
  wide;

  /// 폰은 가로로 들어도 [medium]까지만 쓴다.
  static _Layout of(BuildContext context, double width) {
    if (width >= AppSizes.EXPANDED_WIDTH && !context.isPhone) return wide;
    return width >= AppSizes.MEDIUM_WIDTH ? medium : narrow;
  }
}

/// 인터뷰 목록. 한 줄이 인터뷰 하나이고, 파일이 하나든 여럿이든 같은 모양이다.
class InterviewTable extends StatelessWidget {
  static const String _UNASSIGNED = '미지정';

  final List<Interview> interviews;

  /// 화면의 폭. 보이는 열을 정한다.
  final double width;

  /// 상태 아래에 적는 보관 위치. 적을 것이 없으면 빈 글자
  final String Function(Interview interview) storageTextOf;
  final ValueChanged<Interview> onOpen;
  final ValueChanged<Interview> onOpenMenu;

  const InterviewTable({
    super.key,
    required this.interviews,
    required this.width,
    required this.storageTextOf,
    required this.onOpen,
    required this.onOpenMenu,
  });

  @override
  Widget build(BuildContext context) {
    final layout = _Layout.of(context, width);
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _buildHeader(context, layout),
          for (final interview in interviews) _buildRow(context, layout, interview),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, _Layout layout) {
    Widget title(String text) => Text(
          text,
          style: context.typography.caption!.copyWith(fontWeight: FontWeight.w600),
        );
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSizes.GAP_M, 10, AppSizes.TOUCH, 10),
        decoration: BoxDecoration(
          color: context.palette.neutralSoft,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSizes.RADIUS_L)),
        ),
        child: _buildCells(
          context,
          layout,
          name: title('이름'),
          subject: title('주제'),
          interviewees: title('답변자'),
          tags: title('태그'),
          date: title('날짜'),
          status: title('상태'),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, _Layout layout, Interview interview) => Container(
        key: ValueKey(interview.id),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.palette.line))),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                child: HoverButton(
                  onPressed: () => onOpen(interview),
                  builder: (context, states) => Container(
                    color: states.isPressed ? context.palette.neutralSoft : null,
                    constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
                    padding: const EdgeInsets.fromLTRB(AppSizes.GAP_M, 10, 0, 10),
                    child: _buildValues(context, layout, interview),
                  ),
                ),
              ),
            ),
            IconAction(
              icon: FluentIcons.more_vertical,
              name: '${interview.displayName} 메뉴',
              hasFill: false,
              onPressed: () => onOpenMenu(interview),
            ),
          ],
        ),
      );

  Widget _buildValues(BuildContext context, _Layout layout, Interview interview) {
    final info = interview.info;
    final interviewees = info.interviewees.isEmpty ? _UNASSIGNED : info.interviewees.join(', ');
    final date = formatDate(interview.date, DateTime.now());
    final storageText = storageTextOf(interview);
    Widget value(String text) => Text(
          text.isEmpty ? _UNASSIGNED : text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.typography.caption!.copyWith(color: context.palette.ink),
        );
    return _buildCells(
      context,
      layout,
      name: _NameCell(
        interview,
        isNarrow: layout == _Layout.narrow,
        detail: [
          if (interview.hasMultipleFiles) interview.typeSummary,
          if (layout == _Layout.narrow) ...[interviewees, date],
          if (layout == _Layout.medium && info.tags.isNotEmpty) info.tags.join(' '),
        ].join(' · '),
      ),
      subject: value(info.subject),
      interviewees: value(interviewees),
      tags: value(info.tags.join(' ')),
      date: value(date),
      status: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          StatusBadge.interview(interview.status),
          if (storageText.isNotEmpty) Text(storageText, style: context.labelStyle.copyWith(color: context.palette.sub)),
        ],
      ),
    );
  }

  /// 제목 줄과 값 줄이 같은 열 폭을 쓴다. 고정 폭은 글자 크기를 따라 넓어진다.
  Widget _buildCells(
    BuildContext context,
    _Layout layout, {
    required Widget name,
    required Widget subject,
    required Widget interviewees,
    required Widget tags,
    required Widget date,
    required Widget status,
  }) {
    Widget fixed(double width, Widget child) =>
        SizedBox(width: MediaQuery.textScalerOf(context).scale(width), child: child);
    final isWide = layout == _Layout.wide;
    return Row(
      spacing: AppSizes.GAP_S,
      children: [
        Expanded(flex: 5, child: name),
        if (isWide) Expanded(flex: 3, child: subject),
        if (layout != _Layout.narrow) ...[
          fixed(96, interviewees),
          if (isWide) Expanded(flex: 3, child: tags),
          fixed(64, date),
        ],
        fixed(layout == _Layout.narrow ? 92 : 112, status),
      ],
    );
  }
}

/// 첫 파일의 형식과 이름. 여러 개를 묶었으면 파일 수를 붙인다.
class _NameCell extends StatelessWidget {
  final Interview interview;
  final String detail;
  final bool isNarrow;

  const _NameCell(this.interview, {required this.detail, required this.isNarrow});

  @override
  Widget build(BuildContext context) => Row(
        spacing: isNarrow ? AppSizes.GAP_S : AppSizes.GAP_M,
        children: [
          _buildThumbnail(context),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  interview.displayName,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodyStrong!.copyWith(height: 1.3),
                ),
                if (detail.isNotEmpty)
                  Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.typography.caption),
              ],
            ),
          ),
        ],
      );

  Widget _buildThumbnail(BuildContext context) {
    final size = isNarrow ? 32.0 : 40.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: context.palette.primarySoft,
            borderRadius: BorderRadius.circular(AppSizes.RADIUS_S),
          ),
          child: Icon(interview.files.first.type.icon, size: AppSizes.ICON_S, color: context.palette.primary),
        ),
        if (interview.hasMultipleFiles)
          Positioned(
            right: -AppSizes.GAP_XS,
            bottom: -AppSizes.GAP_S,
            child: CountBadge(interview.files.length),
          ),
      ],
    );
  }
}
