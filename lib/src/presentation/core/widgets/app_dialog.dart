import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'icon_action.dart';

/// 제목과 닫기 아이콘이 있는 대화상자. 세로로 든 폰에서는 아래에서 올라오는 시트, 그 밖에는 가운데 창이다.
/// 내용이 길면 안에서 스크롤한다.
class AppDialog extends StatelessWidget {
  static const double _MAX_HEIGHT_RATIO = 0.88;

  final String title;
  final List<Widget> children;

  /// 내용을 스크롤해도 아래에 남는 버튼
  final Widget? footer;

  /// 도중에 닫을 수 없으면 닫기 아이콘을 두지 않는다.
  final bool isClosable;

  const AppDialog({super.key, required this.title, required this.children, this.footer, this.isClosable = true});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isSheet = context.isPhone && !context.isPhoneLandscape;
    const radius = Radius.circular(AppSizes.RADIUS_L);
    return Padding(
      padding: EdgeInsets.only(top: media.viewPadding.top, bottom: media.viewInsets.bottom),
      child: Align(
        alignment: isSheet ? Alignment.bottomCenter : Alignment.center,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: AppSizes.DIALOG_MAX_WIDTH,
            maxHeight: (media.size.height - media.viewInsets.bottom) * _MAX_HEIGHT_RATIO,
          ),
          padding: EdgeInsets.fromLTRB(
            AppSizes.GAP_L,
            AppSizes.GAP_S,
            AppSizes.GAP_L,
            AppSizes.GAP_L + (isSheet ? media.padding.bottom : 0),
          ),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: isSheet ? const BorderRadius.vertical(top: radius) : const BorderRadius.all(radius),
            boxShadow: context.palette.dialogShadows,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.GAP_S,
            children: [
              _buildTitle(context),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.GAP_M,
                    children: children,
                  ),
                ),
              ),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitle(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Semantics(header: true, child: Text(title, style: context.typography.subtitle)),
            ),
          ),
          if (isClosable)
            IconAction(
              icon: FluentIcons.cancel,
              name: '닫기',
              hasFill: false,
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      );
}

/// 뒤의 화면은 밝은 화면에서도 어두운 화면에서도 반투명한 검정으로 가린다.
Future<T?> showAppDialog<T>(BuildContext context, WidgetBuilder builder, {bool isDismissible = true}) {
  final isSheet = context.isPhone && !context.isPhoneLandscape;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: isDismissible,
    barrierLabel: '닫기',
    transitionDuration: FluentTheme.of(context).fastAnimationDuration,
    pageBuilder: (context, _, _) => DefaultTextStyle.merge(
      style: context.typography.body,
      child: Builder(builder: builder),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      if (!isSheet) return FadeTransition(opacity: curved, child: child);
      return SlideTransition(
        position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}
