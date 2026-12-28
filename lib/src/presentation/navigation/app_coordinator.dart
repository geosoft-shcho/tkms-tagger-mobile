import 'package:fluent_ui/fluent_ui.dart';

import '../core/themes/app_icons.dart';

/// 업무 화면 4개. 순서가 하단 메뉴의 순서다.
enum AppStep {
  home('/home', '파일 선택', FluentIcons.folder_horizontal),
  metadata('/metadata', '인터뷰 준비', FluentIcons.bulleted_list),
  studio('/studio', '질문·녹화', AppIcons.RECORD),
  replay('/replay', '확인·전송', FluentIcons.send);

  final String path;
  final String label;
  final IconData icon;

  const AppStep(this.path, this.label, this.icon);
}

/// 화면 이동을 한곳에서 맡는다. 다음 화면이 한 번만 쓸 값을 함께 넘긴다.
class AppCoordinator {
  static const String SPLASH_PATH = '/splash';
  static const String LOGIN_PATH = '/login';

  /// 라우터를 만든 뒤 연결한다.
  late void Function(String path) navigate;

  /// 지금 보이는 업무 화면. 스플래시와 로그인에서는 null
  final ValueNotifier<AppStep?> currentStep = ValueNotifier(null);

  /// 파일 선택 화면에서 서버 파일을 고르게 해 달라는 요청. 값은 열어 둔 인터뷰에 추가할지 여부
  final ValueNotifier<bool?> serverPickRequest = ValueNotifier(null);

  AppStep _returnStep = AppStep.home;
  String? _redoAnnotationId;
  String? _openedAnnotationId;

  void go(AppStep step) => navigate(step.path);

  /// 답변을 다시 녹화하러 간다.
  void goToRedo(String annotationId) {
    _redoAnnotationId = annotationId;
    go(AppStep.studio);
  }

  /// 확인 화면에서 펼쳐 둘 답변을 정하고 간다.
  void goToReplay({String? openedAnnotationId}) {
    _openedAnnotationId = openedAnnotationId;
    go(AppStep.replay);
  }

  /// 파일 선택 화면에서 서버 파일을 고르게 한다.
  void goToServerFiles({required bool isForOpenInterview}) {
    serverPickRequest.value = isForOpenInterview;
    go(AppStep.home);
  }

  /// 다시 로그인하면 보던 화면으로 돌아온다.
  void goToLogin({AppStep returnStep = AppStep.home}) {
    _returnStep = returnStep;
    navigate(LOGIN_PATH);
  }

  String get pathAfterLogin => _returnStep.path;

  String? takeRedoAnnotationId() {
    final id = _redoAnnotationId;
    _redoAnnotationId = null;
    return id;
  }

  String? takeOpenedAnnotationId() {
    final id = _openedAnnotationId;
    _openedAnnotationId = null;
    return id;
  }

  void handlePathChange(String path) {
    currentStep.value = AppStep.values.where((step) => step.path == path).firstOrNull;
    if (currentStep.value != null) _returnStep = AppStep.home;
  }
}
