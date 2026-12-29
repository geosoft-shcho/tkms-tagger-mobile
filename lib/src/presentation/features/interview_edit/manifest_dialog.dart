import 'package:fluent_ui/fluent_ui.dart';

import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_dialog.dart';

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
