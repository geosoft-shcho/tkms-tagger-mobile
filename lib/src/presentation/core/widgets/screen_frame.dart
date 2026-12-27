import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../app_view_model.dart';
import '../../navigation/app_coordinator.dart';
import '../themes/app_theme.dart';
import 'account_dialog.dart';
import 'app_dialog.dart';
import 'app_header.dart';
import 'bottom_nav.dart';
import 'icon_action.dart';
import 'net_banner.dart';
import 'transfer_dialog.dart';

/// 업무 화면 4개의 공통 틀: 상단, 통신 띠, 내용, 강조 버튼, 하단 메뉴
class ScreenFrame extends StatelessWidget {
  final AppStep step;

  /// 화면 이름 대신 보여줄 제목(고르는 중, 녹화 중)
  final String? title;
  final List<Widget> actions;
  final Widget body;
  final Widget? footer;
  final bool isRecording;

  /// 뒤로 가기를 화면이 먼저 처리했으면 true
  final bool Function()? onBack;

  const ScreenFrame({
    super.key,
    required this.step,
    required this.body,
    this.title,
    this.actions = const [],
    this.footer,
    this.isRecording = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: step == AppStep.home && onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isRecording || (onBack?.call() ?? false)) return;
        viewModel.didTapBack();
      },
      child: ColoredBox(
        color: context.palette.surface,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              children: [
                AppHeader(
                  title: title ?? step.label,
                  userName: viewModel.user?.name ?? '',
                  actions: actions,
                  isRecording: isRecording,
                  onTapAccount: () => showAppDialog<void>(context, (_) => const AccountDialog()),
                ),
                if (!isRecording)
                  NetBanner(
                    condition: viewModel.condition,
                    pendingCount: viewModel.pendingCount,
                    onTap: () => showAppDialog<void>(context, (_) => const TransferDialog()),
                  ),
                // 녹화를 시작해 위아래 줄이 사라져도 본문과 버튼을 새로 만들지 않는다.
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
                // 글자를 입력하는 동안에는 입력란이 보이도록 아래쪽을 비운다.
                if (!isTyping) ...[
                  if (footer != null) _buildFooter(context, footer!),
                  if (!isRecording)
                    BottomNav(
                      current: step,
                      answerCount: viewModel.answerCount,
                      hasOpenInterview: viewModel.hasOpenInterview,
                      onTap: viewModel.didTapStep,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, Widget footer) => Container(
        key: const ValueKey('footer'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.SCREEN_PADDING, vertical: AppSizes.GAP_M),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.palette.line, width: AppSizes.BORDER)),
        ),
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH
                ? double.infinity
                : AppSizes.PRIMARY_BUTTON_MAX_WIDTH,
          ),
          child: footer,
        ),
      );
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
