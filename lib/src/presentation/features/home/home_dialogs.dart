import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/net_condition.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/progress_line.dart';
import 'home_view_model.dart';

/// 받지 않은 서버 파일을 모두 받은 뒤 true를 돌려준다.
class DownloadDialog extends StatefulWidget {
  final List<Interview> interviews;

  const DownloadDialog({super.key, required this.interviews});

  @override
  State<DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<DownloadDialog> {
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_download());
  }

  Future<void> _download() async {
    final viewModel = context.read<HomeViewModel>();
    try {
      for (final interview in widget.interviews) {
        await viewModel.didTapDownload(interview.id);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on Exception {
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HomeViewModel>();
    final interviews = [
      for (final interview in widget.interviews) viewModel.findInterview(interview.id) ?? interview,
    ];
    final files = [for (final interview in interviews) ...interview.files];
    final doneCount = files.where((f) => f.isDownloaded).length;
    final progress =
        interviews.fold(0.0, (sum, i) => sum + viewModel.downloadProgressOf(i) * i.files.length) / files.length;
    final isNormal = viewModel.condition == NetCondition.normal;
    final order = files.length > 1 ? ' ${(doneCount + 1).clamp(1, files.length)}/${files.length}' : '';
    return AppDialog(
      title: '${isNormal ? '파일 여는 중' : '파일 받는 중'}$order',
      children: [
        ProgressLine(progress),
        if (_hasFailed) const Text('서버에서 파일을 받지 못했습니다. 잠시 뒤 다시 열어 주세요.'),
        if (!isNormal) const Text('받아 두면 통신이 끊겨도 열 수 있습니다.'),
      ],
    );
  }
}

class NeedConnectionDialog extends StatelessWidget {
  const NeedConnectionDialog({super.key});

  @override
  Widget build(BuildContext context) => const AppDialog(
        title: '아직 받지 않은 파일입니다',
        children: [Text('지금은 서버에서 받을 수 없습니다. 연결되면 열 수 있습니다.')],
      );
}

enum CardMenuChoice { editInfo, replaceFile, download, purge, delete }

/// 카드 `[⋮]` 메뉴. 인터뷰 전체에 적용한다.
class CardMenuDialog extends StatelessWidget {
  final Interview interview;

  const CardMenuDialog({super.key, required this.interview});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<HomeViewModel>();
    final isSent = interview.status == InterviewStatus.sent;
    void close(CardMenuChoice choice) => Navigator.of(context).pop(choice);
    return AppDialog(
      title: interview.displayName,
      children: [
        if (interview.hasMultipleFiles)
          Text(
            [
              '파일 ${interview.files.length}개 인터뷰',
              for (final (index, file) in interview.files.indexed) '${index + 1}. ${file.name}',
            ].join('\n'),
            style: context.typography.caption,
          ),
        MenuButton(
          icon: FluentIcons.edit,
          label: '인터뷰 정보 수정',
          onPressed: () => close(CardMenuChoice.editInfo),
        ),
        if (!interview.hasMultipleFiles)
          MenuButton(
            icon: FluentIcons.switch_widget,
            label: '파일 교체',
            onPressed: interview.canRegroup ? () => close(CardMenuChoice.replaceFile) : null,
          ),
        if (!interview.isDownloaded)
          MenuButton(
            icon: FluentIcons.download,
            label: '기기에 받아 두기',
            onPressed: viewModel.condition.isBlocked ? null : () => close(CardMenuChoice.download),
          ),
        MenuButton(
          icon: FluentIcons.erase_tool,
          label: '기기에서 파일 지우기',
          onPressed: viewModel.canPurge(interview) ? () => close(CardMenuChoice.purge) : null,
        ),
        Text(
          !interview.isDownloaded
              ? '기기에 없는 파일이 있습니다. 열면 서버에서 받습니다.'
              : (isSent ? '서버에 있으므로 다시 받을 수 있습니다.' : '전송이 끝난 뒤에만 지울 수 있습니다.'),
          style: context.typography.caption,
        ),
        Container(height: AppSizes.BORDER, color: context.palette.line),
        MenuButton(
          icon: FluentIcons.delete,
          label: interview.hasMultipleFiles ? '인터뷰를 목록에서 삭제' : '목록에서 삭제',
          onPressed: () => close(CardMenuChoice.delete),
        ),
      ],
    );
  }
}
