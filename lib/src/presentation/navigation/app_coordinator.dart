import 'package:fluent_ui/fluent_ui.dart';

/// 업무 화면 4개. 목록 다음은 인터뷰의 단계 순서다.
enum AppStep {
  home('/home', '인터뷰'),
  metadata('/metadata', '준비'),
  studio('/studio', '녹화'),
  replay('/replay', '확인·전송');

  final String path;
  final String label;

  const AppStep(this.path, this.label);
}

/// 화면 이동을 한곳에서 맡는다. 다음 화면이 한 번만 쓸 값을 함께 넘긴다.
class AppCoordinator {
  static const String SPLASH_PATH = '/splash';
  static const String LOGIN_PATH = '/login';

  /// 라우터를 만든 뒤 연결한다.
  late void Function(String path) navigate;

  /// 지금 보이는 업무 화면. 스플래시와 로그인에서는 null
  final ValueNotifier<AppStep?> currentStep = ValueNotifier(null);

  /// 앱이 화면에 보이는지. 전화나 앱 전환으로 가려지면 false
  final ValueNotifier<bool> isAppVisible = ValueNotifier(true);

  AppStep _returnStep = AppStep.home;
  String? _redoAnnotationId;
  String? _requestedQuestion;
  String? _openedAnnotationId;

  void go(AppStep step) => navigate(step.path);

  /// 답변을 다시 녹화하러 간다.
  void goToRedo(String annotationId) {
    _redoAnnotationId = annotationId;
    go(AppStep.studio);
  }

  /// 지금 파일의 [question]을 녹화하러 간다.
  void goToQuestion(String question) {
    _requestedQuestion = question;
    go(AppStep.studio);
  }

  /// 확인 화면에서 펼쳐 둘 답변을 정하고 간다.
  void goToReplay({String? openedAnnotationId}) {
    _openedAnnotationId = openedAnnotationId;
    go(AppStep.replay);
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

  String? takeRequestedQuestion() {
    final question = _requestedQuestion;
    _requestedQuestion = null;
    return question;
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
