import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview.dart';
import '../../../domain/use_cases/browse_use_cases.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/surface_card.dart';
import '../../navigation/app_coordinator.dart';
import '../add_files/add_files_flow.dart';
import '../add_files/add_files_view_model.dart';
import 'home_dialogs.dart';
import 'home_view_model.dart';
import 'interview_card.dart';

/// S01. 파일 선택
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    return OrientationGuard(
      isActive: viewModel.isActive,
      canRotate: false,
      fullscreenBuilder: (_, _) => const SizedBox.shrink(),
      builder: (context, _) => ScreenFrame(
        step: AppStep.home,
        title: viewModel.title,
        onBack: viewModel.isSelecting
            ? () {
                viewModel.didTapCancelSelection();
                return true;
              }
            : null,
        body: _buildBody(context, viewModel),
        footer: viewModel.isSelecting ? _buildSelectionFooter(context, viewModel) : _buildFooter(context, viewModel),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, HomeViewModel viewModel) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          if (viewModel.openInterviewTitle != null)
            Text(
              '열어 둔 인터뷰: ${viewModel.openInterviewTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.caption,
            ),
          PrimaryButton(
            icon: FluentIcons.add,
            label: '파일 추가',
            onPressed: viewModel.isLoading ? null : () => startAddFiles(context),
          ),
        ],
      );

  Widget _buildSelectionFooter(BuildContext context, HomeViewModel viewModel) => Row(
        spacing: AppSizes.GAP_S,
        children: [
          IconAction(icon: FluentIcons.cancel, name: '선택 취소', onPressed: viewModel.didTapCancelSelection),
          Expanded(
            child: PrimaryButton(
              label: viewModel.confirmLabel,
              onPressed: viewModel.pickedFileCount == 0 ? null : () => _handleConfirm(context, viewModel),
            ),
          ),
        ],
      );

  Widget _buildBody(BuildContext context, HomeViewModel viewModel) => ListView(
        key: const PageStorageKey('home'),
        padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
        children: [
          Row(
            spacing: AppSizes.GAP_S,
            children: [
              Expanded(
                child: BoundTextBox(
                  value: viewModel.query,
                  onChanged: viewModel.didChangeQuery,
                  semanticsLabel: '검색',
                  placeholder: '파일명, 태그, 인물 검색',
                  prefixIcon: FluentIcons.search,
                ),
              ),
              if (!viewModel.isSelecting)
                IconAction(
                  icon: FluentIcons.multi_select,
                  name: '여러 개 선택',
                  onPressed: viewModel.didTapSelect,
                ),
            ],
          ),
          const SizedBox(height: AppSizes.GAP_M),
          Wrap(
            spacing: AppSizes.GAP_S,
            runSpacing: AppSizes.GAP_S,
            children: [
              for (final groupBy in GroupBy.values)
                ChoiceButton(
                  label: groupBy.label,
                  isOn: groupBy == viewModel.groupBy,
                  onPressed: () => viewModel.didTapGroupBy(groupBy),
                ),
            ],
          ),
          if (viewModel.groupBy == GroupBy.person) ...[
            const SizedBox(height: AppSizes.GAP_S),
            Row(
              spacing: AppSizes.GAP_S,
              children: [
                for (final (role, label) in const [
                  (PersonRole.interviewee, '답변자별'),
                  (PersonRole.interviewer, '질문자별'),
                ])
                  Expanded(
                    child: ChoiceButton(
                      label: label,
                      isOn: role == viewModel.personRole,
                      onPressed: () => viewModel.didTapPersonRole(role),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSizes.GAP_M),
          ..._buildNotices(viewModel),
          ..._buildGroups(context, viewModel),
        ],
      );

  List<Widget> _buildNotices(HomeViewModel viewModel) => [
        if (viewModel.isServerOnly)
          const _Notice(child: Text('TKMS 서버 파일만 보입니다. 선택을 취소하면 전체 목록으로 돌아갑니다.')),
        if (viewModel.condition.isBlocked)
          const _Notice(child: Text('서버 파일은 기기에 받아 둔 것만 열 수 있습니다.'))
        else if (viewModel.suggestedDownloadCount > 0)
          _Notice(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.GAP_S,
              children: [
                const Text('통신이 될 때 미리 받아 두세요'),
                ChoiceButton(
                  icon: FluentIcons.download,
                  label: '${viewModel.suggestedDownloadCount}개 모두 받기',
                  onPressed: viewModel.didTapDownloadAll,
                ),
              ],
            ),
          ),
      ];

  List<Widget> _buildGroups(BuildContext context, HomeViewModel viewModel) {
    if (viewModel.isLoading) {
      return const [Padding(padding: EdgeInsets.all(AppSizes.GAP_XL * 2), child: Center(child: ProgressRing()))];
    }
    if (viewModel.hasNoFiles) {
      return const [
        _EmptyMessage(
          icon: FluentIcons.folder_horizontal,
          title: '파일이 없습니다',
          detail: '아래 버튼으로 첫 파일을 추가하세요.',
        ),
      ];
    }
    final interviewsByGroup = viewModel.interviewsByGroup;
    if (interviewsByGroup.isEmpty) {
      return [
        _EmptyMessage(
          icon: FluentIcons.search,
          title: '검색 결과가 없습니다',
          detail: '다른 단어로 찾아 보세요.',
          action: ChoiceButton(label: '검색어 지우기', onPressed: () => viewModel.didChangeQuery('')),
        ),
      ];
    }
    return [
      for (final MapEntry(key: group, value: interviews) in interviewsByGroup.entries) ...[
        _GroupHeader(
          title: group,
          count: interviews.length,
          isCollapsed: viewModel.isCollapsed(group),
          onTap: () => viewModel.didTapGroup(group),
        ),
        const SizedBox(height: AppSizes.GAP_S),
        if (!viewModel.isCollapsed(group)) ..._buildCardRows(context, viewModel, interviews),
      ],
    ];
  }

  List<Widget> _buildCardRows(BuildContext context, HomeViewModel viewModel, List<Interview> interviews) {
    final width = MediaQuery.sizeOf(context).width;
    final columnCount = width >= AppSizes.EXPANDED_WIDTH ? 3 : (width >= AppSizes.MEDIUM_WIDTH ? 2 : 1);
    return [
      for (var start = 0; start < interviews.length; start += columnCount)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.GAP_S),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.GAP_S,
              children: [
                for (var i = start; i < start + columnCount; i++)
                  Expanded(
                    child: i < interviews.length
                        ? _buildCard(context, viewModel, interviews[i])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _buildCard(BuildContext context, HomeViewModel viewModel, Interview interview) => InterviewCard(
        interview: interview,
        statusText: viewModel.statusTextOf(interview),
        isSelecting: viewModel.isSelecting,
        pickedOrder: viewModel.pickedOrderOf(interview),
        blockedReason: viewModel.blockedReasonOf(interview),
        onTap: () =>
            viewModel.isSelecting ? viewModel.didTogglePick(interview) : _handleOpen(context, viewModel, interview),
        onTapMenu: () => _handleMenu(context, viewModel, interview),
      );

  Future<void> _handleOpen(BuildContext context, HomeViewModel viewModel, Interview interview) async {
    if (await _ensureDownloaded(context, viewModel, [interview])) viewModel.didOpen(interview);
  }

  Future<void> _handleConfirm(BuildContext context, HomeViewModel viewModel) async {
    if (await _ensureDownloaded(context, viewModel, viewModel.pickedInterviews)) await viewModel.didConfirmPicks();
  }

  Future<bool> _ensureDownloaded(
    BuildContext context,
    HomeViewModel viewModel,
    List<Interview> interviews,
  ) async {
    if (interviews.every((i) => i.isDownloaded)) return true;
    if (!interviews.every(viewModel.canOpen)) {
      await showAppDialog<void>(context, (_) => const NeedConnectionDialog());
      return false;
    }
    final isDone = await showAppDialog<bool>(
      context,
      (_) => ChangeNotifierProvider.value(value: viewModel, child: DownloadDialog(interviews: interviews)),
    );
    return isDone ?? false;
  }

  Future<void> _handleMenu(BuildContext context, HomeViewModel viewModel, Interview interview) async {
    final choice = await showAppDialog<CardMenuChoice>(
      context,
      (_) => ChangeNotifierProvider.value(value: viewModel, child: CardMenuDialog(interview: interview)),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case CardMenuChoice.editInfo:
        viewModel.didTapEditInfo(interview);
      case CardMenuChoice.replaceFile:
        final addFilesViewModel = context.read<AddFilesViewModel>();
        final files = await pickDeviceFiles(context);
        if (files.isNotEmpty) await addFilesViewModel.replaceFile(interview.id, files.first);
      case CardMenuChoice.download:
        await viewModel.didTapDownload(interview.id);
      case CardMenuChoice.purge:
        await viewModel.didTapPurge(interview.id);
      case CardMenuChoice.delete:
        await viewModel.didTapDelete(interview.id);
    }
  }
}

class _Notice extends StatelessWidget {
  final Widget child;

  const _Notice({required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSizes.GAP_M),
        child: SurfaceCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.GAP_M,
            children: [
              Icon(FluentIcons.info, size: AppSizes.ICON_S, color: context.palette.primary),
              Expanded(child: child),
            ],
          ),
        ),
      );
}

class _EmptyMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  const _EmptyMessage({required this.icon, required this.title, required this.detail, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.GAP_XL * 2, horizontal: AppSizes.GAP_M),
        child: Column(
          spacing: AppSizes.GAP_S,
          children: [
            Icon(icon, size: AppSizes.TOUCH, color: context.palette.lineStrong),
            const SizedBox(height: AppSizes.GAP_XS),
            Text(title, style: context.typography.bodyLarge),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: context.typography.body!.copyWith(color: context.palette.sub),
            ),
            if (action != null) Padding(padding: const EdgeInsets.only(top: AppSizes.GAP_S), child: action),
          ],
        ),
      );
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _GroupHeader({
    required this.title,
    required this.count,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: !isCollapsed,
        label: '$title $count개, ${isCollapsed ? '펼치기' : '접기'}',
        onTap: onTap,
        excludeSemantics: true,
        child: HoverButton(
          onPressed: onTap,
          builder: (context, states) => Container(
            constraints: const BoxConstraints(minHeight: AppSizes.TOUCH),
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.GAP_XS, vertical: AppSizes.GAP_S),
            child: Row(
              spacing: AppSizes.GAP_S,
              children: [
                Expanded(
                  child: Row(
                    spacing: AppSizes.GAP_S,
                    children: [
                      Flexible(child: Text(title, style: context.typography.bodyStrong)),
                      StatusBadge(label: '$count'),
                    ],
                  ),
                ),
                Icon(
                  isCollapsed ? FluentIcons.chevron_down : FluentIcons.chevron_up,
                  size: AppSizes.ICON_XS,
                  color: context.palette.sub,
                ),
              ],
            ),
          ),
        ),
      );
}
