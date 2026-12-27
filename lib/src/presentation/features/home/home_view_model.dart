import 'dart:async';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/net_condition.dart';
import '../../../domain/entities/simulated_case.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/use_cases/browse_use_cases.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../core/step_view_model.dart';
import '../../navigation/app_coordinator.dart';

class HomeViewModel extends StepViewModel {
  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final BrowseUseCases _browseUseCases;
  GroupBy _groupBy = GroupBy.category;
  PersonRole _personRole = PersonRole.interviewee;
  String _query = '';
  final Set<String> _collapsedGroups = {};
  bool _isSelecting = false;
  bool _isServerOnly = false;
  bool _isForOpenInterview = false;

  /// 고른 순서. 묻는 순서가 된다.
  List<String> _pickedIds = const [];

  HomeViewModel(
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._browseUseCases,
    AppCoordinator coordinator,
  ) : super(coordinator, AppStep.home, [_interviewUseCases, _transferUseCases, _networkUseCases]) {
    coordinator.serverPickRequest.addListener(_handleServerPickRequest);
    scheduleMicrotask(_handleServerPickRequest);
  }

  GroupBy get groupBy => _groupBy;

  PersonRole get personRole => _personRole;

  String get query => _query;

  bool get isLoading => _interviewUseCases.isLoading;

  bool get isSelecting => _isSelecting;

  bool get isServerOnly => _isServerOnly;

  NetCondition get condition => _networkUseCases.condition;

  bool get hasNoFiles =>
      _interviewUseCases.interviews.isEmpty || _networkUseCases.simulation == SimulatedCase.noFiles;

  String? get openInterviewTitle => _interviewUseCases.openInterview?.info.title;

  int get pickedFileCount =>
      _pickedIds.fold(0, (sum, id) => sum + (_interviewUseCases.findInterview(id)?.files.length ?? 0));

  String get title => !_isSelecting
      ? AppStep.home.label
      : pickedFileCount > 0
          ? '파일 $pickedFileCount개 선택'
          : (_isServerOnly ? '서버 파일을 고르세요' : '인터뷰를 고르세요');

  String get confirmLabel => _isForOpenInterview ? '인터뷰에 $pickedFileCount개 추가' : '$pickedFileCount개로 인터뷰 준비';

  Map<String, List<Interview>> get interviewsByGroup {
    final interviews = [
      for (final interview in _interviewUseCases.interviews)
        if (!_isServerOnly || interview.hasServerFile) interview,
    ];
    return _browseUseCases.group(
      _browseUseCases.search(interviews, _query),
      by: _groupBy,
      role: _personRole,
      now: DateTime.now(),
    );
  }

  /// 통신이 약할 때 미리 받아 두라고 권할 파일 수
  int get suggestedDownloadCount =>
      condition.isWeak ? _interviewUseCases.interviews.where((i) => !i.isDownloaded).length : 0;

  bool isCollapsed(String group) => _collapsedGroups.contains(group);

  /// 고른 순서(1부터). 고르지 않았으면 0
  int pickedOrderOf(Interview interview) => _pickedIds.indexOf(interview.id) + 1;

  /// `준비됨 · 서버 · 기기에 있음`. 보관 여부는 통신에 문제가 있을 때만 알린다.
  String statusTextOf(Interview interview) => [
        interview.status.label,
        if (interview.hasServerFile) '서버',
        if (interview.hasServerFile && condition != NetCondition.normal)
          interview.isDownloaded
              ? '기기에 있음'
              : (interview.files.any((f) => _transferUseCases.isDownloading(f.id)) ? '받는 중' : '받기 필요'),
      ].join(' · ');

  /// 고를 수 없는 이유. 고를 수 있으면 null
  String? blockedReasonOf(Interview interview) {
    if (!_isSelecting) return null;
    if (!interview.canRegroup) return '답변이 있어 새로 묶을 수 없음';
    if (condition.isBlocked && !interview.isDownloaded) return '기기에 받은 뒤 선택 가능';
    if (_isForOpenInterview && interview.id == _interviewUseCases.openInterview?.id) return '이미 이 인터뷰에 있음';
    return null;
  }

  bool canOpen(Interview interview) => interview.isDownloaded || !condition.isBlocked;

  Interview? findInterview(String id) => _interviewUseCases.findInterview(id);

  double downloadProgressOf(Interview interview) => _transferUseCases.downloadProgressOf(interview);

  @override
  void didLeave() => _endSelection();

  void didTapGroupBy(GroupBy groupBy) {
    _groupBy = groupBy;
    _collapsedGroups.clear();
    notifyListeners();
  }

  void didTapPersonRole(PersonRole role) {
    _personRole = role;
    notifyListeners();
  }

  void didTapGroup(String group) {
    if (!_collapsedGroups.remove(group)) _collapsedGroups.add(group);
    notifyListeners();
  }

  void didChangeQuery(String query) {
    _query = query;
    notifyListeners();
  }

  void didTapSelect() {
    _isSelecting = true;
    notifyListeners();
  }

  void didTapCancelSelection() {
    final wasForOpenInterview = _isForOpenInterview;
    _endSelection();
    if (wasForOpenInterview) coordinator.go(AppStep.metadata);
  }

  void didTogglePick(Interview interview) {
    if (blockedReasonOf(interview) != null) return;
    _pickedIds = _pickedIds.contains(interview.id)
        ? [..._pickedIds.where((id) => id != interview.id)]
        : [..._pickedIds, interview.id];
    notifyListeners();
  }

  /// 고른 카드의 파일을 모두 받은 뒤 부른다.
  Future<void> didConfirmPicks() async {
    final ids = _pickedIds;
    if (ids.isEmpty) return;
    _isForOpenInterview
        ? await _interviewUseCases.appendInterviews(ids)
        : await _interviewUseCases.mergeInterviews(ids);
    _endSelection();
    unawaited(_transferUseCases.uploadSources(_interviewUseCases.openInterview!));
    coordinator.go(AppStep.metadata);
  }

  List<Interview> get pickedInterviews => [for (final id in _pickedIds) ?findInterview(id)];

  /// 상태에 맞는 화면으로 바로 간다.
  void didOpen(Interview interview) {
    _interviewUseCases.openInterviewWithId(interview.id);
    if (interview.status.isSending) return coordinator.goToReplay();
    coordinator.go(interview.status == InterviewStatus.tagging ? AppStep.studio : AppStep.metadata);
  }

  void didTapEditInfo(Interview interview) {
    _interviewUseCases.openInterviewWithId(interview.id);
    coordinator.go(AppStep.metadata);
  }

  Future<void> didTapDownload(String interviewId) => _transferUseCases.download(interviewId);

  Future<void> didTapDownloadAll() async {
    for (final interview in _interviewUseCases.interviews.where((i) => !i.isDownloaded).toList()) {
      await _transferUseCases.download(interview.id);
    }
  }

  Future<void> didTapPurge(String interviewId) => _interviewUseCases.purgeSources(interviewId);

  Future<void> didTapDelete(String interviewId) => _interviewUseCases.deleteInterview(interviewId);

  bool canPurge(Interview interview) =>
      interview.status == InterviewStatus.sent && interview.files.any((f) => f.isDownloaded);

  bool hasMissingServerSource(Interview interview) =>
      interview.files.any((f) => !f.isDownloaded && f.origin == FileOrigin.server);

  void _handleServerPickRequest() {
    final request = coordinator.serverPickRequest.value;
    if (request == null || isDisposed) return;
    coordinator.serverPickRequest.value = null;
    _isSelecting = _isServerOnly = true;
    _isForOpenInterview = request;
    _pickedIds = const [];
    notifyListeners();
  }

  void _endSelection() {
    _isSelecting = _isServerOnly = _isForOpenInterview = false;
    _pickedIds = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    coordinator.serverPickRequest.removeListener(_handleServerPickRequest);
    super.dispose();
  }
}
