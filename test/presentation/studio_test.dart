import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/presentation/core/media/microphone.dart';
import 'package:record/record.dart' show InputDevice;
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/roi.dart';
import 'package:tkms_tagger/src/domain/entities/time_range.dart';
import 'package:tkms_tagger/src/presentation/core/media/answer_recorder.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/file_switcher.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/icon_action.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/media_frame.dart';
import 'package:tkms_tagger/src/presentation/features/studio/studio_view.dart';
import 'package:tkms_tagger/src/presentation/features/studio/studio_view_model.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  StudioViewModel studioOf(AppHarness app) => app.viewModel(StudioView);

  Future<void> openStudio(AppHarness app, {List<String> interviewees = const ['정명장']}) async {
    await app.start(size: const Size(412, 1600));
    await app.open(AppStep.studio);
    for (final name in interviewees.skip(1)) {
      await app.interviewUseCases.addInterviewee(name);
    }
    await app.settle();
  }

  appTest('탭 두 번으로 답변 하나를 저장하고, 다음 질문이 있는 파일로 이어진다', (app) async {
    await openStudio(app);
    expect(studioOf(app).range!.startMs, 15000, reason: '질문에 연결한 위치에서 시작한다');
    await app.record();
    final answer = app.interviewUseCases.openInterview!.annotations.single;
    expect((answer.interviewee, answer.startMs, answer.endMs), ('정명장', 15000, 27000));
    expect(answer.syncEvents, isNotEmpty);
    expect(find.text('답변을 저장했습니다.'), findsOneWidget);
    expect(app.transfer.uploads.where((u) => u.annotationId == answer.id || u.key.contains('TAG_01')), isNotEmpty);
    await app.tap(find.textContaining('다음 파일 질문').hitTestable().last);
    expect(app.interviewUseCases.currentFile!.name, '탱크용접_시공도면.pdf');
  });

  appTest('답변을 저장하면 앱 밖에도 사본을 둔다', (app) async {
    await openStudio(app);
    await app.record();
    final answer = app.interviewUseCases.openInterview!.annotations.single;
    expect(app.interviews.answerCopyNames, [answer.mediaFileName]);
    expect(find.textContaining('사본을 저장하지 못했습니다'), findsNothing);
  });

  appTest('사본을 저장하지 못해도 답변은 저장하고 안내한다', (app) async {
    await openStudio(app);
    app.interviews.isAnswerCopyFailing = true;
    await app.record();
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
    expect(find.text('기기에 사본을 저장하지 못했습니다. 답변은 앱에 보관했습니다.'), findsOneWidget);
  });

  appTest('뒤 카메라로 열고, 녹화 전에만 앞 카메라로 바꿀 수 있다', (app) async {
    await openStudio(app);
    expect(FakeRecorder.lastFacing, CameraFacing.back);
    await app.tapNamed('녹화 방식');
    await app.tapText('앞 카메라');
    await app.tapText('완료');
    expect(FakeRecorder.lastFacing, CameraFacing.front);
    expect(studioOf(app).facing, CameraFacing.front);
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    expect(app.named('뒤 카메라로 녹화'), findsNothing);
    await app.tapText('녹화 끝내기');
    expect(app.interviewUseCases.openInterview!.annotations.single.mode, RecordMode.videoAudio);
  });

  appTest('녹화를 잠시 멈추면 시간과 원본이 멈추고, 이어서 녹화하면 원본도 다시 재생한다', (app) async {
    await openStudio(app);
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    final player = FakePlayer.openPlayers.single;
    expect(player.isPlaying, isTrue);
    await app.tapText('잠시 멈춤');
    expect(find.textContaining('일시정지 '), findsOneWidget);
    expect(player.isPlaying, isFalse);
    final elapsedMs = studioOf(app).elapsedMs.value;
    await app.settle(const Duration(seconds: 2));
    expect(studioOf(app).elapsedMs.value, elapsedMs);
    await app.tapText('이어서 녹화');
    await app.settle(const Duration(seconds: 1));
    expect(player.isPlaying, isTrue);
    expect(studioOf(app).elapsedMs.value, greaterThan(elapsedMs));
    await app.tapText('녹화 끝내기');
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
    expect(find.text('답변을 저장했습니다.'), findsOneWidget);
  });

  appTest('멈춘 채로 앱이 가려지면 그때까지 녹화한 것을 저장한다', (app) async {
    await openStudio(app);
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    await app.tapText('잠시 멈춤');
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
      await app.settle();
    }
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
      await app.settle();
    }
    expect(find.textContaining('녹화가 중단됐습니다'), findsOneWidget);
  });

  appTest('음성만 녹음하면 카메라를 고르지 않는다', (app) async {
    await openStudio(app);
    await app.tapNamed('녹화 방식');
    expect(find.text('앞 카메라'), findsOneWidget);
    await app.tapText('음성만');
    await app.tapText('자동');
    await app.tapNamed('녹화 방식');
    expect(find.text('앞 카메라'), findsNothing);
    expect(find.text('뒤 카메라'), findsNothing);
    await app.tapText('완료');
  });

  appTest('추가 녹화는 다음 답변자로 바꾸고 질문, 구간, 부위, 녹화 방식을 그대로 쓴다', (app) async {
    await openStudio(app, interviewees: ['정명장', '박명장']);
    await app.tapNamed('녹화 방식');
    await app.tapText('음성만');
    await app.tapText('자동');
    await app.tapNamed('부위 표시');
    studioOf(app).didDrawRoi(const Roi(shape: RoiShape.rect, points: [RoiPoint(0.1, 0.1), RoiPoint(0.4, 0.4)]));
    await app.settle();
    await app.tapText('표시 완료');
    await app.record();
    expect(find.text('정명장님 답변을 저장했습니다.'), findsOneWidget);
    await app.tapText('박명장 추가 녹화');
    await app.settle(const Duration(seconds: 1));
    await app.record();
    final [first, second] = app.interviewUseCases.openInterview!.annotations;
    expect((first.interviewee, second.interviewee), ('정명장', '박명장'));
    expect(second.id, isNot(first.id));
    expect((second.question, second.startMs, second.endMs), (first.question, first.startMs, first.endMs));
    expect(second.rois.single.points, first.rois.single.points);
    expect(second.mode, RecordMode.audio);
  });

  appTest('같은 사람이 다시 녹화하면 답변 수가 늘지 않는다', (app) async {
    await openStudio(app);
    await app.record();
    await app.tapText('다시 녹화');
    if (find.text('녹화 시작').hitTestable().evaluate().isNotEmpty) await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    await app.tapText('녹화 끝내기');
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
  });

  appTest('녹화 중에는 파일을 바꾸지 못하고 전체 화면 버튼을 숨긴다', (app) async {
    await openStudio(app);
    expect(app.named('전체 화면').hitTestable(), findsOneWidget);
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    final name = app.interviewUseCases.currentFile!.name;
    studioOf(app).didStepFile(1);
    await app.settle();
    expect(app.interviewUseCases.currentFile!.name, name);
    expect(app.named('전체 화면').hitTestable(), findsNothing);
    expect(app.orientations.last, ['DeviceOrientation.portraitUp']);
    await app.tapText('녹화 끝내기');
    expect(app.orientations.last, isEmpty);
  });

  appTest('폰을 가로로 들고 녹화하면 끝낼 때까지 가로로 고정한다', (app) async {
    await openStudio(app);
    app.resize(const Size(800, 360));
    await app.settle();
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    expect(app.orientations.last, ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight']);
    expect(app.tester.takeException(), isNull);
    await app.tapText('녹화 끝내기');
    expect(app.orientations.last, isEmpty);
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
  });

  appTest('카메라를 쓸 수 없으면 음성만 녹음할 수 있다', (app) async {
    await openStudio(app);
    FakeRecorder.failure = RecordFailure.denied;
    await app.tapText('녹화 시작');
    expect(find.text('카메라를 쓸 수 없습니다'), findsOneWidget);
    FakeRecorder.failure = null;
    await app.tapText('음성만 녹음');
    await app.settle(const Duration(seconds: 1));
    expect(studioOf(app).mode, RecordMode.audio);
    if (studioOf(app).isRecording) await app.tapText('녹화 끝내기');
  });

  appTest('권한을 거부하면 앱이 다시 보여도 저절로 또 묻지 않고, 녹화를 누를 때만 묻는다', (app) async {
    await app.start(size: const Size(412, 1600));
    FakeRecorder.prepareFailure = RecordFailure.denied;
    await app.open(AppStep.studio);
    expect(FakeRecorder.prepareCount, 1);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      app.tester.binding.handleAppLifecycleStateChanged(state);
      await app.settle();
    }
    expect(FakeRecorder.prepareCount, 1);
    FakeRecorder.prepareDelay = const Duration(seconds: 2);
    await app.tapText('녹화 시작');
    expect(find.text('카메라를 쓸 수 없습니다'), findsNothing);
    await app.settle(const Duration(seconds: 3));
    expect(FakeRecorder.prepareCount, 2);
    expect(find.text('카메라를 쓸 수 없습니다'), findsOneWidget);
  });

  appTest('원본 위를 끌면 부위를 그리고, 여백에서 시작하거나 표시 모드가 아니면 그리지 않는다', (app) async {
    await openStudio(app);
    final frame = find.byType(MediaFrame);
    final center = app.tester.getCenter(frame), left = app.tester.getTopLeft(frame) + const Offset(6, 100);
    Future<void> drag(Offset from) async {
      await app.tester.dragFrom(from, const Offset(50, 60));
      await app.settle();
    }

    await drag(center);
    expect(studioOf(app).rois, isEmpty);
    expect(app.interviewUseCases.currentFile!.name, '탱크용접_작업영상.mp4', reason: '짧은 밀기는 파일을 넘기지 않는다');
    await app.tapNamed('부위 표시');
    await drag(left);
    expect(studioOf(app).rois, isEmpty, reason: '세로 영상의 옆 여백');
    await drag(center);
    expect(studioOf(app).rois, hasLength(1));
    await app.tapText('되돌리기');
    expect(studioOf(app).rois, isEmpty);
  });

  appTest('원본을 밀면 인터뷰 준비처럼 다음 파일로 넘기고, 부위 표시나 녹화 중에는 넘기지 않는다', (app) async {
    await openStudio(app);
    final files = app.interviewUseCases.openInterview!.files;
    Future<void> swipe() async {
      await app.tester.dragFrom(app.tester.getCenter(find.byType(MediaFrame)), const Offset(-150, 0));
      await app.settle();
    }

    await app.tapNamed('부위 표시');
    await swipe();
    expect(app.interviewUseCases.currentFile!.id, files[0].id);
    await app.tapNamed('부위 표시');
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    await swipe();
    expect(app.interviewUseCases.currentFile!.id, files[0].id);
    await app.tapText('녹화 끝내기');
    await swipe();
    expect(app.interviewUseCases.currentFile!.id, files[1].id);
  });

  appTest('화면을 돌려도 위치, 재생, 구간, 부위가 그대로이고 재생기를 새로 만들지 않는다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    final studio = studioOf(app)
      ..didDrawRoi(const Roi(shape: RoiShape.point, points: [RoiPoint(0.5, 0.5)]))
      ..didTapPanel(StudioPanel.range);
    await studio.didTapPlay();
    FakePlayer.openPlayers.single.moveTo(18000);
    final openedCount = FakePlayer.openedCount, range = studio.range!;
    for (final size in [const Size(800, 360), PHONE]) {
      app.resize(size);
      await app.settle();
    }
    expect(FakePlayer.openedCount, openedCount);
    expect(FakePlayer.openPlayers.single.isPlaying, isTrue);
    expect(FakePlayer.openPlayers.single.positionMs, 18000);
    expect((studio.range!.startMs, studio.range!.endMs), (range.startMs, range.endMs));
    expect((studio.rois.length, studio.panel), (1, StudioPanel.range));
  });

  appTest('문서를 보다가 다른 화면에 다녀와도 쪽수가 그대로다', (app) async {
    await openStudio(app);
    await app.selectFile(app.interviewUseCases.openInterview!.files[1].id);
    app.coordinator.go(AppStep.metadata);
    await app.settle();
    app.coordinator.go(AppStep.studio);
    await app.settle();
    expect(app.interviewUseCases.currentFile!.name, '탱크용접_시공도면.pdf');
    studioOf(app)
      ..didLoadPageCount(5)
      ..didTapPage(1);
    app.coordinator.go(AppStep.metadata);
    await app.settle();
    app.coordinator.go(AppStep.studio);
    await app.settle();
    expect(studioOf(app).pageCount, 5);
  });

  appTest('질문 카드를 밀거나 질문 목록에서 골라 다른 질문으로 간다', (app) async {
    await openStudio(app);
    final files = app.interviewUseCases.openInterview!.files;
    await app.tester.drag(find.text(studioOf(app).question), const Offset(-150, 0));
    await app.settle();
    expect(app.interviewUseCases.currentFile!.id, files[1].id);
    await app.tapText(studioOf(app).question);
    await app.tapText(files[2].askedQuestions.first.text);
    expect(app.interviewUseCases.currentFile!.id, files[2].id);
  });

  appTest('전환 줄로 파일을 넘기고 목록에서 고른다. 부위 표시 중에는 막고 녹화 중에는 숨긴다', (app) async {
    await openStudio(app);
    final files = app.interviewUseCases.openInterview!.files;
    String currentId() => app.interviewUseCases.currentFile!.id;
    final switcher = find.byType(FileSwitcher).hitTestable();
    IconAction action(String name) => app.tester.widget(app.named(name).hitTestable());
    expect(action('이전 파일').onPressed, isNull);
    await app.tap(app.named('다음 파일').hitTestable());
    expect(currentId(), files[1].id);
    await app.tap(find.text('파일 2 / 3').hitTestable());
    await app.tap(find.textContaining(files[0].name).hitTestable().last);
    expect(currentId(), files[0].id);
    await app.tapNamed('부위 표시');
    expect(action('다음 파일').onPressed, isNull);
    await app.tester.drag(switcher, const Offset(-150, 0));
    await app.settle();
    expect(currentId(), files[0].id);
    await app.tapText('표시 완료');
    await app.tapText('녹화 시작');
    await app.settle(const Duration(seconds: 1));
    expect(switcher, findsNothing);
    await app.tapText('녹화 끝내기');
    expect(find.text('동영상 · 답변 완료').hitTestable(), findsOneWidget);
    await app.tap(app.named('다음 파일').hitTestable());
    expect(currentId(), files[1].id);
  });

  appTest('전환 줄은 원본 위에 있고, 가로로 든 폰에서는 질문 위로 간다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    Rect rectOf(Type type) => app.tester.getRect(find.byType(type).hitTestable().first);
    expect(rectOf(FileSwitcher).bottom, lessThanOrEqualTo(rectOf(MediaFrame).top));
    app.resize(const Size(800, 360));
    await app.settle();
    expect(rectOf(FileSwitcher).left, greaterThan(rectOf(MediaFrame).right));
  });

  appTest('파일을 넘겼다가 돌아와도 부위와 구간이 남고, 저장한 뒤에는 남지 않는다', (app) async {
    await openStudio(app);
    final studio = studioOf(app)..didDrawRoi(const Roi(shape: RoiShape.point, points: [RoiPoint(0.5, 0.5)]));
    studio.didChangeRange(TimeRange.of(16000, 20000, studio.slot.player!.durationMs));
    studio.didStepFile(1);
    await app.settle();
    expect(studio.rois, isEmpty);
    studio
      ..didLoadPageCount(5)
      ..didTapPage(1)
      ..didDrawRoi(const Roi(shape: RoiShape.point, points: [RoiPoint(0.2, 0.2)]));
    final page = studio.page;
    studio.didStepFile(-1);
    await app.settle();
    expect((studio.rois.length, studio.range!.startMs, studio.range!.endMs), (1, 16000, 20000));
    await app.record();
    studio.didStepFile(1);
    await app.settle();
    expect((studio.rois.length, studio.page), (1, page), reason: '부위를 표시한 쪽으로 돌아간다');
    studio.didStepFile(-1);
    await app.settle();
    expect((studio.rois.length, studio.range!.startMs), (0, 15000), reason: '저장한 답변의 값은 비운다');
  });

  appTest('도구를 열면 강조 버튼이 완료로 바뀌고, 누르면 녹화 시작으로 돌아온다', (app) async {
    await openStudio(app);
    await app.tapNamed('구간 조절');
    expect(find.text('녹화 시작'), findsNothing);
    await app.tapText('구간 조절 완료');
    expect(studioOf(app).panel, isNull);
    expect(find.text('녹화 시작'), findsOneWidget);
  });

  appTest('인터뷰 메뉴에서 보던 파일을 빼면 남은 파일로 옮긴다', (app) async {
    await openStudio(app);
    final files = app.interviewUseCases.openInterview!.files;
    await app.tapNamed('인터뷰 메뉴');
    await app.tapText('파일 편집');
    await app.tapNamed('${files.first.name} 빼기');
    await app.tapNamed('닫기');
    expect(app.interviewUseCases.currentFile!.id, files[1].id);
    expect(studioOf(app).question, files[1].askedQuestions.first.text);
  });

  const usb = Microphone(id: '7', name: 'USB Samson Q2U');
  const builtIn = Microphone(id: '1', name: '기기 마이크');

  appTest('음성만을 고르면 권한을 확인한 뒤 마이크 선택 창이 열리고, 꽂은 마이크가 바로 나타난다', (app) async {
    await openStudio(app);
    FakeRecorder.microphones = const [builtIn];
    await app.tapNamed('녹화 방식');
    expect(FakeRecorder.listCount, 0, reason: '권한을 확인하기 전에는 읽지 않는다');
    await app.tapText('음성만');
    expect(find.text('마이크 선택'), findsOneWidget);
    expect(find.text(usb.name), findsNothing);

    FakeRecorder.microphones = const [builtIn, usb];
    await app.settle(const Duration(seconds: 3));
    await app.tapText(usb.name);
    expect(find.text('마이크 선택'), findsNothing);
    expect(FakeRecorder.lastMicrophone?.id, usb.id);
    expect(find.text('음성만 · ${usb.name}'), findsOneWidget);

    await app.tapNamed('녹화 방식');
    await app.tapNamed('마이크');
    await app.tapText('자동');
    expect(FakeRecorder.lastMicrophone, isNull);
  });

  appTest('마이크 권한을 거부하면 목록을 읽지 않고 알리며, 허용한 뒤 다시 열 수 있다', (app) async {
    await openStudio(app);
    FakeRecorder.prepareFailure = RecordFailure.denied;
    await app.tapNamed('녹화 방식');
    await app.tapText('음성만');
    expect(find.text('마이크를 쓸 수 없습니다'), findsOneWidget);
    expect(FakeRecorder.listCount, 0);
    await app.tapNamed('닫기');

    FakeRecorder.prepareFailure = null;
    await app.tapNamed('녹화 방식');
    await app.tapNamed('마이크');
    expect(find.text('마이크 선택'), findsOneWidget);
  });

  appTest('고른 마이크가 빠졌으면 녹화하지 않고 다시 고르게 한다', (app) async {
    await openStudio(app);
    FakeRecorder.microphones = const [builtIn, usb];
    await app.tapNamed('녹화 방식');
    await app.tapText('음성만');
    await app.tapText(usb.name);
    FakeRecorder.microphones = const [builtIn];
    await app.tapText('녹화 시작');
    expect(studioOf(app).isRecording, isFalse);
    expect(find.text('${usb.name} 연결이 끊겼습니다. 녹음할 마이크를 다시 고르세요.'), findsOneWidget);
    await app.tapText(builtIn.name);
    await app.record();
    expect(FakeRecorder.lastMicrophone?.id, builtIn.id);
    expect(app.interviewUseCases.openInterview!.annotations.single.mode, RecordMode.audio);
  });

  test('Android의 마이크 이름을 우리말로 바꾸고 녹음할 수 없는 입력은 뺀다', () {
    final microphones = microphonesOfAndroid(const [
      InputDevice(id: '1', label: 'Pixel 8 (built-in microphone, bottom)'),
      InputDevice(id: '2', label: 'Pixel 8 (built-in microphone, back)'),
      InputDevice(id: '3', label: 'Pixel 8 (FM tuner, )'),
      InputDevice(id: '4', label: 'Samson Q2U (USB device, card=1;device=0)'),
      InputDevice(id: '5', label: 'Buds (2) (Bluetooth telephony SCO, AA:BB)'),
      InputDevice(id: '6', label: 'h2w (wired headset)'),
    ]);
    expect({for (final m in microphones) m.id: m.name}, {
      '1': '기기 마이크',
      '4': 'USB Samson Q2U',
      '5': '블루투스 Buds (2)',
      '6': '유선 이어폰',
    });
  });

  appTest('녹화 화면에서 추가한 질문의 CARO 순서가 질문 카드와 목록에 보인다', (app) async {
    await openStudio(app);
    await app.tap(find.text(studioOf(app).question));
    await app.tapText('질문 추가');
    await app.tapText('무엇을 보고 판단하나요?');
    await app.tapText('O');
    await app.tapText('C');
    await app.tapText('추가');
    expect(studioOf(app).question, '무엇을 보고 판단하나요?');
    expect(find.textContaining('O → C'), findsOneWidget);
    await app.interviewUseCases.addQuestionWhileRecording('무엇을 보고 판단하나요?', caroOrder: 'CARO');
    await app.settle();
    expect(find.textContaining('C → A → R → O'), findsOneWidget, reason: '같은 질문이면 순서만 바꾼다');
  });
}
