import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/interview.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';

/// 준비, 녹화, 확인·전송 어디서나 여는 인터뷰 정보와 파일 편집
class InterviewEditViewModel extends ChangeNotifier {
  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  late final StreamSubscription<void> _subscription;

  InterviewEditViewModel(this._interviewUseCases, this._transferUseCases) {
    _subscription = _interviewUseCases.changes.listen((_) => notifyListeners());
  }

  Interview? get interview => _interviewUseCases.openInterview;

  String? get currentFileId => _interviewUseCases.currentFile?.id;

  /// 서버로 보낼 데이터
  String get manifest => _transferUseCases.encodeManifest(interview!);

  Future<void> didEditInfo(InterviewInfo Function(InterviewInfo info) edit) =>
      _interviewUseCases.updateInfo(edit(interview!.info));

  void didSelectFile(String fileId) => _interviewUseCases.selectFile(fileId);

  Future<void> didTapMoveFileForward(String fileId) => _interviewUseCases.moveFileForward(fileId);

  Future<void> didTapRemoveFile(String fileId) => _interviewUseCases.removeFile(fileId);

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
