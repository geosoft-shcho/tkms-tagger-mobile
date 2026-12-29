import 'package:fluent_ui/fluent_ui.dart';

import '../themes/app_theme.dart';
import 'media_frame.dart';

/// 파일이 없는 인터뷰의 원본 자리. 파일을 더해도 배치가 바뀌지 않게 [MediaFrame]과 같은 크기를 쓴다.
class EmptySource extends StatelessWidget {
  const EmptySource({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Container(
          constraints: BoxConstraints(
            minHeight: context.isPhoneLandscape
                ? MediaFrame.phoneLandscapeHeightOf(context)
                : constraints.maxWidth / MediaFrame.DEFAULT_ASPECT_RATIO,
          ),
          padding: const EdgeInsets.all(AppSizes.GAP_M),
          decoration: BoxDecoration(
            color: context.palette.neutralSoft,
            borderRadius: BorderRadius.circular(AppSizes.RADIUS_M),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSizes.GAP_XS,
            children: [
              Icon(FluentIcons.page_add, size: AppSizes.TOUCH, color: context.palette.lineStrong),
              const SizedBox(height: AppSizes.GAP_XS),
              Text('아직 파일이 없습니다', textAlign: TextAlign.center, style: context.typography.bodyStrong),
              Text(
                '추가한 파일을 여기에서 봅니다',
                textAlign: TextAlign.center,
                style: context.typography.caption,
              ),
            ],
          ),
        ),
      );
}
