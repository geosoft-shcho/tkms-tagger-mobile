import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/fullscreen_side_panel.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/step_tabs.dart';
import 'package:tkms_tagger/src/presentation/features/splash/splash_view.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';

/// 넘침은 예외로 잡힌다.
void main() {
  const sizes = [
    Size(360, 800),
    Size(375, 812),
    Size(412, 915),
    Size(744, 1133),
    Size(1024, 768),
    Size(1280, 800),
  ];
  const landscapeSizes = [Size(800, 360), Size(812, 375), Size(915, 412)];

  for (final size in sizes) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';
    appTest('$name, 글자 1.3배: 스플래시와 로그인이 넘치지 않는다', (app) async {
      app.auth.savedUser = null;
      await app.start(size: size, textScale: 1.3);
      expect(find.text('로그아웃할 때까지 로그인이 유지됩니다.', findRichText: true).evaluate().length, lessThan(3));
      expect(app.tester.takeException(), isNull);
      await app.tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: SplashView()));
      expect(app.tester.takeException(), isNull);
    });

    appTest('$name, 글자 1.3배: 업무 화면 4개가 넘치지 않는다', (app) async {
      await app.start(size: size, textScale: 1.3);
      expect(app.tester.takeException(), isNull, reason: '파일 선택');
      await app.tapNamed('보기 조건');
      expect(app.tester.takeException(), isNull, reason: '필터');
      await app.tapText('동영상');
      await app.tapNamed('닫기');
      expect(app.tester.takeException(), isNull, reason: '걸린 조건');
      await app.tapText('초기화');
      for (final step in [AppStep.metadata, AppStep.studio]) {
        await app.open(step);
        for (final file in app.interviewUseCases.openInterview!.files.reversed) {
          await app.selectFile(file.id);
          expect(app.tester.takeException(), isNull, reason: '${step.label} ${file.name}');
        }
      }
      for (final panel in ['구간 조절', '부위 표시']) {
        await app.tapNamed(panel);
        expect(app.tester.takeException(), isNull, reason: panel);
        await app.tapNamed(panel);
      }
      await app.record();
      expect(app.tester.takeException(), isNull, reason: '녹화 후');
      await app.open(AppStep.replay);
      expect(app.tester.takeException(), isNull, reason: '확인·전송');
    });
  }

  for (final size in landscapeSizes) {
    appTest('폰 가로 ${size.width.toInt()}×${size.height.toInt()}: 동영상 전체 화면이 넘치지 않는다', (app) async {
      await app.start();
      await app.open(AppStep.studio);
      await app.record();
      for (final step in [AppStep.studio, AppStep.metadata, AppStep.replay]) {
        app.resize(PHONE);
        await app.settle();
        app.coordinator.go(step);
        await app.settle();
        app.resize(size);
        await app.settle();
        expect(app.tester.takeException(), isNull, reason: step.label);
        expect(find.byType(ExitFullscreenAction).hitTestable(), findsOneWidget, reason: step.label);
        expect(find.byType(StepTabs).hitTestable(), findsNothing, reason: '단계 탭을 숨긴다');
      }
    });
  }
}
