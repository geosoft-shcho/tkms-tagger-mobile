import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../app_view_model.dart';
import '../../core/format.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/screen_frame.dart';
import '../../core/widgets/surface_card.dart';
import '../../navigation/app_coordinator.dart';

/// 내 정보. 계정, 기기 보관 용량, 로그아웃
class AccountView extends StatelessWidget {
  const AccountView({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    final about = [_buildUser(context, viewModel), _buildStorage(context, viewModel)];
    final logout = _buildLogout(viewModel);
    Widget column(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.GAP_M,
          children: children,
        );
    return ScreenFrame(
      menu: AppMenu.account,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.SCREEN_PADDING),
        child: MediaQuery.sizeOf(context).width < AppSizes.MEDIUM_WIDTH
            ? column([...about, logout])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.GAP_XL,
                children: [Expanded(child: column(about)), Expanded(child: logout)],
              ),
      ),
    );
  }

  Widget _buildUser(BuildContext context, AppViewModel viewModel) => SurfaceCard(
        child: Row(
          spacing: AppSizes.GAP_M,
          children: [
            Container(
              width: AppSizes.TOUCH,
              height: AppSizes.TOUCH,
              decoration: BoxDecoration(
                color: context.palette.primarySoft,
                borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
              ),
              child: Icon(AppMenu.account.icon, size: AppSizes.ICON_S, color: context.palette.primary),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(viewModel.user?.name ?? '', style: context.typography.bodyStrong),
                  Text(
                    '${viewModel.user?.id ?? ''}${kDebugMode ? ' (샘플)' : ''}',
                    style: context.typography.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildStorage(BuildContext context, AppViewModel viewModel) {
    final usage = viewModel.usage;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_XS,
        children: [
          Text('기기에 보관 중', style: context.typography.bodyStrong),
          Text(usage == null ? '용량을 확인하는 중' : '파일 ${usage.fileCount}개, ${formatSize(usage.byteCount)}'),
        ],
      ),
    );
  }

  Widget _buildLogout(AppViewModel viewModel) {
    final pendingCount = viewModel.pendingCount;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_M,
        children: [
          Text(pendingCount > 0
              ? '보내는 중인 것이 $pendingCount건 있습니다. 로그아웃해도 보내기 시작한 파일은 계속 올라가고, 나머지는 다시 로그인하면 이어서 보냅니다.'
              : '로그아웃해도 이 기기에 저장한 파일과 답변은 지워지지 않습니다.'),
          MenuButton(icon: FluentIcons.sign_out, label: '로그아웃', onPressed: viewModel.didTapLogout),
        ],
      ),
    );
  }
}
