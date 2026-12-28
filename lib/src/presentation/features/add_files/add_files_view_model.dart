import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/simulated_case.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/repositories/file_import_repository.dart';
import '../../../domain/repositories/interview_repository.dart';
import '../../../domain/use_cases/file_import_use_cases.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../app_view_model.dart';
import '../../navigation/app_coordinator.dart';

/// 파일을 고르거나 찍어 새 인터뷰로 묶거나, 열어 둔 인터뷰에 추가한다.
class AddFilesViewModel extends ChangeNotifier {
  final FileImportUseCases _fileImportUseCases;
  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final AppViewModel _appViewModel;
  final AppCoordinator _coordinator;
  int _doneCount = 0;
  int _totalCount = 0;

  AddFilesViewModel(
    this._fileImportUseCases,
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._appViewModel,
    this._coordinator,
  );

  List<NewFile> get captures => _fileImportUseCases.captures;

  /// `3개 중 2개 준비 중`
  String get progressText => '$_totalCount개 중 ${_doneCount + 1}개 준비 중';

  double get progress => _totalCount == 0 ? 0 : _doneCount / _totalCount;

  Future<List<NewFile>> pickFiles({bool onlyGallery = false}) =>
      _fileImportUseCases.pickFiles(onlyGallery: onlyGallery);

  /// 취소하면 false. 권한이 없으면 [CaptureDeniedException]을 던진다.
  Future<bool> capture(CaptureKind kind) async {
    if (_networkUseCases.simulation == SimulatedCase.cameraDenied) throw const CaptureDeniedException();
    final file = await _fileImportUseCases.capture(kind);
    if (file == null) return false;
    if (!await _fileImportUseCases.saveToGallery(file, kind)) {
      _appViewModel.showMessage('갤러리에 저장하지 못했습니다. 촬영한 파일은 앱에 보관했습니다.');
    }
    return true;
  }

  Future<void> removeCapture(NewFile file) async {
    await _fileImportUseCases.removeCapture(file);
    notifyListeners();
  }

  void pickFromServer({required bool isForOpenInterview}) =>
      _coordinator.goToServerFiles(isForOpenInterview: isForOpenInterview);

  Future<void> addFiles(List<NewFile> files, {required bool isForOpenInterview}) async {
    _totalCount = files.length;
    final failedNames = isForOpenInterview
        ? await _interviewUseCases.appendNewFiles(files, onProgress: _handleProgress)
        : await _interviewUseCases.createInterview(files, onProgress: _handleProgress);
    if (files.any((file) => file.isCapturedInApp)) await _fileImportUseCases.clearCaptures();
    if (failedNames.isNotEmpty) {
      _appViewModel.showMessage(
        '읽지 못한 파일: ${failedNames.join(', ')}. '
        '지원 형식은 ${MediaType.TYPES_BY_EXTENSION.keys.join(', ')}입니다.',
      );
    }
    if (failedNames.length == files.length) return;
    await _transferUseCases.uploadSources(_interviewUseCases.openInterview!);
    _coordinator.go(AppStep.metadata);
  }

  /// 파일이 하나인 인터뷰의 원본을 바꾼다.
  Future<void> replaceFile(String interviewId, NewFile file) async {
    final failedNames = await _interviewUseCases.replaceFile(interviewId, file);
    if (failedNames.isNotEmpty) {
      _appViewModel.showMessage('읽지 못한 파일: ${failedNames.first}');
      return;
    }
    await _transferUseCases.uploadSources(_interviewUseCases.findInterview(interviewId)!);
  }

  void _handleProgress(int doneCount) {
    _doneCount = doneCount;
    notifyListeners();
  }
}
