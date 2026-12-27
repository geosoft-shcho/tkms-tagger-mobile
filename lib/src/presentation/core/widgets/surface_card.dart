import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';

/// 내용을 묶는 면. 화면의 카드는 모두 이것을 쓴다.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  /// 골랐거나 펼친 카드
  final bool isHighlighted;

  /// 다른 카드나 대화상자 안에 놓는 카드. 그림자 없이 바탕색으로 구분한다.
  final bool isInset;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSizes.GAP_M),
    this.isHighlighted = false,
    this.isInset = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isInset ? palette.canvas : palette.surface,
        borderRadius: BorderRadius.circular(isInset ? AppSizes.RADIUS_M : AppSizes.RADIUS_L),
        boxShadow: isInset ? null : palette.cardShadows,
      ),
      // 테두리가 굵어져도 안의 내용이 밀리지 않게 위에 그린다.
      foregroundDecoration: BoxDecoration(
        border: Border.all(
          color: isHighlighted ? palette.primary : palette.line,
          width: isHighlighted ? AppSizes.BORDER_STRONG : AppSizes.BORDER,
        ),
        borderRadius: BorderRadius.circular(isInset ? AppSizes.RADIUS_M : AppSizes.RADIUS_L),
      ),
      child: child,
    );
  }
}
