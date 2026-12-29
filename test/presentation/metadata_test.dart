import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/file_switcher.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/media_frame.dart';
import 'package:tkms_tagger/src/presentation/features/metadata/question_editor.dart';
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
    expect(find.textContaining('이 치수에서 가장 조심할 곳은 어디인가요?'), findsOneWidget);
    expect(FakePlayer.openPlayers, isEmpty);
  });

  appTest('화면을 내린 채 파일을 넘겨도 보던 자리가 그대로다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    ScrollPosition position() => Scrollable.of(app.tester.element(find.byType(MediaFrame))).position;
    await app.tester.ensureVisible(find.byType(FileSwitcher));
    await app.settle();
    for (final name in ['다음 파일', '다음 파일', '이전 파일']) {
      final offset = position().pixels;
      expect(offset, greaterThan(0));
      await app.tester.tap(app.named(name).hitTestable());
      await app.settle();
      expect(position().pixels, offset, reason: name);
    }
    expect(currentName(app), '탱크용접_시공도면.pdf');
    final offset = position().pixels;
    await app.tester.drag(find.byType(MediaFrame), const Offset(-100, 0));
    await app.settle();
    expect(currentName(app), '탱크용접_비드사진.jpg');
    expect(position().pixels, offset, reason: '밀어서 넘기기');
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

  appTest('미리보기를 밀면 넘어가고, 끝에서나 질문 위에서는 넘어가지 않는다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tester.drag(find.byType(MediaFrame), const Offset(100, 0));
    await app.settle();
    expect(currentName(app), '탱크용접_작업영상.mp4');
    await app.tester.drag(find.byType(MediaFrame), const Offset(-100, 0));
    await app.settle();
    expect(currentName(app), '탱크용접_시공도면.pdf');
    await app.tester.ensureVisible(find.byType(QuestionEditor));
    await app.tester.pump();
    await app.tester.drag(find.byType(QuestionEditor), const Offset(-150, 0), warnIfMissed: false);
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
    await app.tap(find.textContaining('00:15에서 묻기'));
    await app.tapText('00:15 연결됨');
    expect(app.interviewUseCases.currentFile!.questions.first.position, isNull);
    FakePlayer.openPlayers.single.moveTo(22400);
    await app.tapText('지금 위치 연결');
    expect(app.interviewUseCases.currentFile!.questions.first.position, 22000);
    expect(find.text('00:22 연결됨'), findsOneWidget);
    await app.tapText('완료');
    expect(find.text('00:22에서 묻기'), findsOneWidget);
  });

  appTest('답변자를 켠 순서대로 고르고 이름을 직접 추가한다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('김명장');
    await app.tapText('다른 사람');
    await app.tester.enterText(find.widgetWithText(TextBox, '다른 이름 입력'), '한명장');
    await app.settle();
    await app.tapText('추가');
    expect(app.interviewUseCases.openInterview!.info.interviewees, ['정명장', '김명장', '한명장']);
    await app.tapText('김명장');
    expect(app.interviewUseCases.openInterview!.info.interviewees, ['정명장', '한명장']);
  });

  appTest('추가한 질문은 파일을 넘겼다 돌아와도 남는다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('질문 추가');
    await app.tester.enterText(find.widgetWithText(TextBox, '예: 이때 손목은 어떻게 하나요?'), '손목은 어떻게 하나요?');
    await app.settle();
    await app.tapText('추가');
    await app.tapNamed('다음 파일');
    await app.tapNamed('이전 파일');
    expect(find.text('2. 손목은 어떻게 하나요?'), findsOneWidget);
    expect(find.text('질문 4개 · 1번 2, 2번 1, 3번 1'), findsOneWidget);
  });

  appTest('질문 메뉴에서 모든 파일에 묻고, 지운 질문은 되돌린다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    final question = app.interviewUseCases.currentFile!.questions.first.text;
    await app.tap(find.textContaining('00:15에서 묻기'));
    await app.tapNamed('질문 메뉴');
    await app.tapText('모든 파일에 묻기');
    final files = app.interviewUseCases.openInterview!.files;
    expect(files.every((f) => f.questions.any((q) => q.text == question)), isTrue);
    await app.tapNamed('질문 메뉴');
    await app.tapText('삭제');
    expect(app.interviewUseCases.currentFile!.questions, isEmpty);
    await app.interviewUseCases.undo();
    expect(app.interviewUseCases.currentFile!.questions.single.text, question);
  });

  appTest('제목을 지우면 정보 줄과 시작 버튼 위에서 알리고, 정보 시트에서 채운다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    await app.tapText('인터뷰 정보');
    await app.tester.enterText(find.widgetWithText(TextBox, '탱크용접 작업영상 외 2개'), '');
    await app.settle();
    await app.tapText('완료');
    expect(find.text('제목과 질문자를 입력하세요'), findsOneWidget);
    expect(find.textContaining('· 제목과 질문자를 입력하세요'), findsOneWidget);
  });

  appTest('동영상, PDF, 이미지 미리보기를 차례로 밀어 끝까지 갔다가 돌아온다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    final names = [for (final file in app.interviewUseCases.openInterview!.files) file.name];
    Future<void> swipe(double dx) async {
      await app.tester.ensureVisible(find.byType(MediaFrame));
      await app.settle();
      await app.tester.drag(find.byType(MediaFrame), Offset(dx, 0));
      await app.settle();
    }

    for (final name in names.skip(1)) {
      await swipe(-150);
      expect(currentName(app), name);
    }
    for (final name in names.reversed.skip(1)) {
      await swipe(150);
      expect(currentName(app), name);
    }
  });

  appTest('동영상의 오른쪽을 두 번 누르면 5초 앞으로 옮긴다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    final player = FakePlayer.openPlayers.single..moveTo(10000);
    final rect = app.tester.getRect(find.byType(MediaFrame));
    final right = Offset(rect.right - 60, rect.center.dy);
    await app.tester.tapAt(right);
    await app.tester.pump(const Duration(milliseconds: 80));
    await app.tester.tapAt(right);
    await app.settle(const Duration(seconds: 1));
    expect(player.positionMs, 15000);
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

  appTest('세로 영상의 틀은 230dp를 넘지 않고, 영상을 자르거나 늘리지 않는다', (app) async {
    await app.start(size: const Size(412, 915));
    await app.open(AppStep.metadata);
    final frame = app.tester.getSize(find.byType(MediaFrame));
    expect(frame.height, lessThanOrEqualTo(MediaFrame.PORTRAIT_HEIGHT));
    final video = app.tester.getSize(
      find.descendant(
        of: find.byType(MediaFrame),
        matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xFF808080)),
      ),
    );
    expect(video.width / video.height, closeTo(9 / 16, 0.01));
  });

  appTest('질문을 추가할 때 누른 CARO 순서를 미리 보고, 나중에 고칠 수 있다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    ExpectedQuestion added() => app.interviewUseCases.currentFile!.questions.last;

    await app.tapText('질문 추가');
    expect(find.text('보낼 값이 여기에 보입니다'), findsOneWidget);
    await app.tapText('왜 그렇게 하셨나요?');
    expect(find.text('질문 추가').hitTestable(), findsOneWidget, reason: '고른 뒤에도 시트가 열려 있다');
    expect(find.text(CaroCode.reasoning.description), findsNothing);
    await app.tapNamed('CARO 뜻');
    for (final code in CaroCode.values) {
      expect(find.text(code.description), findsOneWidget);
    }
    await app.tapNamed('CARO 뜻');
    for (final code in ['R', 'C', 'A']) {
      await app.tapText(code);
    }
    expect(find.textContaining('→'), findsNothing, reason: '미리보기는 보낼 값만 보인다');
    expect(find.text('보낼 값 RCA'), findsOneWidget);
    await app.tapText('C');
    expect(find.text('보낼 값 RA'), findsOneWidget, reason: '다시 누르면 빠지고 두 번 들어가지 않는다');
    await app.tapText('추가');
    expect((added().text, added().caroOrder), ('왜 그렇게 하셨나요?', 'RA'));
    expect(find.text('R → A'), findsOneWidget);

    await app.tapText('2. 왜 그렇게 하셨나요?');
    await app.tapText('O');
    expect(find.text('보낼 값 RAO'), findsOneWidget);
    await app.interviewUseCases.editQuestion(1, '왜 그렇게 했나요?');
    await app.interviewUseCases.setQuestionPosition(1, 3000);
    expect((added().text, added().position, added().caroOrder), ('왜 그렇게 했나요?', 3000, 'RAO'));
    await app.interviewUseCases.askInAllFiles(1);
    expect(app.interviewUseCases.openInterview!.files.map((f) => f.questions.last.caroOrder), everyElement('RAO'));
  });

  appTest('손잡이를 끌어 질문 순서를 바꾸고, 편집 중인 질문은 번호가 바뀌어도 따라간다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    List<String> texts() => [for (final q in app.interviewUseCases.currentFile!.questions) q.text];
    Finder handle(int number) =>
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '질문 $number 끌어서 옮기기');
    Future<void> drag(int from, int to) async {
      await app.tester.ensureVisible(handle(from));
      await app.settle();
      final start = app.tester.getCenter(handle(from)), end = app.tester.getCenter(handle(to));
      await app.tester.timedDragFrom(start, (end - start) * 1.2, const Duration(milliseconds: 500));
      await app.settle();
    }

    final first = texts().single;
    expect(handle(1), findsNothing, reason: '질문이 하나면 옮길 곳이 없다');
    await app.interviewUseCases.addQuestion('둘째', caroOrder: 'CA');
    await app.interviewUseCases.addQuestion('셋째');
    await app.settle();

    await drag(1, 3);
    expect(texts(), ['둘째', '셋째', first]);
    expect(app.interviewUseCases.currentFile!.questions.first.caroOrder, 'CA');
    await drag(3, 1);
    expect(texts(), [first, '둘째', '셋째']);

    await app.tapText('2. 둘째');
    expect(find.text('질문 2 편집 중'), findsOneWidget);
    expect(handle(2), findsNothing);
    await drag(3, 1);
    expect(texts(), ['셋째', first, '둘째']);
    expect(find.text('질문 3 편집 중'), findsOneWidget);
    expect(find.widgetWithText(TextBox, '둘째'), findsOneWidget);
  });

  appTest('편집을 열면 제목이 화면 안에 보인다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    for (final text in ['둘째', '셋째', '넷째']) {
      await app.interviewUseCases.addQuestion(text);
    }
    await app.settle();
    await app.tapText('2. 둘째');
    await app.tapText('4. 넷째');
    expect(find.textContaining('편집 중'), findsOneWidget);
    expect(find.text('질문 4 편집 중').hitTestable(), findsOneWidget);
  });

  appTest('질문을 화면 끝으로 끌면 화면이 따라 움직여 보이지 않던 자리에도 놓는다', (app) async {
    await app.start();
    await app.open(AppStep.metadata);
    for (var i = 2; i <= 12; i++) {
      await app.interviewUseCases.addQuestion('질문$i');
    }
    await app.settle();
    final handle = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '질문 1 끌어서 옮기기');
    await app.tester.ensureVisible(handle);
    await app.settle();
    final page = app.tester.state<ScrollableState>(
      find.ancestor(of: find.text('질문 추가'), matching: find.byType(Scrollable)).first,
    );
    final startPixels = page.position.pixels;
    final gesture = await app.tester.startGesture(app.tester.getCenter(handle));
    await app.tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 30));
    final footer = app.tester.getTopLeft(find.text('인터뷰 시작')).dy;
    final x = app.tester.getCenter(handle.first).dx;
    for (var i = 0; i < 60; i++) {
      await gesture.moveTo(Offset(x, footer - 60 - (i % 2)));
      await app.tester.pump(const Duration(milliseconds: 50));
    }
    expect(page.position.pixels, greaterThan(startPixels));
    await gesture.up();
    await app.settle();
    final texts = [for (final q in app.interviewUseCases.currentFile!.questions) q.text];
    expect(texts, hasLength(12));
    expect(texts.first, '질문2');
    final stopped = page.position.pixels;
    await app.tester.pump(const Duration(seconds: 1));
    expect(page.position.pixels, stopped, reason: '놓으면 멈춘다');
  });
}
