import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../add_files/add_files_flow.dart';
import 'file_list_dialog.dart';
import 'interview_edit_view_model.dart';
import 'interview_info_dialog.dart';
import 'manifest_dialog.dart';

enum _MenuChoice { info, files, manifest }

/// 인터뷰 화면 상단의 메뉴
Future<void> showInterviewMenu(BuildContext context, {ValueChanged<String>? onSelectFile}) async {
  final viewModel = context.read<InterviewEditViewModel>();
  final choice = await showAppDialog<_MenuChoice>(
    context,
    (_) => _MenuDialog(hasManifest: viewModel.interview!.annotations.isNotEmpty),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _MenuChoice.info:
      await showInterviewInfo(context);
    case _MenuChoice.files:
      await showFileList(context, onSelectFile: onSelectFile);
    case _MenuChoice.manifest:
      await showAppDialog<void>(context, (_) => ManifestDialog(manifest: viewModel.manifest));
  }
}

Future<void> showInterviewInfo(BuildContext context) {
  final viewModel = context.read<InterviewEditViewModel>();
  return showAppDialog<void>(
    context,
    (_) => ChangeNotifierProvider.value(value: viewModel, child: const InterviewInfoDialog()),
  );
}

/// 파일을 고르거나 순서를 바꾸고, 빼거나 더한다. 녹화 화면처럼 파일을 바꿀 때 할 일이 있으면 [onSelectFile]을 준다.
Future<void> showFileList(BuildContext context, {ValueChanged<String>? onSelectFile}) async {
  final viewModel = context.read<InterviewEditViewModel>();
  final choice = await showAppDialog<FileListChoice>(
    context,
    (_) => ChangeNotifierProvider.value(value: viewModel, child: const FileListDialog()),
  );
  if (choice == null || !context.mounted) return;
  final fileId = choice.fileId;
  if (fileId == null) return startAddFiles(context, isForOpenInterview: true);
  (onSelectFile ?? viewModel.didSelectFile)(fileId);
}

class _MenuDialog extends StatelessWidget {
  final bool hasManifest;

  const _MenuDialog({required this.hasManifest});

  @override
  Widget build(BuildContext context) {
    void close(_MenuChoice choice) => Navigator.of(context).pop(choice);
    return AppDialog(
      title: '인터뷰 메뉴',
      children: [
        MenuButton(icon: FluentIcons.edit, label: '인터뷰 정보 수정', onPressed: () => close(_MenuChoice.info)),
        MenuButton(icon: FluentIcons.document_set, label: '파일 편집', onPressed: () => close(_MenuChoice.files)),
        if (hasManifest)
          MenuButton(icon: FluentIcons.code, label: '전송 데이터 보기', onPressed: () => close(_MenuChoice.manifest)),
      ],
    );
  }
}
