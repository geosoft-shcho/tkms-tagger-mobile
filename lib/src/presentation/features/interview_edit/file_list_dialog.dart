import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/source_file.dart';
import '../../core/media_type_icon.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/icon_action.dart';
import 'interview_edit_view_model.dart';

/// 파일 목록에서 고른 것. 파일을 더하겠다고 했으면 [fileId]가 null이다.
class FileListChoice {
  final String? fileId;

  const FileListChoice.select(String this.fileId);

  const FileListChoice.add() : fileId = null;
}

/// 묶은 파일 목록. 순서를 바꾸고 빼는 것은 바로 반영한다.
class FileListDialog extends StatelessWidget {
  const FileListDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<InterviewEditViewModel>();
    final files = viewModel.interview?.files ?? const [];
    return AppDialog(
      title: '인터뷰 파일 ${files.length}개',
      children: [
        for (final (index, file) in files.indexed)
          Row(
            children: [
              Expanded(
                child: RowButton(
                  leadingIcon: file.type.icon,
                  title: '${index + 1}. ${file.name}',
                  detail: _summaryOf(file),
                  isCurrent: file.id == viewModel.currentFileId,
                  onPressed: () => Navigator.of(context).pop(FileListChoice.select(file.id)),
                ),
              ),
              if (files.length > 1) ...[
                IconAction(
                  icon: FluentIcons.up,
                  name: '${file.name} 앞으로',
                  hasFill: false,
                  onPressed: index == 0 ? null : () => viewModel.didTapMoveFileForward(file.id),
                ),
                IconAction(
                  icon: FluentIcons.calculator_subtract,
                  name: file.annotations.isEmpty ? '${file.name} 빼기' : '답변이 있는 파일은 뺄 수 없습니다',
                  hasFill: false,
                  onPressed: file.annotations.isEmpty ? () => viewModel.didTapRemoveFile(file.id) : null,
                ),
              ],
            ],
          ),
        MenuButton(
          icon: FluentIcons.add,
          label: '이 인터뷰에 파일 추가',
          onPressed: () => Navigator.of(context).pop(const FileListChoice.add()),
        ),
      ],
    );
  }

  static String _summaryOf(SourceFile file) => [
        '질문 ${file.questions.length}개',
        if (file.questions.any((q) => q.position != null)) '위치 연결 있음',
        '답변 ${file.annotations.length}건',
      ].join(' · ');
}
