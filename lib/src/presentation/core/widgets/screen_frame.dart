import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/net_condition.dart';
import '../../app_view_model.dart';
import '../../navigation/app_coordinator.dart';
import '../themes/app_theme.dart';
import 'app_header.dart';
import 'app_menu_bar.dart';
import 'icon_action.dart';
import 'net_banner.dart';
import 'step_tabs.dart';

/// 로그인한 뒤 모든 화면의 공통 틀: 상단, 단계 탭, 통신 띠, 내용, 강조 버튼, 앱 메뉴
class ScreenFrame extends StatelessWidget {
  final AppMenu menu;

  /// 업무 화면의 단계. 전송과 내 정보에서는 null
  final AppStep? step;

  /// 인터뷰 화면의 오른쪽 위 메뉴
  final VoidCallback? onTapMenu;
  final Widget body;
  final Widget? footer;

  /// 녹화 중에 상단과 탭 대신 보여줄 줄. 있으면 다른 곳으로 갈 수 없다.
  final Widget? recordingBar;

  const ScreenFrame({
    super.key,
    required this.body,
    this.menu = AppMenu.interviews,
    this.step,
    this.onTapMenu,
    this.footer,
    this.recordingBar,
  });

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isLandscape = context.isLandscape;
    final transfers = viewModel.unfinishedTransfers;
    final menuBar = AppMenuBar(
      current: menu,
      transferCount: transfers.length,
      hasFailure: transfers.any((it) => viewModel.hasFailed(it.$1, it.$2)),
      hasBorder: isLandscape || footer == null,
      // 녹화가 끊기지 않게 막되, 화면이 밀리지 않게 자리는 지킨다.
      onTap: recordingBar == null ? viewModel.didTapMenu : null,
    );
    return PopScope(
      canPop: step == AppStep.home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || recordingBar != null) return;
        viewModel.didTapBack();
      },
      child: ColoredBox(
        color: context.palette.surface,
        child: SafeArea(
          // 기기를 돌려도 본문을 새로 만들지 않게 방향만 바꾼다.
          child: Flex(
            direction: isLandscape ? Axis.horizontal : Axis.vertical,
            children: [
              if (isLandscape) menuBar,
              Expanded(key: const ValueKey('content'), child: _buildContent(context, viewModel, isTyping: isTyping)),
              if (!isLandscape && !isTyping) menuBar,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, AppViewModel viewModel, {required bool isTyping}) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            // 글자를 입력하는 동안에는 입력란이 보이도록 아래쪽을, 가로로 든 폰에서는 위쪽도 비운다.
            if (recordingBar != null)
              recordingBar!
            else if (!isTyping || !context.isPhoneLandscape) ...[
              ..._buildHeader(context, viewModel),
              NetBanner(
                condition: viewModel.condition,
                pendingCount: viewModel.pendingCount,
                onTap: switch (viewModel.condition) {
                  _ when menu != AppMenu.transfer => () => viewModel.didTapMenu(AppMenu.transfer),
                  NetCondition.serverUnreachable => viewModel.didTapCheckServer,
                  _ => null,
                },
              ),
            ],
            // 녹화를 시작해 위쪽 줄이 바뀌어도 본문과 버튼을 새로 만들지 않는다.
            Expanded(
              key: const ValueKey('body'),
              child: ColoredBox(
                color: context.palette.canvas,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    body,
                    Positioned(
                      left: AppSizes.SCREEN_PADDING,
                      right: AppSizes.SCREEN_PADDING,
                      bottom: AppSizes.GAP_M,
                      child: _Toast(viewModel),
                    ),
                  ],
                ),
              ),
            ),
            if (!isTyping && footer != null) _buildFooter(context, footer!),
          ],
        ),
      );

  List<Widget> _buildHeader(BuildContext context, AppViewModel viewModel) {
    final step = this.step;
    if (step == null || step == AppStep.home) return [AppHeader(title: menu.label)];
    final isOneRow = context.isPhoneLandscape;
    final tabs = StepTabs(
      current: step,
      answerCount: viewModel.answerCount,
      onTap: viewModel.didTapStep,
      hasBorder: !isOneRow,
    );
    return [
      InterviewHeader(
        title: viewModel.openInterviewTitle,
        onTapHome: () => viewModel.didTapStep(AppStep.home),
        onTapMenu: onTapMenu,
        tabs: isOneRow ? tabs : null,
      ),
      if (!isOneRow) tabs,
    ];
  }

  Widget _buildFooter(BuildContext context, Widget footer) => Container(
        key: const ValueKey('footer'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: AppSizes.SCREEN_PADDING,
          vertical: context.isPhoneLandscape ? AppSizes.GAP_S : AppSizes.GAP_M,
        ),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.palette.line, width: AppSizes.BORDER)),
        ),
        child: footer,
      );
}

/// 화면 아래의 안내, 보조 버튼, 강조 버튼. 위에서 아래로 쌓고, 가로로 든 폰에서는 한 줄에 둔다.
class ScreenFooter extends StatelessWidget {
  final List<Widget> notes;
  final Widget? actions;
  final Widget button;

  const ScreenFooter({super.key, required this.button, this.notes = const [], this.actions});

  @override
  Widget build(BuildContext context) {
    final notesColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_XS,
      children: notes,
    );
    if (context.isPhoneLandscape && notes.isNotEmpty) {
      return Row(
        spacing: AppSizes.GAP_M,
        children: [
          Expanded(child: notesColumn),
          if (actions != null) Expanded(child: actions!),
          Expanded(child: button),
        ],
      );
    }
    return Align(
      alignment: Alignment.centerRight,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH
              ? double.infinity
              : AppSizes.PRIMARY_BUTTON_MAX_WIDTH,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_S,
          children: [if (notes.isNotEmpty) notesColumn, ?actions, button],
        ),
      ),
    );
  }
}

/// 짧은 안내와 실행 취소
class _Toast extends StatelessWidget {
  final AppViewModel viewModel;

  const _Toast(this.viewModel);

  @override
  Widget build(BuildContext context) {
    final undoMessage = viewModel.undoMessage;
    final message = undoMessage ?? viewModel.message;
    if (message == null) return const SizedBox.shrink();
    final palette = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(AppSizes.GAP_L, AppSizes.GAP_XS, AppSizes.GAP_XS, AppSizes.GAP_XS),
        decoration: BoxDecoration(
          color: palette.ink,
          borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
          boxShadow: palette.dialogShadows,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(message, style: context.typography.body!.copyWith(color: palette.surface)),
            ),
            if (undoMessage != null)
              IconAction(icon: FluentIcons.undo, name: '실행 취소', isFilled: true, onPressed: viewModel.didTapUndo),
          ],
        ),
      ),
    );
  }
}
