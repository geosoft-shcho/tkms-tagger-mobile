import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/net_condition.dart';
import '../../../domain/entities/upload.dart';
import '../../app_view_model.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/card_rows.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/surface_card.dart';
import '../../navigation/app_coordinator.dart';

/// 전송 현황. 통신이 정상일 때도 아직 다 보내지 못한 인터뷰를 보여준다.
class TransferView extends StatelessWidget {
  const TransferView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    final condition = viewModel.condition;
    final transfers = viewModel.unfinishedTransfers;
    return ScreenFrame(
      menu: AppMenu.transfer,
      body: LayoutBuilder(
        builder: (context, constraints) => ListView(
          padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
          children: [
            if (transfers.isEmpty)
              const _EmptyMessage()
            else ...[
              Text(switch (condition) {
                NetCondition.offline || NetCondition.serverUnreachable => '연결되면 앱이 닫혀 있어도 자동으로 보냅니다.',
                NetCondition.rejected => '파일 형식이나 크기를 확인한 뒤 다시 보내세요.',
                _ => '앱을 닫아도 계속 보냅니다.',
              }),
              if (condition == NetCondition.offline || condition == NetCondition.unstable)
                Text(
                  '앱 목록에서 밀어서 종료하면 전송이 멈출 수 있고, 앱을 다시 열면 이어집니다.',
                  style: context.typography.caption,
                ),
              const SizedBox(height: AppSizes.GAP_M),
              ...buildCardRows(
                context,
                width: constraints.maxWidth,
                cards: [
                  for (final (interview, uploads) in transfers)
                    _TransferCard(
                      interview: interview,
                      uploads: uploads,
                      isBlocked: condition.isBlocked,
                      hasFailed: viewModel.hasFailed(interview, uploads),
                      onTapCheck: () => viewModel.didTapShowInterview(interview.id),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      footer: condition == NetCondition.serverUnreachable
          ? ScreenFooter(button: PrimaryButton(label: '다시 확인', onPressed: viewModel.didTapCheckServer))
          : null,
    );
  }
}

class _TransferCard extends StatelessWidget {
  final Interview interview;
  final List<Upload> uploads;
  final bool isBlocked;
  final bool hasFailed;
  final VoidCallback onTapCheck;

  const _TransferCard({
    required this.interview,
    required this.uploads,
    required this.isBlocked,
    required this.hasFailed,
    required this.onTapCheck,
  });

  @override
  Widget build(BuildContext context) {
    final pending = uploads.where((u) => u.isPending).toList();
    final percent = pending.isEmpty ? 0.0 : pending.first.progress * 100;
    final state = hasFailed
        ? InterviewStatus.failed.label
        : pending.isEmpty
            ? interview.status.label
            : '남은 파일 ${pending.length}개 · ${isBlocked ? '${percent.round()}%에서 멈춤, 이어서 보냄' : '올리는 중'}';
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_S,
        children: [
          Text(interview.displayName, style: context.typography.bodyStrong),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge.interview(
              hasFailed ? InterviewStatus.failed : InterviewStatus.queued,
              label: state,
            ),
          ),
          if (hasFailed)
            ChoiceButton(label: '확인하기', onPressed: onTapCheck)
          else if (pending.isNotEmpty)
            ProgressBar(value: percent, strokeWidth: AppSizes.GAP_S, semanticLabel: '전송'),
        ],
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.GAP_XL * 2, horizontal: AppSizes.GAP_M),
        child: Column(
          spacing: AppSizes.GAP_S,
          children: [
            Icon(AppMenu.transfer.icon, size: AppSizes.TOUCH, color: context.palette.lineStrong),
            const SizedBox(height: AppSizes.GAP_XS),
            Text('기다리는 전송이 없습니다', style: context.typography.bodyLarge),
            Text(
              '답변을 보내면 여기서 진행 상황을 봅니다.',
              textAlign: TextAlign.center,
              style: context.typography.body!.copyWith(color: context.palette.sub),
            ),
          ],
        ),
      );
}
