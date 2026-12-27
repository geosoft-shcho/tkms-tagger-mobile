import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/net_condition.dart';
import '../../../domain/entities/upload.dart';
import '../../../domain/repositories/interview_repository.dart';
import '../../app_view_model.dart';
import '../format.dart';
import '../net_condition_texts.dart';
import '../themes/app_theme.dart';
import 'app_buttons.dart';
import 'app_dialog.dart';
import 'status_badge.dart';
import 'surface_card.dart';

/// 전송 현황. 통신 띠를 눌렀을 때만 열린다.
class TransferDialog extends StatefulWidget {
  const TransferDialog({super.key});

  @override
  State<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<TransferDialog> {
  late final Future<StorageUsage> _usage = context.read<AppViewModel>().measureUsage();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    final condition = viewModel.condition;
    final transfers = viewModel.unfinishedTransfers;
    return AppDialog(
      title: NetConditionTexts.of(condition)?.title ?? '전송 현황',
      children: [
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
        if (transfers.isEmpty) const Text('기다리는 전송이 없습니다.'),
        for (final (interview, uploads) in transfers) _buildTransfer(context, interview, uploads, condition),
        FutureBuilder(
          future: _usage,
          builder: (context, snapshot) => Text(
            snapshot.hasData
                ? '기기에 보관 중: 파일 ${snapshot.data!.fileCount}개, ${formatSize(snapshot.data!.byteCount)}'
                : '기기 보관 용량을 확인하는 중',
            style: context.typography.caption,
          ),
        ),
        if (condition == NetCondition.serverUnreachable)
          PrimaryButton(label: '다시 확인', onPressed: viewModel.didTapCheckServer),
      ],
    );
  }

  Widget _buildTransfer(
    BuildContext context,
    Interview interview,
    List<Upload> uploads,
    NetCondition condition,
  ) {
    final pending = uploads.where((u) => u.isPending).toList();
    final hasFailed = interview.status == InterviewStatus.failed ||
        uploads.any((u) => u.status == UploadStatus.rejected);
    final percent = pending.isEmpty ? 0 : (pending.first.progress * 100).round();
    final state = hasFailed
        ? InterviewStatus.failed.label
        : pending.isEmpty
            ? interview.status.label
            : '남은 파일 ${pending.length}개 · ${condition.isBlocked ? '$percent%에서 멈춤, 이어서 보냄' : '올리는 중'}';
    return SurfaceCard(
      isInset: true,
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
            ChoiceButton(
              label: '확인하기',
              onPressed: () {
                Navigator.of(context).pop();
                context.read<AppViewModel>().didTapShowInterview(interview.id);
              },
            ),
        ],
      ),
    );
  }
}
