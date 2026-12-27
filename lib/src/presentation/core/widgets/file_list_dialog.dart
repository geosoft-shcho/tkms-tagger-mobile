import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/source_file.dart';
import '../media_type_icon.dart';
import '../themes/app_theme.dart';
import 'app_dialog.dart';

/// 묶은 파일 목록. 고른 파일의 ID를 돌려준다.
class FileListDialog extends StatelessWidget {
  final List<SourceFile> files;
  final String currentFileId;
  final String Function(SourceFile file) summaryOf;

  const FileListDialog({
    super.key,
    required this.files,
    required this.currentFileId,
    required this.summaryOf,
  });

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '인터뷰 파일 ${files.length}개',
        children: [for (final (index, file) in files.indexed) _buildItem(context, index, file)],
      );

  Widget _buildItem(BuildContext context, int index, SourceFile file) {
    final isCurrent = file.id == currentFileId;
    final palette = context.palette;
    final foreground = isCurrent ? palette.primary : palette.ink;
    return Semantics(
      selected: isCurrent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
        child: Button(
          onPressed: () => Navigator.of(context).pop(file.id),
          style: palette.createButtonStyle(
            fill: isCurrent ? palette.primarySoft : palette.neutralSoft,
            foreground: foreground,
            borderColor: isCurrent ? palette.primary : null,
            borderWidth: AppSizes.BORDER_STRONG,
          ),
          child: Row(
            spacing: AppSizes.GAP_M,
            children: [
              Icon(file.type.icon, color: foreground, size: AppSizes.ICON_S),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${index + 1}. ${file.name}', style: TextStyle(color: foreground)),
                    Text(summaryOf(file), style: context.typography.caption!.copyWith(color: foreground)),
                  ],
                ),
              ),
              if (isCurrent) Icon(FluentIcons.accept, color: foreground, size: AppSizes.ICON_S),
            ],
          ),
        ),
      ),
    );
  }
}
