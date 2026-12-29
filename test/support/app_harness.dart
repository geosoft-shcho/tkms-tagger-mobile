import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';
import 'package:tkms_tagger/src/domain/entities/upload.dart';
import 'package:tkms_tagger/src/domain/repositories/asset_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/auth_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/file_import_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/interview_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/media_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/network_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/settings_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/transcription_repository.dart';
import 'package:tkms_tagger/src/domain/repositories/transfer_repository.dart';
import 'package:tkms_tagger/src/domain/use_cases/interview_use_cases.dart';
import 'package:tkms_tagger/src/domain/use_cases/network_use_cases.dart';
import 'package:tkms_tagger/src/presentation/app_view_model.dart';
import 'package:tkms_tagger/src/presentation/core/di/dependencies.dart';
import 'package:tkms_tagger/src/presentation/core/media/answer_recorder.dart';
import 'package:tkms_tagger/src/presentation/core/media/media_player.dart';
import 'package:tkms_tagger/src/presentation/core/media/microphone.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_buttons.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/app_menu_bar.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/icon_action.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';
import 'package:tkms_tagger/src/presentation/tagger_app.dart';

import 'fakes.dart';

/// 파일 3개(세로 동영상, PDF, 이미지)를 묶은 샘플
const String BUNDLE_ID = 'SAMPLE_S_BUNDLE';
const Size PHONE = Size(360, 800);

/// 서버, 기기 저장소, 카메라, 재생기만 가짜로 바꾼 앱 전체
class AppHarness {
  final WidgetTester tester;
  final FakeAuthRepository auth = FakeAuthRepository();
  final FakeTransferRepository transfer = FakeTransferRepository();
  final FakeFileImportRepository fileImport = FakeFileImportRepository();
  final FakeAssetRepository assets = FakeAssetRepository();
  final FakeNetworkRepository network = FakeNetworkRepository();
  final FakeInterviewRepository interviews;
  final List<List<Object?>> orientations = [];
  DateTime _now = DateTime(2026, 12, 28, 9);

  AppHarness(this.tester, {FakeInterviewRepository? interviews})
      : interviews = interviews ?? FakeInterviewRepository();

  InterviewUseCases get interviewUseCases => locator();

  AppViewModel get appViewModel => locator();

  AppCoordinator get coordinator => locator();

  NetworkUseCases get networkUseCases => locator();

  /// 통신 판정이 쓰는 시각. [elapse]로만 흐른다.
  DateTime now() => _now;

  Future<void> start({Size size = PHONE, double textScale = 1}) async {
    FakePlayer.reset();
    FakeRecorder.failure = FakeRecorder.prepareFailure = null;
    FakeRecorder.prepareCount = 0;
    FakeRecorder.prepareDelay = Duration.zero;
    FakeRecorder.lastFacing = null;
    FakeRecorder.lastMicrophone = null;
    FakeRecorder.microphones = const [];
    FakeRecorder.listCount = 0;
    resize(size);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') orientations.add(call.arguments as List<Object?>);
      return null;
    });
    locator
      ..registerSingleton<AuthRepository>(auth)
      ..registerSingleton<SettingsRepository>(FakeSettingsRepository())
      ..registerSingleton<NetworkRepository>(network)
      ..registerSingleton<TranscriptionRepository>(FakeTranscriptionRepository())
      ..registerSingleton<InterviewRepository>(interviews)
      ..registerSingleton<MediaRepository>(FakeMediaRepository())
      ..registerSingleton<TransferRepository>(transfer)
      ..registerSingleton<FileImportRepository>(fileImport)
      ..registerSingleton<AssetRepository>(assets)
      ..registerSingleton<OpenPlayer>(FakePlayer.open)
      ..registerSingleton<CreateRecorder>(FakeRecorder.new)
      ..registerSingleton<ListMicrophones>(FakeRecorder.listMicrophones);
    registerUseCases(now: now);
    await tester.pumpWidget(const TaggerApp());
    await appViewModel.start();
    await settle();
  }

  void resize(Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
  }

  /// 도는 진행 표시가 있어 멈출 때까지 기다리지 않고 정한 시간만 흘린다.
  Future<void> settle([Duration duration = const Duration(milliseconds: 400)]) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(duration ~/ 4);
    }
  }

  Future<void> open(AppStep step, {String interviewId = BUNDLE_ID}) async {
    interviewUseCases.openInterviewWithId(interviewId);
    coordinator.go(step);
    await settle();
  }

  /// 통신 판정의 시각을 흘리고, 판정이 다시 돌 만큼 화면도 흘린다.
  Future<void> elapse(Duration duration) async {
    _now = _now.add(duration);
    await tester.pump(NetworkUseCases.TICK_INTERVAL);
  }

  /// 가짜 연결, 핑 응답, 업로드 상태로 [condition]을 만든다. 거부와 보관 만료는 올리는 답변이 있어야 한다.
  Future<void> causeCondition(NetCondition condition) async {
    switch (condition) {
      case NetCondition.offline:
        network.connectivityController.add(false);
        await tester.pump();
        await elapse(NetSnapshot.OFFLINE_DELAY);
      case NetCondition.serverUnreachable:
        network.response = null;
        for (var i = 0; i < NetSnapshot.UNREACHABLE_PING_COUNT; i++) {
          await networkUseCases.checkServer();
        }
      case NetCondition.rejected:
        transfer.finish((u) => u.kind == UploadKind.answer, UploadStatus.rejected);
      case NetCondition.expired:
        transfer.expire((u) => u.kind == UploadKind.answer);
      case NetCondition.unstable:
        for (var i = 0; i <= NetSnapshot.UNSTABLE_RECONNECT_COUNT; i++) {
          network.connectivityController
            ..add(false)
            ..add(true);
        }
      case NetCondition.slow:
        network.response = NetSnapshot.SLOW_RESPONSE * 2;
        await networkUseCases.checkServer();
      case NetCondition.recovering:
        await causeCondition(NetCondition.serverUnreachable);
        await elapse(NetSnapshot.MIN_HOLD);
        network.response = const Duration(milliseconds: 20);
        await networkUseCases.checkServer();
      case NetCondition.normal:
        break;
    }
    await settle();
  }

  Future<void> tap(Finder finder) async {
    final target = finder.hitTestable().evaluate().isEmpty ? finder.first : finder.hitTestable().first;
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle();
  }

  Future<void> tapText(String text) => tap(find.text(text));

  /// 이름이 [name]인 아이콘 버튼이나 고르기 버튼
  Finder named(String name) =>
      find.byWidgetPredicate((w) => (w is IconAction && w.name == name) || (w is PickerButton && w.name == name));

  Future<void> tapNamed(String name) => tap(named(name));

  /// 하단이나 왼쪽 메뉴의 항목
  Finder menu(AppMenu menu) => find.descendant(of: find.byType(AppMenuBar), matching: find.text(menu.label));

  Future<void> tapMenu(AppMenu item) => tap(menu(item));

  /// 파일 전환 줄의 목록에서 고른 것과 같다.
  Future<void> selectFile(String fileId) async {
    interviewUseCases.selectFile(fileId);
    await settle();
  }

  /// 답변 하나를 녹화해 저장한다.
  Future<void> record() async {
    await tapText('녹화 시작');
    await settle(const Duration(seconds: 1));
    await tapText('녹화 끝내기');
  }

  T viewModel<T>(Type view) => Provider.of<T>(tester.element(find.byType(view)), listen: false);

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    appViewModel.dispose();
    await tester.pump(const Duration(seconds: 5));
    await locator.reset();
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  }
}

void appTest(String description, Future<void> Function(AppHarness app) body, {FakeInterviewRepository Function()? interviews}) {
  testWidgets(description, (tester) async {
    final app = AppHarness(tester, interviews: interviews?.call());
    try {
      await body(app);
    } finally {
      await app.close();
    }
  });
}
