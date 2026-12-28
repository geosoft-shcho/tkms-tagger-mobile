import 'dart:async';

import '../entities/annotation.dart';
import '../entities/interview.dart';
import '../entities/source_file.dart';
import '../entities/upload.dart';
import '../repositories/media_repository.dart';
import '../repositories/transcription_repository.dart';
import '../repositories/transfer_repository.dart';
import 'interview_use_cases.dart';
import 'observable.dart';

/// 기기에 저장된 것을 서버로 보내고, 서버 결과를 인터뷰에 반영한다.
class TransferUseCases with Observable {
  final TransferRepository _repository;
  final TranscriptionRepository _transcriptionRepository;
  final MediaRepository _mediaRepository;
  final InterviewUseCases _interviewUseCases;
  final Set<String> _transcribingKeys = {};
  final Map<String, double> _downloadsByFileId = {};
  StreamSubscription<void>? _subscription;

  TransferUseCases(
    this._repository,
    this._transcriptionRepository,
    this._mediaRepository,
    this._interviewUseCases,
  );

  List<Upload> get uploads => _repository.uploads;

  Stream<int> get speeds => _repository.speeds;

  int get pendingCount => uploads.where((u) => u.isPending).length;

  bool isDownloading(String fileId) => _downloadsByFileId.containsKey(fileId);

  double downloadProgressOf(Interview interview) =>
      interview.files.fold(0.0, (sum, f) => sum + (f.isDownloaded ? 1 : _downloadsByFileId[f.id] ?? 0)) /
      interview.files.length;

  List<Upload> uploadsOf(Interview interview) {
    final keys = _requiredKeysOf(interview);
    return [
      for (final upload in uploads)
        if (keys.contains(upload.key)) upload,
    ];
  }

  double sendProgressOf(Interview interview) {
    final keys = _requiredKeysOf(interview);
    return uploadsOf(interview).fold(0.0, (sum, u) => sum + (u.status == UploadStatus.done ? 1 : u.progress)) /
        keys.length;
  }

  Future<void> close() async {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _downloadsByFileId.clear();
    await _repository.close();
    notifyChanged();
  }

  Future<void> open(String userId) async {
    await _subscription?.cancel();
    _subscription = _repository.changes.listen((_) => _handleUploadChange());
    await _repository.open(userId: userId, createdBy: userId);
    await _registerMissing();
    _handleUploadChange();
  }

  /// 저장하거나 보내기를 누른 직후 앱이 꺼져 등록하지 못한 전송을 등록한다.
  Future<void> _registerMissing() async {
    for (final interview in _interviewUseCases.interviews) {
      final isQueued = interview.status == InterviewStatus.queued;
      if (isQueued) await uploadSources(interview);
      if (isQueued || interview.annotations.any((a) => a.transcriptStatus == TranscriptStatus.pending)) {
        await uploadAnswers(interview);
      }
      if (isQueued && _findUpload(Upload.manifestKey(interview.id, interview.revision)) == null) {
        await _repository.enqueueManifest(interview);
      }
    }
  }

  /// 고른 파일의 원본을 뒤에서 올리기 시작한다. 서버에서 온 파일은 올리지 않는다.
  Future<void> uploadSources(Interview interview) async {
    for (final file in interview.files) {
      if (file.origin == FileOrigin.server) continue;
      final upload = _findUpload(Upload.sourceKey(file.id));
      // 다른 인터뷰로 옮긴 파일은 보관 위치가 바뀌었으므로 다시 등록한다.
      final isMoved = upload != null && upload.status != UploadStatus.done && upload.sessionId != interview.id;
      if (upload != null && !isMoved) continue;
      await _repository.enqueueSource(sessionId: interview.id, fileId: file.id, extension: file.extension);
    }
  }

  Future<void> uploadAnswers(Interview interview) async {
    for (final file in interview.files) {
      for (final annotation in file.annotations) {
        final key = Upload.answerKey(interview.id, annotation.mediaFileName);
        if (_findUpload(key) != null) continue;
        await _repository.enqueueAnswer(
          sessionId: interview.id,
          fileId: file.id,
          annotationId: annotation.id,
          mediaFileName: annotation.mediaFileName,
        );
      }
    }
  }

  /// `TKMS로 보내기`. 통신이 끊겨도 예약되고, 연결되면 이어서 보낸다.
  Future<void> send(String interviewId) async {
    final interview = _interviewUseCases.findInterview(interviewId)!;
    final revision = interview.revision + 1;
    await _interviewUseCases.setStatus(interviewId, InterviewStatus.queued, revision: revision);
    await _repository.retryRejected(interviewId);
    final queued = _interviewUseCases.findInterview(interviewId)!;
    await uploadSources(queued);
    await uploadAnswers(queued);
    await _repository.enqueueManifest(queued);
  }

  Future<void> resumeWaiting() => _repository.resumeWaiting();

  /// 지운 답변과 인터뷰의 남은 전송을 거둔다.
  Future<void> discardOrphans() async {
    final keys = {
      for (final interview in _interviewUseCases.interviews) ..._requiredKeysOf(interview),
    };
    await _repository.discard((upload) => !keys.contains(upload.key));
  }

  /// 받지 않은 서버 원본을 차례로 받는다.
  Future<void> download(String interviewId) async {
    final interview = _interviewUseCases.findInterview(interviewId)!;
    for (final file in interview.files) {
      if (file.isDownloaded || isDownloading(file.id)) continue;
      _downloadsByFileId[file.id] = 0;
      notifyChanged();
      try {
        await for (final progress in _mediaRepository.download(sessionId: interviewId, file: file)) {
          _downloadsByFileId[file.id] = progress;
          notifyChanged();
        }
        await _interviewUseCases.markDownloaded(interviewId, file.id);
      } finally {
        _downloadsByFileId.remove(file.id);
        notifyChanged();
      }
    }
  }

  String encodeManifest(Interview interview) => _repository.encodeManifest(interview);

  Upload? _findUpload(String key) => uploads.where((u) => u.key == key).firstOrNull;

  Set<String> _requiredKeysOf(Interview interview) => {
        for (final file in interview.files) ...[
          if (file.origin == FileOrigin.local) Upload.sourceKey(file.id),
          for (final a in file.annotations) Upload.answerKey(interview.id, a.mediaFileName),
        ],
        Upload.manifestKey(interview.id, interview.revision),
      };

  void _handleUploadChange() {
    for (final interview in _interviewUseCases.interviews) {
      if (interview.status == InterviewStatus.queued || interview.status == InterviewStatus.failed) {
        _updateStatus(interview);
      }
      for (final annotation in interview.annotations) {
        if (annotation.transcriptStatus == TranscriptStatus.pending) _transcribe(interview.id, annotation);
      }
    }
    notifyChanged();
  }

  /// 세션 정보와 모든 파일이 도착해야 완료다.
  void _updateStatus(Interview interview) {
    final sessionUploads = uploadsOf(interview);
    if (sessionUploads.any((u) => u.status == UploadStatus.rejected)) {
      _setStatus(interview, InterviewStatus.failed);
    } else if (sessionUploads.length == _requiredKeysOf(interview).length &&
        sessionUploads.every((u) => u.status == UploadStatus.done)) {
      _setStatus(interview, InterviewStatus.sent);
    } else {
      _setStatus(interview, InterviewStatus.queued);
    }
  }

  void _setStatus(Interview interview, InterviewStatus status) {
    if (interview.status != status) unawaited(_interviewUseCases.setStatus(interview.id, status));
  }

  Future<void> _transcribe(String interviewId, Annotation annotation) async {
    final key = Upload.answerKey(interviewId, annotation.mediaFileName);
    if (_findUpload(key)?.status != UploadStatus.done || !_transcribingKeys.add(key)) return;
    String? transcript;
    try {
      transcript = await _transcriptionRepository.fetchTranscript(
        sessionId: interviewId,
        annotationId: annotation.id,
      );
    } on TranscriptionException {
      transcript = null;
    }
    _transcribingKeys.remove(key);
    final current = _interviewUseCases
        .findInterview(interviewId)
        ?.annotations
        .where((a) => a.mediaFileName == annotation.mediaFileName)
        .firstOrNull;
    if (current == null) return;
    await _interviewUseCases.applyTranscript(interviewId, annotation.id, transcript);
  }
}
