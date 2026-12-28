import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../app_view_model.dart';
import 'app_buttons.dart';
import 'app_dialog.dart';

class AccountDialog extends StatelessWidget {
  const AccountDialog({super.key});

  @override
  Widget build(BuildContext context) {
    // 로그아웃하며 닫히는 동안 비워진 사용자와 전송 기록으로 다시 그리지 않는다.
    final viewModel = context.read<AppViewModel>();
    final pendingCount = viewModel.pendingCount;
    return AppDialog(
      title: viewModel.user?.name ?? '',
      children: [
        Text('${viewModel.user?.id ?? ''}${kDebugMode ? ' (샘플)' : ''}'),
        Text(pendingCount > 0
            ? '보내는 중인 것이 $pendingCount건 있습니다. 로그아웃해도 보내기 시작한 파일은 계속 올라가고, 나머지는 다시 로그인하면 이어서 보냅니다.'
            : '로그아웃해도 이 기기에 저장한 파일과 답변은 지워지지 않습니다.'),
        MenuButton(
          icon: FluentIcons.sign_out,
          label: '로그아웃',
          onPressed: () {
            Navigator.of(context).pop();
            viewModel.didTapLogout();
          },
        ),
      ],
    );
  }
}
