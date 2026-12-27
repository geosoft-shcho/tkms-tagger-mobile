import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

import '../../core/themes/app_theme.dart';

/// 저장된 로그인을 읽는 동안 보인다. 시작 화면과 같은 모양이라 바뀌는 것이 보이지 않는다.
class SplashView extends StatelessWidget {
  static const Color BACKGROUND = Color(0xFF111111);
  static const double LOGO_SIZE = 180;

  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: ColoredBox(
          color: BACKGROUND,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/logo/splash_mark.png',
                  width: LOGO_SIZE,
                  height: LOGO_SIZE,
                  semanticLabel: 'TKMS Tagger 로고',
                ),
                const SizedBox(height: 16),
                const Text('TKMS Tagger', style: AppTextStyles.SPLASH_TITLE),
              ],
            ),
          ),
        ),
      );
}
