import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../../domain/repositories/file_import_repository.dart';
import '../../../domain/repositories/interview_repository.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/progress_line.dart';
import 'add_files_view_model.dart';
import 'asset_picker_dialog.dart';

enum _AddChoice { pick, gallery, documents, photo, video, server, confirm, withoutFiles }

/// `새 인터뷰`나 `파일 추가`를 눌렀을 때의 대화상자 흐름. 목록과 인터뷰 준비 화면이 함께 쓴다.
Future<void> startAddFiles(BuildContext context, {bool isForOpenInterview = false}) async {
  final viewModel = context.read<AddFilesViewModel>();
  // 묶기 전에 닫은 촬영 파일이 있으면 잃어버리지 않게 이어서 보여준다.
  var choice = viewModel.captures.isNotEmpty
      ? await _showCaptures(context, isForOpenInterview: isForOpenInterview)
      : await showAppDialog<_AddChoice>(context, (_) => _AddDialog(isForOpenInterview: isForOpenInterview));
  while (choice != null) {
    if (!context.mounted) return;
    switch (choice) {
      case _AddChoice.pick || _AddChoice.gallery || _AddChoice.documents:
        final files = choice == _AddChoice.pick
            ? await pickDeviceFiles(context)
            : await viewModel.pickFiles(onlyGallery: choice == _AddChoice.gallery);
        if (files.isEmpty || !context.mounted) return;
        return _runWithProgress(
          context,
          () => viewModel.addFiles(files, isForOpenInterview: isForOpenInterview),
        );
      case _AddChoice.server:
        viewModel.openAssets();
        final isConfirmed = await showAppDialog<bool>(
          context,
          (_) => ChangeNotifierProvider.value(
            value: viewModel,
            child: AssetPickerDialog(isForOpenInterview: isForOpenInterview),
          ),
        );
        if (isConfirmed != true || !context.mounted) return;
        return _runWithProgress(context, () => viewModel.addAssets(isForOpenInterview: isForOpenInterview));
      case _AddChoice.withoutFiles:
        return viewModel.createWithoutFiles();
      case _AddChoice.confirm:
        return _runWithProgress(
          context,
          () => viewModel.addFiles(viewModel.captures, isForOpenInterview: isForOpenInterview),
        );
      case _AddChoice.photo || _AddChoice.video:
        try {
          final kind = choice == _AddChoice.photo ? CaptureKind.photo : CaptureKind.video;
          final isCaptured = await viewModel.capture(kind);
          if (!context.mounted || (!isCaptured && viewModel.captures.isEmpty)) return;
          choice = await _showCaptures(context, isForOpenInterview: isForOpenInterview);
        } on CaptureDeniedException {
          if (!context.mounted) return;
          choice = await showAppDialog<_AddChoice>(context, (_) => const _CameraDeniedDialog());
        }
    }
  }
}

/// iOS는 갤러리와 문서 화면이 달라 한 번 더 고르게 한다. 취소하면 빈 목록
Future<List<NewFile>> pickDeviceFiles(BuildContext context) async {
  final viewModel = context.read<AddFilesViewModel>();
  if (defaultTargetPlatform != TargetPlatform.iOS) return viewModel.pickFiles();
  final isGallery = await showAppDialog<bool>(context, (_) => const _PickSourceDialog());
  return isGallery == null ? const [] : viewModel.pickFiles(onlyGallery: isGallery);
}

Future<_AddChoice?> _showCaptures(BuildContext context, {required bool isForOpenInterview}) {
  final viewModel = context.read<AddFilesViewModel>();
  return showAppDialog<_AddChoice>(
    context,
    (_) => ChangeNotifierProvider.value(
      value: viewModel,
      child: _CapturesDialog(isForOpenInterview: isForOpenInterview),
    ),
  );
}

/// 닫을 수 없는 `파일 준비 중` 대화상자를 띄운 채 [task]를 끝낸다.
Future<void> _runWithProgress(BuildContext context, Future<void> Function() task) async {
  final viewModel = context.read<AddFilesViewModel>();
  final navigator = Navigator.of(context, rootNavigator: true);
  final dialog = showAppDialog<void>(
    context,
    (_) => ChangeNotifierProvider.value(value: viewModel, child: const _ImportProgressDialog()),
    isDismissible: false,
  );
  try {
    await task();
  } finally {
    navigator.pop();
    await dialog;
  }
}

class _AddDialog extends StatelessWidget {
  static const double _TILE_HEIGHT = 88;

  final bool isForOpenInterview;

  const _AddDialog({required this.isForOpenInterview});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      if (defaultTargetPlatform == TargetPlatform.iOS) ...[
        (FluentIcons.photo2, '갤러리', _AddChoice.gallery),
        (FluentIcons.page, '문서', _AddChoice.documents),
      ] else
        (FluentIcons.cell_phone, '기기 파일', _AddChoice.pick),
      (FluentIcons.camera, '사진 촬영', _AddChoice.photo),
      (FluentIcons.video, '동영상 촬영', _AddChoice.video),
      (FluentIcons.server, '서버에서 고르기', _AddChoice.server),
    ];
    final columnCount = context.isPhoneLandscape ? 3 : 2;
    return AppDialog(
      title: isForOpenInterview ? '이 인터뷰에 파일 추가' : '새 인터뷰',
      children: [
        for (var start = 0; start < tiles.length; start += columnCount)
          ToolRow(
            children: [
              for (var i = start; i < start + columnCount; i++)
                if (i < tiles.length) _buildTile(context, tiles[i]) else const SizedBox.shrink(),
            ],
          ),
        if (!isForOpenInterview)
          MenuButton(
            icon: FluentIcons.page_add,
            label: '파일 없이 먼저 만들기',
            onPressed: () => Navigator.of(context).pop(_AddChoice.withoutFiles),
          ),
      ],
    );
  }

  Widget _buildTile(BuildContext context, (IconData, String, _AddChoice) tile) {
    final (icon, name, choice) = tile;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _TILE_HEIGHT),
      child: IconAction(icon: icon, name: name, label: name, onPressed: () => Navigator.of(context).pop(choice)),
    );
  }
}

class _CapturesDialog extends StatelessWidget {
  final bool isForOpenInterview;

  const _CapturesDialog({required this.isForOpenInterview});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AddFilesViewModel>();
    final captures = viewModel.captures;
    final count = captures.length;
    return AppDialog(
      title: '촬영한 파일 $count개',
      children: [
        for (final file in captures)
          Row(
            spacing: AppSizes.GAP_S,
            children: [
              Expanded(child: Text(file.name)),
              IconAction(
                icon: FluentIcons.calculator_subtract,
                name: '${file.name} 빼기',
                onPressed: () => viewModel.removeCapture(file),
              ),
            ],
          ),
        MenuButton(
          icon: FluentIcons.camera,
          label: '사진 더 촬영',
          onPressed: () => Navigator.of(context).pop(_AddChoice.photo),
        ),
        MenuButton(
          icon: FluentIcons.video,
          label: '동영상 더 촬영',
          onPressed: () => Navigator.of(context).pop(_AddChoice.video),
        ),
        PrimaryButton(
          label: isForOpenInterview ? '인터뷰에 $count개 추가' : '$count개로 인터뷰 준비',
          onPressed: count == 0 ? null : () => Navigator.of(context).pop(_AddChoice.confirm),
        ),
      ],
    );
  }
}

class _CameraDeniedDialog extends StatelessWidget {
  const _CameraDeniedDialog();

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '카메라를 쓸 수 없습니다',
        children: [
          const Text('기기 설정에서 카메라를 허용하거나, 이미 찍은 파일을 고르세요.'),
          PrimaryButton(
            label: '기기에서 파일 선택',
            onPressed: () => Navigator.of(context).pop(_AddChoice.pick),
          ),
        ],
      );
}

class _PickSourceDialog extends StatelessWidget {
  const _PickSourceDialog();

  @override
  Widget build(BuildContext context) => AppDialog(
        title: '파일 선택',
        children: [
          MenuButton(
            icon: FluentIcons.photo2,
            label: '갤러리',
            onPressed: () => Navigator.of(context).pop(true),
          ),
          MenuButton(
            icon: FluentIcons.page,
            label: '문서',
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      );
}

class _ImportProgressDialog extends StatelessWidget {
  const _ImportProgressDialog();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AddFilesViewModel>();
    return PopScope(
      canPop: false,
      child: AppDialog(
        title: '파일 준비 중',
        isClosable: false,
        children: [Text(viewModel.progressText), ProgressLine(viewModel.progress)],
      ),
    );
  }
}
