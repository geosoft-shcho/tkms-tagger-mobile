import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/surface_card.dart';
import '../../navigation/app_coordinator.dart';
import '../add_files/add_files_flow.dart';
import '../add_files/add_files_view_model.dart';
import '../interview_edit/interview_edit_flow.dart';
import 'filter_widgets.dart';
import 'home_dialogs.dart';
import 'home_view_model.dart';
import 'interview_table.dart';

/// S01. 인터뷰 목록. 표의 줄을 눌러 열거나 새 인터뷰를 만든다.
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    return OrientationGuard(
      isActive: viewModel.isActive,
      canEnterFullscreen: false,
      fullscreenBuilder: (_, _) => const SizedBox.shrink(),
      builder: (context, _) => ScreenFrame(
        step: AppStep.home,
        body: _buildBody(context, viewModel),
        footer: _buildFooter(context, viewModel),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, HomeViewModel viewModel) => ScreenFooter(
        button: PrimaryButton(
          icon: FluentIcons.add,
          label: '새 인터뷰',
          onPressed: viewModel.isLoading ? null : () => startAddFiles(context),
        ),
      );

  Widget _buildBody(BuildContext context, HomeViewModel viewModel) => LayoutBuilder(
        builder: (context, constraints) => ListView(
          key: const PageStorageKey('home'),
          padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
          children: [
            if (viewModel.openInterview case final interview?) ...[
              _ContinueCard(
                title: interview.info.title,
                stepName: viewModel.stepOf(interview).label,
                onPressed: () => _handleOpen(context, viewModel, interview),
              ),
              const SizedBox(height: AppSizes.GAP_M),
            ],
            if (viewModel.capturedFileCount > 0)
              _Notice(
                text: '촬영한 파일 ${viewModel.capturedFileCount}개가 남아 있습니다.',
                action: LinkButton(label: '이어서 묶기', onPressed: () => startAddFiles(context)),
              ),
            Row(
              spacing: AppSizes.GAP_S,
              children: [
                Expanded(
                  child: BoundTextBox(
                    value: viewModel.filter.query,
                    onChanged: viewModel.didChangeQuery,
                    semanticsLabel: '검색',
                    placeholder: '파일명, 태그, 인물 검색',
                    prefixIcon: FluentIcons.search,
                  ),
                ),
                IntrinsicWidth(
                  child: PickerButton(
                    name: '보기 조건',
                    label: '필터',
                    count: viewModel.filter.valueCount,
                    onPressed: () => showAppDialog<void>(
                      context,
                      (_) => ChangeNotifierProvider.value(value: viewModel, child: const FilterDialog()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.GAP_M),
            ..._buildNotices(viewModel),
            ..._buildList(context, viewModel, width: constraints.maxWidth),
          ],
        ),
      );

  List<Widget> _buildNotices(HomeViewModel viewModel) => [
        if (viewModel.condition.isBlocked)
          const _Notice(text: '서버 파일은 기기에 받아 둔 것만 열 수 있습니다.')
        else if (viewModel.suggestedDownloadCount > 0)
          _Notice(
            text: '통신이 될 때 미리 받아 두세요',
            action: LinkButton(
              label: '${viewModel.suggestedDownloadCount}개 모두 받기',
              onPressed: viewModel.didTapDownloadAll,
            ),
          ),
      ];

  List<Widget> _buildList(BuildContext context, HomeViewModel viewModel, {required double width}) {
    if (viewModel.isLoading) {
      return const [Padding(padding: EdgeInsets.all(AppSizes.GAP_XL * 2), child: Center(child: ProgressRing()))];
    }
    if (viewModel.hasNoFiles) {
      return const [
        _EmptyMessage(
          icon: FluentIcons.folder_horizontal,
          title: '파일이 없습니다',
          detail: '아래 버튼으로 첫 인터뷰를 만드세요.',
        ),
      ];
    }
    final interviews = viewModel.foundInterviews;
    return [
      AppliedFilters(resultCount: interviews.length),
      const SizedBox(height: AppSizes.GAP_M),
      if (interviews.isEmpty)
        _EmptyMessage(
          icon: FluentIcons.search,
          title: '조건에 맞는 인터뷰가 없습니다',
          detail: '검색어나 필터를 바꿔 보세요.',
          action: ChoiceButton(label: '검색어와 필터 지우기', onPressed: viewModel.didTapClearAll),
        )
      else
        InterviewTable(
          interviews: interviews,
          width: width,
          storageTextOf: viewModel.storageTextOf,
          onOpen: (interview) => _handleOpen(context, viewModel, interview),
          onOpenMenu: (interview) => _handleMenu(context, viewModel, interview),
        ),
    ];
  }

  Future<void> _handleOpen(BuildContext context, HomeViewModel viewModel, Interview interview) async {
    if (await _ensureDownloaded(context, viewModel, interview)) viewModel.didOpen(interview);
  }

  Future<bool> _ensureDownloaded(BuildContext context, HomeViewModel viewModel, Interview interview) async {
    if (interview.isDownloaded) return true;
    if (!viewModel.canOpen(interview)) {
      await showAppDialog<void>(context, (_) => const NeedConnectionDialog());
      return false;
    }
    final isDone = await showAppDialog<bool>(
      context,
      (_) => ChangeNotifierProvider.value(value: viewModel, child: DownloadDialog(interview: interview)),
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
        await showInterviewInfo(context);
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

/// 열어 둔 인터뷰로 돌아가는 카드
class _ContinueCard extends StatelessWidget {
  final String title;
  final String stepName;
  final VoidCallback onPressed;

  const _ContinueCard({required this.title, required this.stepName, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Button(
      onPressed: onPressed,
      style: palette.createButtonStyle(
        fill: palette.primarySoft,
        foreground: palette.ink,
        radius: AppSizes.RADIUS_L,
        padding: const EdgeInsets.all(AppSizes.GAP_M),
      ),
      child: Row(
        spacing: AppSizes.GAP_M,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('이어서 하기 · $stepName', style: context.typography.caption!.copyWith(color: palette.primary)),
                Text(title, style: context.typography.bodyStrong),
              ],
            ),
          ),
          Icon(FluentIcons.chevron_right, size: AppSizes.ICON_XS, color: palette.primary),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final Widget? action;

  const _Notice({required this.text, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSizes.GAP_M),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SizedBox(width: double.infinity, child: Text(text)), ?action],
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
