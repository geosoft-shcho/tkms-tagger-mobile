import 'dart:async';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/interview_filter.dart';
import '../../../domain/entities/net_condition.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/use_cases/browse_use_cases.dart';
import '../../../domain/use_cases/file_import_use_cases.dart';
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
  final FileImportUseCases _fileImportUseCases;
  InterviewFilter _filter = const InterviewFilter();

  HomeViewModel(
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._browseUseCases,
    this._fileImportUseCases,
    AppCoordinator coordinator,
  ) : super(coordinator, AppStep.home, [
          _interviewUseCases,
          _transferUseCases,
          _networkUseCases,
          _fileImportUseCases,
        ]);

  InterviewFilter get filter => _filter;

  bool get isLoading => _interviewUseCases.isLoading;

  NetCondition get condition => _networkUseCases.condition;

  bool get hasNoFiles => _interviewUseCases.interviews.isEmpty;

  Interview? get openInterview => _interviewUseCases.openInterview;

  /// 촬영했지만 아직 인터뷰로 만들지 않은 파일 수
  int get capturedFileCount => _fileImportUseCases.captures.length;

  /// 인터뷰를 열면 가는 단계
  AppStep stepOf(Interview interview) {
    if (interview.status.isSending) return AppStep.replay;
    return interview.status == InterviewStatus.tagging ? AppStep.studio : AppStep.metadata;
  }

  /// 조건에 맞는 인터뷰. 최근 순이다.
  List<Interview> get foundInterviews =>
      _browseUseCases.find(_interviewUseCases.interviews, _filter, now: DateTime.now());

  /// 고를 수 있는 값. 이미 고른 값은 해당하는 인터뷰가 없어져도 뺄 수 있게 남긴다.
  List<String> optionsOf(FilterField field) => {
        ..._browseUseCases.optionsOf(_interviewUseCases.interviews, field, now: DateTime.now()),
        ...?_filter.valuesByField[field],
      }.toList();

  /// 통신이 약할 때 미리 받아 두라고 권할 파일 수
  int get suggestedDownloadCount =>
      condition.isWeak ? _interviewUseCases.interviews.where((i) => !i.isDownloaded).length : 0;

  /// `파일 없음`, `서버 · 기기에 있음`. 보관 여부는 통신에 문제가 있을 때만 알린다.
  String storageTextOf(Interview interview) => [
        if (interview.files.isEmpty) '파일 없음',
        if (interview.hasServerFile) '서버',
        if (interview.hasServerFile && condition != NetCondition.normal)
          interview.isDownloaded
              ? '기기에 있음'
              : (interview.files.any((f) => _transferUseCases.isDownloading(f.id)) ? '받는 중' : '받기 필요'),
      ].join(' · ');

  bool canOpen(Interview interview) => interview.isDownloaded || !condition.isBlocked;

  Interview? findInterview(String id) => _interviewUseCases.findInterview(id);

  double downloadProgressOf(Interview interview) => _transferUseCases.downloadProgressOf(interview);

  void didChangeQuery(String query) => _setFilter(_filter.withQuery(query));

  void didToggleFilter(FilterField field, String value) => _setFilter(_filter.toggle(field, value));

  void didTapClearFilter() => _setFilter(_filter.withoutValues());

  void didTapClearAll() => _setFilter(const InterviewFilter());

  void _setFilter(InterviewFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  /// 상태에 맞는 화면으로 바로 간다.
  void didOpen(Interview interview) {
    _interviewUseCases.openInterviewWithId(interview.id);
    final step = stepOf(interview);
    step == AppStep.replay ? coordinator.goToReplay() : coordinator.go(step);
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
}
