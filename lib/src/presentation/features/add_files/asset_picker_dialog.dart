import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/asset.dart';
import '../../core/format.dart';
import '../../core/media_type_icon.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bound_text_box.dart';
import 'add_files_view_model.dart';

/// 서버 에셋 목록에서 여러 개를 고른다. 확인하면 true를 돌려준다.
class AssetPickerDialog extends StatelessWidget {
  final bool isForOpenInterview;

  const AssetPickerDialog({super.key, required this.isForOpenInterview});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AddFilesViewModel>();
    final count = viewModel.pickedAssetCount;
    return AppDialog(
      title: '서버에서 고르기',
      children: [
        BoundTextBox(
          value: viewModel.assetQuery,
          onChanged: viewModel.didChangeAssetQuery,
          semanticsLabel: '에셋 검색',
          placeholder: '파일명 검색',
          prefixIcon: FluentIcons.search,
        ),
        for (final asset in viewModel.assets)
          _AssetItem(
            asset: asset,
            pickedOrder: viewModel.pickedOrderOf(asset),
            isInList: viewModel.isInList(asset),
            onTap: () => viewModel.didTogglePickAsset(asset),
          ),
        ..._buildFooter(context, viewModel),
        PrimaryButton(
          label: isForOpenInterview ? '인터뷰에 $count개 추가' : '$count개로 인터뷰 준비',
          onPressed: count == 0 ? null : () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  List<Widget> _buildFooter(BuildContext context, AddFilesViewModel viewModel) {
    if (viewModel.isLoadingAssets) {
      return const [Padding(padding: EdgeInsets.all(AppSizes.GAP_L), child: Center(child: ProgressRing()))];
    }
    if (viewModel.hasAssetError) {
      return [
        const Text('서버에 연결하지 못했습니다. 통신 상태를 확인하고 다시 시도하세요.'),
        MenuButton(icon: FluentIcons.refresh, label: '다시 시도', onPressed: viewModel.didTapRetryAssets),
      ];
    }
    if (viewModel.assets.isEmpty) {
      return [
        Text(
          viewModel.assetQuery.trim().isEmpty ? '서버에 파일이 없습니다.' : '찾는 파일이 없습니다.',
          style: context.typography.caption,
        ),
      ];
    }
    if (viewModel.hasMoreAssets) {
      return [MenuButton(icon: FluentIcons.chevron_down, label: '더 보기', onPressed: viewModel.didTapMoreAssets)];
    }
    return const [];
  }
}

class _AssetItem extends StatelessWidget {
  final Asset asset;

  /// 고른 순서(1부터). 고르지 않았으면 0
  final int pickedOrder;
  final bool isInList;
  final VoidCallback onTap;

  const _AssetItem({required this.asset, required this.pickedOrder, required this.isInList, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isPicked = pickedOrder > 0;
    final foreground = isPicked ? palette.primary : palette.ink;
    final updatedAt = asset.updatedAt;
    final caption = context.typography.caption!.copyWith(color: foreground);
    return Semantics(
      toggled: isPicked,
      enabled: !isInList,
      child: Opacity(
        opacity: isInList ? 0.55 : 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.PRIMARY_BUTTON),
          child: Button(
            onPressed: isInList ? null : onTap,
            style: palette.createButtonStyle(
              fill: isPicked ? palette.primarySoft : palette.neutralSoft,
              foreground: foreground,
              borderColor: isPicked ? palette.primary : null,
              borderWidth: AppSizes.BORDER_STRONG,
            ),
            child: Row(
              spacing: AppSizes.GAP_M,
              children: [
                Icon(asset.type.icon, color: foreground, size: AppSizes.ICON_S),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(asset.name, style: TextStyle(color: foreground)),
                      Text(
                        '${asset.type.label} · ${formatSize(asset.size)} · ${updatedAt.month}월 ${updatedAt.day}일',
                        style: caption,
                      ),
                      if (isInList) Text('목록에 있음', style: caption),
                    ],
                  ),
                ),
                if (isPicked)
                  Text(
                    '$pickedOrder',
                    textScaler: TextScaler.noScaling,
                    style: context.typography.bodyStrong!.copyWith(color: foreground),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
