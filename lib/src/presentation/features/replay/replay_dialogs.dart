import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/interview.dart';
import '../../core/format.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/progress_line.dart';
import 'replay_view_model.dart';

/// 보내기 전 요약. 보내겠다고 하면 true를 돌려준다.
class SendDialog extends StatelessWidget {
  final Interview interview;
  final int byteCount;
  final bool isBlocked;

  const SendDialog({super.key, required this.interview, required this.byteCount, required this.isBlocked});

  @override
  Widget build(BuildContext context) {
    final annotations = interview.annotations;
    final durationMs = annotations.fold(0, (sum, a) => sum + a.durationMs);
    final emptyFileCount = interview.files.where((f) => f.annotations.isEmpty).length;
    final questionCount = interview.remainingQuestionCount;
    final warning = context.typography.body!.copyWith(color: context.palette.warning);
    return AppDialog(
      title: 'TKMS로 보낼까요?',
      children: [
        Text(
          '${interview.hasMultipleFiles ? '파일 ${interview.files.length}개, ' : ''}'
          '답변 ${annotations.length}건, 총 ${formatTime(durationMs)} · ${formatSize(byteCount)}',
        ),
        if (emptyFileCount > 0) Text('답변이 없는 파일이 $emptyFileCount개 있습니다.', style: warning),
        if (questionCount > 0) Text('답변하지 않은 질문이 $questionCount개 있습니다.', style: warning),
        if (annotations.any((a) => a.transcriptStatus == TranscriptStatus.pending))
          const Text('자막은 완성되는 대로 이어서 보냅니다.'),
        PrimaryButton(
          label: isBlocked ? '전송 예약하기' : '보내기',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

/// 보낸 뒤의 상태. 통신과 서버 응답에 따라 내용이 바뀐다.
class SendStatusDialog extends StatelessWidget {
  const SendStatusDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ReplayViewModel>();
    final interview = viewModel.interview;
    if (interview == null) return const SizedBox.shrink();
    final nextButton = PrimaryButton(
      label: '다음 파일 고르기',
      onPressed: () {
        Navigator.of(context).pop();
        viewModel.didTapNextFile();
      },
    );
    return switch (interview.status) {
      InterviewStatus.sent => AppDialog(title: '전송을 마쳤습니다', children: [nextButton]),
      InterviewStatus.failed => AppDialog(
          title: '서버가 받지 못했습니다',
          children: [
            const Text('답변은 기기에 그대로 있습니다. 잠시 뒤 다시 보내세요.'),
            PrimaryButton(label: '지금 다시 보내기', onPressed: viewModel.didTapSend),
          ],
        ),
      _ when viewModel.isBlocked => AppDialog(
          title: '전송을 예약했습니다',
          children: [
            const Text('답변은 기기에 저장했습니다. 연결되면 앱이 닫혀 있어도 자동으로 보냅니다.'),
            nextButton,
          ],
        ),
      _ => AppDialog(
          title: '보내는 중',
          children: [
            ProgressLine(viewModel.sendProgress),
            if (!viewModel.isNormal) const Text('앱을 닫아도 계속 보냅니다.'),
          ],
        ),
    };
  }
}

/// 다시 로그인하겠다고 하면 true를 돌려준다.
class ReloginDialog extends StatelessWidget {
  const ReloginDialog({super.key});

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '다시 로그인해 주세요',
        children: [
          const Text('로그인 기간이 끝났습니다. 답변은 기기에 저장되어 있고, 로그인하면 바로 보낼 수 있습니다.'),
          PrimaryButton(label: '로그인하기', onPressed: () => Navigator.of(context).pop(true)),
        ],
      );
}

/// 개발자용 전송 데이터 보기
class ManifestDialog extends StatelessWidget {
  final String manifest;

  const ManifestDialog({super.key, required this.manifest});

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '전송 데이터',
        children: [
          SelectableText(manifest, style: context.typography.caption!.copyWith(fontFamily: 'monospace')),
        ],
      );
}
