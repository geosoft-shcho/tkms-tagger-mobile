import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';

import '../domain/entities/interview.dart';
import '../domain/entities/net_condition.dart';
import '../domain/entities/simulated_case.dart';
import '../domain/entities/upload.dart';
import '../domain/entities/user.dart';
import '../domain/repositories/interview_repository.dart';
import '../domain/use_cases/auth_use_cases.dart';
import '../domain/use_cases/file_import_use_cases.dart';
import '../domain/use_cases/interview_use_cases.dart';
import '../domain/use_cases/network_use_cases.dart';
import '../domain/use_cases/transfer_use_cases.dart';
import 'navigation/app_coordinator.dart';

/// 모든 화면이 함께 쓰는 상태: 로그인, 통신 상황, 알림, 하단 메뉴
class AppViewModel extends ChangeNotifier {
  static const Duration MESSAGE_DURATION = Duration(milliseconds: 3500);
  static const Duration UNDO_DURATION = Duration(seconds: 6);

  final AuthUseCases _authUseCases;
  final InterviewUseCases _interviewUseCases;
  final FileImportUseCases _fileImportUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final AppCoordinator _coordinator;
  final List<StreamSubscription<void>> _subscriptions = [];
  String? _openedUserId;
  String? _message;
  Object? _lastUndoToken;
  Timer? _messageTimer;
  Timer? _undoTimer;

  AppViewModel(
    this._authUseCases,
    this._interviewUseCases,
    this._fileImportUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._coordinator,
  ) {
    _subscriptions
      ..add(_authUseCases.changes.listen((_) => _handleAuthChange()))
      ..add(_interviewUseCases.changes.listen((_) => _handleInterviewChange()))
      ..add(_transferUseCases.changes.listen((_) => notifyListeners()))
      ..add(_networkUseCases.changes.listen((_) => notifyListeners()));
  }

  User? get user => _authUseCases.user;

  NetCondition get condition => _networkUseCases.condition;

  SimulatedCase get simulation => _networkUseCases.simulation;

  int get pendingCount => _transferUseCases.pendingCount;

  int get answerCount => _interviewUseCases.openInterview?.annotations.length ?? 0;

  bool get hasOpenInterview => _interviewUseCases.openInterview != null;

  String? get message => _message;

  String? get undoMessage => _interviewUseCases.undoMessage;

  /// 아직 다 보내지 못한 인터뷰와 그 파일
  List<(Interview, List<Upload>)> get unfinishedTransfers => [
        for (final interview in _interviewUseCases.interviews)
          if (_transferUseCases.uploadsOf(interview) case final uploads
              when uploads.any((u) => u.status != UploadStatus.done) ||
                  interview.status == InterviewStatus.queued ||
                  interview.status == InterviewStatus.failed)
            (interview, uploads),
      ];

  Future<StorageUsage> measureUsage() => _interviewUseCases.measureUsage();

  Future<void> start() => _authUseCases.restore();

  void didResume() {
    if (user == null) return;
    _networkUseCases.start();
    unawaited(_authUseCases.refresh());
    unawaited(_transferUseCases.resumeWaiting());
  }

  /// 앱이 닫힌 동안의 전송은 운영체제가 맡는다.
  void didPause() => _networkUseCases.stop();

  void showMessage(String message) {
    _message = message;
    _messageTimer?.cancel();
    _messageTimer = Timer(MESSAGE_DURATION, () {
      _message = null;
      notifyListeners();
    });
    notifyListeners();
  }

  /// 갈 수 없을 때도 눌리게 두고 이유를 알려준다.
  void didTapStep(AppStep step) {
    final interview = _interviewUseCases.openInterview;
    if (step == _coordinator.currentStep.value) return;
    if (step != AppStep.home && interview == null) {
      showMessage('파일을 먼저 고르세요');
      _coordinator.go(AppStep.home);
      return;
    }
    if (step == AppStep.studio && !interview!.info.isComplete) {
      showMessage(interview.info.interviewees.isEmpty ? '답변자를 먼저 고르세요' : '제목과 질문자를 입력하세요');
      _coordinator.go(AppStep.metadata);
      return;
    }
    if (step == AppStep.studio && _coordinator.currentStep.value == AppStep.metadata) {
      unawaited(_interviewUseCases.startInterview());
    }
    _coordinator.go(step);
  }

  /// 앞 단계로 간다. 첫 화면이면 false
  bool didTapBack() {
    final step = _coordinator.currentStep.value;
    if (step == null || step == AppStep.home) return false;
    _coordinator.go(AppStep.values[step.index - 1]);
    return true;
  }

  Future<void> didTapUndo() => _interviewUseCases.undo();

  Future<void> didTapCheckServer() => _networkUseCases.checkServer();

  Future<void> didTapLogout() => _authUseCases.logout();

  void didTapShowInterview(String interviewId) {
    _interviewUseCases.openInterviewWithId(interviewId);
    _coordinator.go(AppStep.replay);
  }

  /// 개발용 `상황 바꾸기`
  Future<void> didTapSimulation(SimulatedCase simulation) async {
    await _networkUseCases.simulate(simulation);
    await _authUseCases.refresh();
  }

  void _handleAuthChange() {
    final user = this.user;
    if (user?.id != _openedUserId) {
      _openedUserId = user?.id;
      if (user == null) {
        _networkUseCases.stop();
        _interviewUseCases.close();
      } else {
        unawaited(_openWorkspace(user));
      }
    }
    notifyListeners();
  }

  Future<void> _openWorkspace(User user) async {
    await _interviewUseCases.open(userId: user.id, userName: user.name);
    if (_openedUserId != user.id) return;
    await _transferUseCases.open(user.id);
    if (_openedUserId != user.id) return;
    _networkUseCases.start();
    await _authUseCases.refresh();
    await _fileImportUseCases.open(user.id);
    final captureCount = _fileImportUseCases.captures.length;
    if (captureCount > 0) showMessage('촬영한 파일 $captureCount개가 남아 있습니다. 파일 추가에서 이어서 묶으세요.');
  }

  void _handleInterviewChange() {
    final undoToken = _interviewUseCases.undoToken;
    if (undoToken != null && undoToken != _lastUndoToken) {
      _undoTimer?.cancel();
      _undoTimer = Timer(UNDO_DURATION, _interviewUseCases.clearUndo);
    } else if (undoToken == null && _lastUndoToken != null) {
      _undoTimer?.cancel();
      unawaited(_transferUseCases.discardOrphans());
    }
    _lastUndoToken = undoToken;
    notifyListeners();
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _undoTimer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _networkUseCases.stop();
    super.dispose();
  }
}
