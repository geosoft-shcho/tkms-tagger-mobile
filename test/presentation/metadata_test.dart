import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/file_switcher.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/media_frame.dart';
import 'package:tkms_tagger/src/presentation/features/metadata/shared_info_editor.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  String currentName(AppHarness app) => app.interviewUseCases.currentFile!.name;

  appTest('파일을 넘기면 미리보기와 질문이 함께 바뀌고 재생기는 하나만 연다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    expect(find.textContaining('1. 탱크용접_작업영상.mp4'), findsOneWidget);
    expect(FakePlayer.openPlayers, hasLength(1));
    await app.tapNamed('다음 파일');
    expect(currentName(app), '탱크용접_시공도면.pdf');
    expect(find.textContaining('2. 탱크용접_시공도면.pdf'), findsOneWidget);
    expect(find.text('이 치수에서 가장 조심할 곳은 어디인가요?'), findsOneWidget);
    expect(find.text('탱크용접 작업영상 외 2개'), findsOneWidget);
    expect(FakePlayer.openPlayers, isEmpty);
  });

  appTest('재생 중 앱이 가려지면 미리보기를 멈춘다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    final player = FakePlayer.openPlayers.single;
    await player.play();
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
      await app.settle();
    }
    expect(player.isPlaying, isFalse);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
      await app.settle();
    }
    expect(player.isPlaying, isFalse);
  });

  appTest('미리보기를 밀면 넘어가고, 끝에서나 입력란 위에서는 넘어가지 않는다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tester.drag(find.byType(MediaFrame), const Offset(100, 0));
    await app.settle();
    expect(currentName(app), '탱크용접_작업영상.mp4');
    await app.tester.drag(find.byType(MediaFrame), const Offset(-100, 0));
    await app.settle();
    expect(currentName(app), '탱크용접_시공도면.pdf');
    await app.tester.ensureVisible(find.byType(SharedInfoEditor));
    await app.tester.pump();
    await app.tester.drag(find.byType(SharedInfoEditor), const Offset(-150, 0), warnIfMissed: false);
    await app.settle();
    expect(currentName(app), '탱크용접_시공도면.pdf');
  });

  appTest('파일 목록에서 골라 넘어간다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('파일 1 / 3');
    expect(find.text('인터뷰 파일 3개'), findsOneWidget);
    await app.tapText('3. 탱크용접_비드사진.jpg');
    expect(currentName(app), '탱크용접_비드사진.jpg');
  });

  appTest('위치 연결은 미리보기의 지금 시각을 질문에 연결하고 다시 누르면 푼다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapNamed('위치 00:15 연결됨, 누르면 해제');
    expect(app.interviewUseCases.currentFile!.questions.first.position, isNull);
    FakePlayer.openPlayers.single.moveTo(22400);
    await app.tapNamed('미리보기의 지금 위치 연결');
    expect(app.interviewUseCases.currentFile!.questions.first.position, 22000);
    expect(find.text('00:22 연결됨'), findsOneWidget);
  });

  appTest('답변자를 켠 순서대로 고르고 이름을 직접 추가한다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('김명장');
    await app.tester.enterText(find.widgetWithText(TextBox, '다른 이름 입력'), '한명장');
    await app.settle();
    await app.tapText('추가');
    expect(app.interviewUseCases.openInterview!.info.interviewees, ['정명장', '김명장', '한명장']);
    await app.tapText('김명장');
    expect(app.interviewUseCases.openInterview!.info.interviewees, ['정명장', '한명장']);
  });

  appTest('입력한 질문은 파일을 넘겼다 돌아와도 남는다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('직접 입력');
    await app.tester.enterText(find.widgetWithText(TextBox, '질문을 입력하세요').last, '손목은 어떻게 하나요?');
    await app.settle();
    await app.tapNamed('다음 파일');
    await app.tapNamed('이전 파일');
    expect(find.text('손목은 어떻게 하나요?'), findsOneWidget);
    expect(find.text('질문 4개 · 1번 2, 2번 1, 3번 1'), findsOneWidget);
  });

  appTest('파일이 하나면 여러 파일용 요소가 없다', (app) async {
    await app.start();
    final single = app.interviewUseCases.interviews.firstWhere((i) => i.files.first.name.startsWith('EX006_루트패스_용융풀_01'));
    await app.open(AppStep.metadata, interviewId: single.id);
    expect(find.byType(FileSwitcher), findsNothing);
    expect(find.text('모든 파일에'), findsNothing);
    expect(find.text('이 파일 빼기'), findsNothing);
    expect(find.textContaining('파일 순서대로'), findsNothing);
    await app.tapText('인터뷰 시작');
    expect(app.coordinator.currentStep.value, AppStep.studio);
    expect(find.byType(FileSwitcher).hitTestable(), findsNothing);
  });

  appTest('세로 영상의 틀은 380dp를 넘지 않고, 영상을 자르거나 늘리지 않는다', (app) async {
    await app.start(size: const Size(412, 915));
    await app.open(AppStep.metadata);
    final frame = app.tester.getSize(find.byType(MediaFrame));
    expect(frame.height, lessThanOrEqualTo(MediaFrame.PORTRAIT_MAX_HEIGHT));
    final video = app.tester.getSize(
      find.descendant(
        of: find.byType(MediaFrame),
        matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xFF808080)),
      ),
    );
    expect(video.width / video.height, closeTo(9 / 16, 0.01));
  });
}
