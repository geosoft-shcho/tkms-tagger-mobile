import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/data/models/session_manifest_model.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/entities/upload.dart';
import 'package:tkms_tagger/src/domain/repositories/auth_repository.dart';
import 'package:tkms_tagger/src/domain/use_cases/file_import_use_cases.dart';
import 'package:tkms_tagger/src/domain/use_cases/transfer_use_cases.dart';
import 'package:tkms_tagger/src/presentation/core/di/dependencies.dart';
import 'package:tkms_tagger/src/presentation/core/themes/app_theme.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_buttons.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_header.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_menu_bar.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/net_banner.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/step_tabs.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/icon_action.dart';
import 'package:tkms_tagger/src/presentation/features/home/interview_table.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  appTest('저장된 로그인이 있으면 통신이 끊겨도 바로 파일 선택으로 간다', (app) async {
    app.auth.refreshResult = RefreshResult.unreachable;
    app.network.response = null;
    await app.start();
    expect(app.coordinator.currentStep.value, AppStep.home);
    expect(find.byType(InterviewTable), findsOneWidget);
  });

  appTest('로그인하지 않았으면 로그인 화면이 먼저 나오고, 로그아웃하면 돌아온다', (app) async {
    app.auth.savedUser = null;
    await app.start();
    expect(app.coordinator.currentStep.value, isNull);
    app.auth.loginFailure = LoginFailureReason.wrongCredentials;
    await app.tap(find.widgetWithText(Button, '로그인'));
    expect(find.text('아이디 또는 비밀번호가 맞지 않습니다.'), findsOneWidget);
    app.auth.loginFailure = null;
    await app.tap(find.widgetWithText(Button, '로그인'));
    expect(app.coordinator.currentStep.value, AppStep.home);
    await app.tapMenu(AppMenu.account);
    expect(find.text('이엔지니어'), findsOneWidget);
    expect(find.text('파일 3개, 2KB'), findsOneWidget);
    await app.tapText('로그아웃');
    expect(app.coordinator.currentStep.value, isNull);
  });

  appTest('로그아웃하면 인터뷰, 촬영 목록, 전송 기록을 비우고 통신 판정을 처음으로 되돌린다', (app) async {
    app.fileImport.leftCaptures = [newFile('현장사진_1.jpg', isCapturedInApp: true)];
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    await app.causeCondition(NetCondition.offline);
    expect(app.transfer.uploads, isNotEmpty);
    await app.appViewModel.didTapLogout();
    await app.settle();
    expect(app.interviewUseCases.interviews, isEmpty);
    expect(locator<FileImportUseCases>().captures, isEmpty);
    expect(locator<TransferUseCases>().uploads, isEmpty);
    expect(app.networkUseCases.condition, NetCondition.normal);
  });

  appTest('로그아웃한 동안 끝난 업로드는 다시 로그인해도 다시 올리지 않는다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    expect(locator<TransferUseCases>().pendingCount, greaterThan(0));
    await app.appViewModel.didTapLogout();
    await app.settle();
    app.transfer.finish((_) => true);
    await app.tap(find.widgetWithText(Button, '로그인'));
    final uploads = locator<TransferUseCases>().uploads;
    expect(uploads, isNotEmpty);
    expect(uploads.every((u) => u.status == UploadStatus.done), isTrue);
    expect(locator<TransferUseCases>().pendingCount, 0);
  });

  appTest('로그아웃했다가 다시 로그인하면 이전 사용자의 필터가 남지 않는다', (app) async {
    await app.start(size: const Size(360, 2400));
    await app.tapNamed('보기 조건');
    await app.tapText('동영상');
    await app.tapText('6개 보기');
    await app.appViewModel.didTapLogout();
    await app.settle();
    await app.tap(find.widgetWithText(Button, '로그인'));
    expect(find.text('인터뷰 13개'), findsOneWidget);
    expect(app.tester.widget<PickerButton>(app.named('보기 조건')).count, 0);
  });

  appTest('단계 탭은 갈 수 없는 이유를 알려준다', (app) async {
    await app.start();
    expect(find.byType(StepTabs).hitTestable(), findsNothing);
    await app.open(AppStep.metadata);
    await app.interviewUseCases.toggleInterviewee('정명장');
    await app.tap(find.descendant(of: find.byType(StepTabs), matching: find.text('녹화')));
    expect(find.text('답변자를 먼저 고르세요'), findsWidgets);
    expect(app.coordinator.currentStep.value, AppStep.metadata);
  });

  appTest('목록은 로고와 화면 이름을, 인터뷰 화면은 제목과 단계 탭을 보여주고, 녹화 중에는 시간만 남긴다', (app) async {
    await app.start();
    final home = find.byType(AppHeader).hitTestable();
    expect(find.descendant(of: home, matching: find.text('인터뷰')), findsOneWidget);
    expect(find.descendant(of: home, matching: find.byType(Image)), findsOneWidget);
    await app.open(AppStep.studio);
    final title = app.interviewUseCases.openInterview!.info.title;
    for (final step in StepTabs.STEPS) {
      app.coordinator.go(step);
      await app.settle();
      final header = find.byType(InterviewHeader).hitTestable();
      expect(find.descendant(of: header, matching: find.text(title)), findsOneWidget, reason: step.label);
      expect(app.tester.widget<StepTabs>(find.byType(StepTabs).hitTestable()).current, step);
    }
    await app.open(AppStep.studio);
    await app.tapText('녹화 시작');
    expect(find.textContaining('녹화 중 0').hitTestable(), findsOneWidget);
    expect(app.named('목록으로').hitTestable(), findsNothing);
    expect(app.named('인터뷰 메뉴').hitTestable(), findsNothing);
    expect(find.byType(StepTabs).hitTestable(), findsNothing);
    await app.tapText('녹화 끝내기');
    expect(find.byType(StepTabs).hitTestable(), findsOneWidget);
  });

  appTest('목록으로 나갔다가 이어서 하기로 열어 둔 인터뷰에 돌아간다', (app) async {
    await app.start();
    expect(find.textContaining('이어서 하기'), findsNothing);
    await app.open(AppStep.studio);
    final interview = app.interviewUseCases.openInterview!;
    await app.selectFile(interview.files.last.id);
    await app.tapNamed('목록으로');
    expect(app.coordinator.currentStep.value, AppStep.home);
    await app.tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, 300));
    await app.settle();
    await app.tap(find.textContaining('이어서 하기 · '));
    expect(app.coordinator.currentStep.value, isNot(AppStep.home));
    expect(app.interviewUseCases.openInterview!.id, interview.id);
    expect(app.interviewUseCases.currentFile!.id, interview.files.last.id);
  });

  appTest('답변이 있으면 인터뷰 메뉴에서 전송 데이터를 본다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.tapNamed('인터뷰 메뉴');
    expect(find.text('전송 데이터 보기'), findsNothing);
    await app.tapNamed('닫기');
    await app.record();
    await app.open(AppStep.replay);
    await app.tapNamed('인터뷰 메뉴');
    await app.tapText('전송 데이터 보기');
    expect(find.text('전송 데이터'), findsOneWidget);
  });

  appTest('메뉴는 로그인한 뒤 모든 화면에 보이고, 글자를 입력하는 동안에는 가리지 않게 숨긴다', (app) async {
    await app.start();
    for (final step in AppStep.values) {
      await app.open(step);
      for (final menu in AppMenu.values) {
        expect(app.menu(menu).hitTestable(), findsOneWidget, reason: '${step.label} ${menu.label}');
      }
    }
    await app.open(AppStep.home);
    app.tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await app.settle();
    expect(find.byType(AppMenuBar).hitTestable(), findsNothing);
  });

  appTest('다른 메뉴를 보고 돌아오면 저장한 녹화 화면이 그대로고, 한 번 더 누르면 목록으로 간다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    expect(find.text('답변을 저장했습니다.').hitTestable(), findsOneWidget);
    await app.tapMenu(AppMenu.transfer);
    expect(app.coordinator.currentStep.value, isNull);
    expect(app.coordinator.currentMenu.value, AppMenu.transfer);
    await app.tapMenu(AppMenu.account);
    await app.tapMenu(AppMenu.interviews);
    expect(app.coordinator.currentStep.value, AppStep.studio);
    expect(find.text('답변을 저장했습니다.').hitTestable(), findsOneWidget);
    await app.tapMenu(AppMenu.interviews);
    expect(app.coordinator.currentStep.value, AppStep.home);
    await app.tapMenu(AppMenu.account);
    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(app.coordinator.currentStep.value, AppStep.home);
  });

  appTest('녹화 중에는 메뉴를 눌러도 녹화가 이어진다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.tapText('녹화 시작');
    await app.tester.tap(app.menu(AppMenu.transfer).hitTestable(), warnIfMissed: false);
    await app.settle();
    expect(app.coordinator.currentStep.value, AppStep.studio);
    expect(find.textContaining('녹화 중 0').hitTestable(), findsOneWidget);
    await app.tapText('녹화 끝내기');
  });

  appTest('통신이 정상이어도 전송에서 진행 상황을 보고, 다 보내면 비어 있다고 알린다', (app) async {
    await app.start();
    await app.tapMenu(AppMenu.transfer);
    expect(find.text('기다리는 전송이 없습니다'), findsOneWidget);
    await app.tapMenu(AppMenu.interviews);
    await app.open(AppStep.studio);
    await app.record();
    await app.tapMenu(AppMenu.transfer);
    expect(app.networkUseCases.condition, NetCondition.normal);
    expect(find.textContaining('올리는 중'), findsOneWidget);
    expect(find.byType(ProgressBar), findsOneWidget);
    final menuBar = app.tester.widget<AppMenuBar>(find.byType(AppMenuBar).hitTestable());
    expect((menuBar.transferCount, menuBar.hasFailure), (1, false));
    app.transfer.finish((_) => true);
    await app.settle();
    expect(find.text('기다리는 전송이 없습니다'), findsOneWidget);
  });

  appTest('통신 띠를 누르면 전송으로 가고, 서버가 거부한 인터뷰를 확인하러 간다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    await app.causeCondition(NetCondition.rejected);
    await app.tap(find.byType(NetBanner));
    expect(app.coordinator.currentMenu.value, AppMenu.transfer);
    await app.tapText('확인하기');
    expect(app.coordinator.currentStep.value, AppStep.replay);
    expect(app.interviewUseCases.openInterview!.id, BUNDLE_ID);
  });

  appTest('전송 화면의 통신 띠는 서버에 닿지 않을 때 눌러 다시 확인한다', (app) async {
    await app.start();
    await app.causeCondition(NetCondition.serverUnreachable);
    await app.tapMenu(AppMenu.transfer);
    await app.elapse(NetSnapshot.MIN_HOLD);
    app.network.response = const Duration(milliseconds: 20);
    await app.tap(find.byType(NetBanner));
    expect(app.networkUseCases.condition, isNot(NetCondition.serverUnreachable));
    expect(app.coordinator.currentMenu.value, AppMenu.transfer);
  });

  appTest('아이콘 버튼은 이름이 있고 48dp보다 작지 않다', (app) async {
    await app.start();
    await app.open(AppStep.studio);
    await app.record();
    for (final step in AppStep.values) {
      await app.open(step);
      for (final element in find.byType(IconAction).evaluate()) {
        final action = element.widget as IconAction;
        expect(action.name, isNotEmpty);
        expect(element.size!.width, greaterThanOrEqualTo(AppSizes.TOUCH), reason: action.name);
        expect(element.size!.height, greaterThanOrEqualTo(AppSizes.TOUCH), reason: action.name);
      }
    }
  });

  appTest('목록 한 줄이 인터뷰 하나이고, 묶음은 형식 썸네일과 파일 수를 보여준다', (app) async {
    await app.start(size: const Size(360, 4000));
    final rows = find.descendant(of: find.byType(InterviewTable), matching: find.byType(IconAction));
    expect(rows, findsNWidgets(app.interviewUseCases.interviews.length));
    expect(find.textContaining('동영상 1, PDF 1, 이미지 1 · '), findsOneWidget);
    expect(find.text('서버'), findsNWidgets(5));
    await app.tester.enterText(find.byType(TextBox).first, '시공도면');
    await app.settle();
    expect(rows, findsOneWidget);
    await app.tester.enterText(find.byType(TextBox).first, '없는 단어');
    await app.settle();
    expect(find.text('조건에 맞는 인터뷰가 없습니다'), findsOneWidget);
  });

  appTest('서버에서 고르기는 에셋을 고른 순서대로 받아 인터뷰 준비로 가고, 목록에 있는 에셋은 고를 수 없다', (app) async {
    await app.start(size: const Size(360, 4000));
    await app.tapText('새 인터뷰');
    await app.tapText('서버에서 고르기');
    expect(find.text('목록에 있음'), findsNWidgets(5));
    await app.tap(find.text('목록에 있음').first);
    expect(find.text('0개로 인터뷰 준비'), findsOneWidget);
    await app.tapText('도장_표면처리_기준.txt');
    await app.tapText('블록조립_치수검사표.pdf');
    await app.tapText('2개로 인터뷰 준비');
    expect(app.coordinator.currentStep.value, AppStep.metadata);
    final files = app.interviewUseCases.openInterview!.files;
    expect(files.map((file) => file.name), ['도장_표면처리_기준.txt', '블록조립_치수검사표.pdf']);
    expect(files.every((file) => file.origin == FileOrigin.server && file.isDownloaded), isTrue);
    expect(find.text('파일 준비 중'), findsNothing);
  });

  appTest('서버에 닿지 않으면 에셋 시트에 연결 실패를 알리고 다시 시도할 수 있다', (app) async {
    app.assets.isReachable = false;
    await app.start(size: const Size(360, 4000));
    await app.tapText('새 인터뷰');
    await app.tapText('서버에서 고르기');
    expect(find.text('서버에 연결하지 못했습니다. 통신 상태를 확인하고 다시 시도하세요.'), findsOneWidget);
    app.assets.isReachable = true;
    await app.tapText('다시 시도');
    expect(find.text('도장_표면처리_기준.txt'), findsOneWidget);
  });

  appTest('카드 메뉴로 지우면 묶인 파일이 모두 사라지고 실행 취소할 수 있다', (app) async {
    await app.start();
    await app.tapNamed('탱크용접 작업영상 외 2개 메뉴');
    await app.tapText('인터뷰를 목록에서 삭제');
    expect(app.interviewUseCases.findInterview(BUNDLE_ID), isNull);
    expect(find.text('인터뷰를 삭제했습니다'), findsOneWidget);
    await app.tapNamed('실행 취소');
    expect(app.interviewUseCases.findInterview(BUNDLE_ID)!.files, hasLength(3));
  });

  appTest('기기에서 고른 여러 파일은 인터뷰 하나로 열리고, 읽지 못한 파일을 알린다', (app) async {
    await app.start();
    app.fileImport.picked = [newFile('가.mp4'), newFile('나.hwp'), newFile('다.txt')];
    await app.tapText('새 인터뷰');
    await app.tapText('기기 파일');
    expect(app.coordinator.currentStep.value, AppStep.metadata);
    expect(app.interviewUseCases.openInterview!.files, hasLength(2));
    expect(find.textContaining('읽지 못한 파일: 나.hwp'), findsWidgets);
    expect(app.transfer.uploads, hasLength(2));
  });

  appTest('찍은 파일을 모아 한 번에 묶고, 카메라를 쓸 수 없으면 다른 길을 알려준다', (app) async {
    await app.start();
    await app.tapText('새 인터뷰');
    await app.tapText('사진 촬영');
    expect(find.text('촬영한 파일 1개'), findsOneWidget);
    await app.tapText('동영상 더 촬영');
    await app.tapText('2개로 인터뷰 준비');
    expect(app.interviewUseCases.openInterview!.files.every((f) => f.isCapturedInApp), isTrue);
    app.coordinator.go(AppStep.home);
    await app.settle();
    app.fileImport.isDenied = true;
    await app.tapText('새 인터뷰');
    await app.tapText('사진 촬영');
    expect(find.text('카메라를 쓸 수 없습니다'), findsOneWidget);
  });

  appTest('찍은 파일은 갤러리에도 저장한다', (app) async {
    await app.start();
    await app.tapText('새 인터뷰');
    await app.tapText('사진 촬영');
    expect(app.fileImport.galleryNames, [matches(RegExp(r'^촬영사진_\d{8}_\d{6}\.jpg$'))]);
  });

  appTest('갤러리에 저장하지 못해도 안내만 하고 촬영을 이어간다', (app) async {
    app.fileImport.isGallerySaveFailing = true;
    await app.start();
    await app.tapText('새 인터뷰');
    await app.tapText('사진 촬영');
    expect(find.textContaining('갤러리에 저장하지 못했습니다'), findsWidgets);
    expect(find.text('촬영한 파일 1개'), findsOneWidget);
    await app.tapText('1개로 인터뷰 준비');
    expect(app.interviewUseCases.openInterview!.files.single.isCapturedInApp, isTrue);
  });

  appTest('묶기 전에 꺼졌던 촬영 파일을 되찾는다', (app) async {
    app.fileImport.leftCaptures = [newFile('현장사진_1.jpg', isCapturedInApp: true)];
    await app.start();
    expect(find.text('촬영한 파일 1개가 남아 있습니다.'), findsOneWidget);
    await app.tapText('이어서 묶기');
    await app.tapText('1개로 인터뷰 준비');
    expect(app.interviewUseCases.openInterview!.files.single.isCapturedInApp, isTrue);
    app.coordinator.go(AppStep.home);
    await app.settle();
    expect(find.textContaining('남아 있습니다'), findsNothing);
  });

  appTest('필터에서 고른 조건이 목록에 함께 걸리고, 하나씩 빼거나 모두 지운다', (app) async {
    await app.start(size: const Size(360, 2400));
    expect(find.text('인터뷰 13개'), findsOneWidget);
    await app.tapNamed('보기 조건');
    await app.tapText('동영상');
    expect(find.text('6개 보기'), findsOneWidget);
    await app.tap(find.widgetWithText(ChoiceButton, '정명장'));
    await app.tapText('2개 보기');
    expect(find.text('인터뷰 2개'), findsOneWidget);
    expect(app.tester.widget<PickerButton>(app.named('보기 조건')).count, 2);
    await app.tapText('동영상');
    expect(find.text('인터뷰 3개'), findsOneWidget);
    await app.tapText('초기화');
    expect(find.text('인터뷰 13개'), findsOneWidget);
  });

  appTest('iOS에서는 갤러리와 문서를 바로 고른다', (app) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await app.start();
      app.fileImport.picked = [newFile('가.mp4')];
      await app.tapText('새 인터뷰');
      expect(find.text('기기 파일'), findsNothing);
      expect(find.text('문서'), findsOneWidget);
      await app.tapText('갤러리');
      expect(app.coordinator.currentStep.value, AppStep.metadata);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  appTest('파일이 없으면 추가 방법을 알려준다', (app) async {
    await app.start();
    expect(find.text('파일이 없습니다'), findsOneWidget);
  }, interviews: () => FakeInterviewRepository(interviews: []));

  appTest('파일 10개를 묶은 인터뷰를 준비부터 전송까지 마치고, 답변마다 자기 파일이 남는다', (app) async {
    await app.start(size: const Size(412, 1600));
    app.fileImport.picked = [
      for (var i = 0; i < 10; i++) newFile('현장$i.${['mp4', 'pdf', 'jpg', 'txt'][i % 4]}'),
    ];
    await app.tapText('새 인터뷰');
    await app.tapText('기기 파일');
    await app.tapText('김명장');
    await app.tapText('인터뷰 시작');
    final files = app.interviewUseCases.openInterview!.files;
    for (var i = 0; i < files.length; i++) {
      expect(app.interviewUseCases.currentFile!.id, files[i].id);
      await app.record();
      await app.tap(find.textContaining(i < 9 ? '다음 파일' : '확인').hitTestable().last);
    }
    expect(app.coordinator.currentStep.value, AppStep.replay);
    await app.tapText('TKMS로 보내기');
    await app.tapText('보내기');
    app.transfer.finish((_) => true);
    await app.settle();
    expect(find.text('전송을 마쳤습니다'), findsOneWidget);
    final interview = app.interviewUseCases.openInterview!;
    final json = SessionManifestModel.toJson(interview, createdBy: TEST_USER.id, uploads: app.transfer.uploads);
    final annotations = (json['tacit_annotations'] as List).cast<Map<String, dynamic>>();
    expect(annotations.map((a) => a['file_id']), files.map((f) => f.id));
    expect(annotations.map((a) => a['annotation_id']).toSet(), hasLength(10));
  });

  appTest('시트를 닫은 뒤에도 뒤로 가기는 앱이 맡아 앞 단계로 가고, 목록에서는 운영체제에 맡긴다', (app) async {
    await app.start();
    bool? isHandledByApp;
    final messenger = app.tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') isHandledByApp = call.arguments as bool;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await app.open(AppStep.replay);
    await app.tapNamed('인터뷰 메뉴');
    await app.tapNamed('닫기');
    for (final step in [AppStep.studio, AppStep.metadata, AppStep.home]) {
      expect(isHandledByApp, isTrue);
      await app.tester.binding.handlePopRoute();
      await app.settle();
      expect(app.coordinator.currentStep.value, step);
    }
    expect(isHandledByApp, isFalse);
  });

  appTest('파일 없이 인터뷰를 만들어 준비하고, 녹화 화면에서 파일을 더하면 이어서 시작한다', (app) async {
    await app.start();
    await app.tapText('새 인터뷰');
    await app.tapText('파일 없이 먼저 만들기');
    expect(app.coordinator.currentStep.value, AppStep.metadata);
    expect(find.text('아직 파일이 없습니다').hitTestable(), findsOneWidget);
    expect(find.text('인터뷰 시작'), findsNothing);
    await app.tapText('김명장');
    await app.interviewUseCases.addQuestion('무엇을 보고 판단하나요?');
    await app.settle();
    expect(find.text('질문 1개 · 파일을 추가하면 녹화할 수 있습니다'), findsOneWidget);

    await app.tapText('녹화');
    expect(app.coordinator.currentStep.value, AppStep.studio);
    expect(FakeRecorder.prepareCount, 0, reason: '파일이 없으면 카메라를 열지 않는다');
    expect(find.text('녹화 시작'), findsNothing);
    expect(find.text('준비한 질문 1개').hitTestable(), findsOneWidget);

    app.fileImport.picked = [newFile('작업.mp4')];
    await app.tapText('파일 추가');
    expect(find.text('파일 없이 먼저 만들기'), findsNothing);
    await app.tapText('기기 파일');
    await app.settle();
    expect(app.coordinator.currentStep.value, AppStep.metadata);
    expect(app.interviewUseCases.currentFile!.questions.single.text, '무엇을 보고 판단하나요?');
    await app.tapText('인터뷰 시작');
    await app.record();
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
  });

  appTest('파일이 없는 인터뷰는 목록에 표시하고 파일이 있어야 하는 메뉴를 두지 않는다', (app) async {
    await app.start();
    await app.interviewUseCases.createEmptyInterview();
    await app.settle();
    expect(find.text('파일 없음'), findsOneWidget);
    await app.tapNamed('${app.interviewUseCases.openInterview!.displayName} 메뉴');
    expect(find.text('파일 교체'), findsNothing);
    expect(find.text('기기에서 파일 지우기'), findsNothing);
    await app.tapText('인터뷰를 목록에서 삭제');
    expect(find.text('파일 없음'), findsNothing);
    expect(find.text('인터뷰를 삭제했습니다'), findsOneWidget);
  });

  appTest('필터에서 CARO로 인터뷰를 찾고, 걸린 조건을 누르면 빠진다', (app) async {
    await app.start();
    await app.interviewUseCases.createEmptyInterview();
    await app.interviewUseCases.addQuestion('왜 그렇게 하셨나요?', caroOrder: 'RO');
    final title = app.interviewUseCases.openInterview!.displayName;
    await app.settle();
    await app.tapNamed('보기 조건');
    await app.tapText('R 근거');
    await app.tapText('1개 보기');
    expect(find.text('인터뷰 1개'), findsOneWidget);
    expect(find.text(title), findsWidgets);
    await app.tapText('R 근거');
    expect(find.text('인터뷰 1개'), findsNothing);
  });
}
