import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_menu_bar.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/fullscreen_side_panel.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/media_frame.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/step_tabs.dart';
import 'package:tkms_tagger/src/presentation/features/splash/splash_view.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';

/// 넘침은 예외로 잡힌다.
void main() {
  const landscapeSizes = [Size(800, 360), Size(812, 375), Size(915, 412)];
  const sizes = [
    Size(360, 800),
    Size(375, 812),
    Size(412, 915),
    ...landscapeSizes,
    Size(744, 1133),
    Size(800, 1280),
    Size(1024, 768),
    Size(1280, 800),
  ];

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

    appTest('$name, 글자 1.3배: 업무 화면 4개와 전송, 내 정보가 넘치지 않는다', (app) async {
      await app.start(size: size, textScale: 1.3);
      expect(app.tester.takeException(), isNull, reason: '파일 선택');
      await app.tapNamed('보기 조건');
      expect(app.tester.takeException(), isNull, reason: '필터');
      await app.tapText('동영상');
      await app.tapNamed('닫기');
      expect(app.tester.takeException(), isNull, reason: '걸린 조건');
      await app.tapText('초기화');
      await app.tapText('새 인터뷰');
      expect(app.tester.takeException(), isNull, reason: '새 인터뷰');
      await app.tapText('파일 없이 먼저 만들기');
      await app.interviewUseCases.addQuestion('갭이 넓어지는 시점에 토치 각도를 왜 눕혔나요?');
      for (final step in [AppStep.metadata, AppStep.studio, AppStep.home]) {
        app.coordinator.go(step);
        await app.settle();
        expect(app.tester.takeException(), isNull, reason: '파일 없는 ${step.label}');
      }
      for (final step in [AppStep.metadata, AppStep.studio]) {
        await app.open(step);
        if (step == AppStep.metadata) {
          await app.tapText('질문 추가');
          await app.tapNamed('CARO 뜻');
          for (final code in CaroCode.values) {
            await app.tapText(code.letter);
          }
          expect(app.tester.takeException(), isNull, reason: '질문 추가');
          await app.tapNamed('닫기');
          await app.interviewUseCases.setQuestionCaroOrder(0, 'CARO');
          await app.interviewUseCases.addQuestion('갭이 넓어지는 시점에 토치 각도를 왜 눕혔나요?');
          await app.settle();
          await app.tap(find.textContaining('C → A → R → O'));
          expect(app.tester.takeException(), isNull, reason: '질문 고치기');
          await app.tapText('완료');
        }
        for (final file in app.interviewUseCases.openInterview!.files.reversed) {
          await app.selectFile(file.id);
          expect(app.tester.takeException(), isNull, reason: '${step.label} ${file.name}');
        }
      }
      await app.tapNamed('녹화 방식');
      await app.tapText('음성만');
      expect(find.text('마이크 선택'), findsOneWidget);
      expect(app.tester.takeException(), isNull, reason: '마이크 선택');
      await app.tapText('자동');
      await app.tapNamed('녹화 방식');
      expect(app.tester.takeException(), isNull, reason: '녹화 방식');
      await app.tapText('영상+음성');
      await app.tapText('완료');
      for (final panel in ['구간 조절', '부위 표시']) {
        await app.tapNamed(panel);
        expect(app.tester.takeException(), isNull, reason: panel);
        await app.tapNamed(panel);
      }
      await app.record();
      expect(app.tester.takeException(), isNull, reason: '녹화 후');
      await app.open(AppStep.replay);
      expect(app.tester.takeException(), isNull, reason: '확인·전송');
      final menuRect = app.tester.getRect(find.byType(AppMenuBar).hitTestable());
      expect(menuRect.left, 0);
      expect(size.width > size.height ? menuRect.height : menuRect.width, size.width > size.height ? size.height : size.width);
      await app.causeCondition(NetCondition.serverUnreachable);
      for (final menu in [AppMenu.transfer, AppMenu.account]) {
        await app.tapMenu(menu);
        expect(app.tester.takeException(), isNull, reason: menu.label);
      }
    });
  }

  for (final size in landscapeSizes) {
    final name = '폰 가로 ${size.width.toInt()}×${size.height.toInt()}';
    appTest('$name: 전체 화면이 되지 않고 태블릿 가로처럼 두 단으로 놓는다', (app) async {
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
        expect(app.orientations.last, isEmpty, reason: '모든 방향을 허용한다');
        expect(find.byType(ExitFullscreenAction).hitTestable(), findsNothing, reason: step.label);
        expect(find.byType(StepTabs).hitTestable(), findsOneWidget, reason: step.label);
        final media = app.tester.getRect(find.byType(MediaFrame).first);
        expect(media.width, lessThan(size.width * 0.65), reason: '${step.label} 두 단');
      }
    });

    appTest('$name: 아이콘으로 동영상 전체 화면을 열고 끝낸다', (app) async {
      await app.start(size: size);
      await app.open(AppStep.studio);
      await app.tapNamed('전체 화면');
      expect(app.tester.takeException(), isNull);
      expect(find.byType(StepTabs).hitTestable(), findsNothing);
      expect(app.orientations.last, ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight']);
      await app.tapNamed('전체 화면 끝내기');
      expect(find.byType(StepTabs).hitTestable(), findsOneWidget);
      expect(app.orientations.last, isEmpty);
    });

    appTest('$name, 글자 1.3배: 통신 띠가 있어도 업무 화면이 넘치지 않는다', (app) async {
      await app.start(size: size, textScale: 1.3);
      await app.causeCondition(NetCondition.serverUnreachable);
      for (final step in [AppStep.metadata, AppStep.studio, AppStep.replay]) {
        await app.open(step);
        expect(app.tester.takeException(), isNull, reason: step.label);
      }
    });
  }
}
