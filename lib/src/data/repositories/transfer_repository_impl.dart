import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:background_downloader/tus.dart';

import '../../domain/entities/interview.dart';
import '../../domain/entities/simulated_case.dart';
import '../../domain/entities/upload.dart';
import '../../domain/repositories/transfer_repository.dart';
import '../datasources/local/crc32.dart';
import '../datasources/local/json_file.dart';
import '../datasources/remote/mock_server.dart';
import '../models/session_manifest_model.dart';
import '../models/upload_model.dart';

/// TUS 1.0.0으로 이어 올린다. 파일을 옮기는 일은 운영체제가 맡아 앱이 닫혀 있어도 이어진다.
class TransferRepositoryImpl implements TransferRepository {
  static const int CHUNK_SIZE = 2 * 1024 * 1024;
  static const int SUB_TASK_RETRY_COUNT = 10;
  static const int MAX_CONCURRENT_COUNT = 2;
  static const Set<int> REJECTED_CODES = {400, 413, 415};
  static const Set<int> EXPIRED_CODES = {404, 410};
  static const Duration SIMULATED_REJECT_DELAY = Duration(seconds: 1);
  static const int _BYTES_PER_MEGABYTE = 1000 * 1000;

  /// 작을수록 먼저 보낸다: 세션 정보, 답변, 원본
  static const Map<UploadKind, int> _PRIORITIES_BY_KIND = {
    UploadKind.manifest: 1,
    UploadKind.answer: 3,
    UploadKind.source: 7,
  };

  final Directory _root;
  final MockServer _server;
  final String _baseUrl;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final StreamController<int> _speeds = StreamController<int>.broadcast();
  final Map<String, Upload> _uploadsByKey = {};
  final Set<String> _simulatedRejectKeys = {};
  bool _isDownloaderReady = false;
  String _userId = '';
  String _createdBy = '';
  int _lastUploadNumber = 0;
  Future<void> _lastWrite = Future.value();

  TransferRepositoryImpl(this._root, this._server, this._baseUrl);

  File get _recordFile => File('${_root.path}/users/$_userId/uploads.json');

  @override
  List<Upload> get uploads => List.unmodifiable(_uploadsByKey.values);

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<int> get speeds => _speeds.stream;

  @override
  Future<void> open({required String userId, required String createdBy}) async {
    await _lastWrite;
    _userId = userId;
    _createdBy = createdBy;
    final json = await readJsonFile(_recordFile);
    _uploadsByKey.clear();
    for (final record in json is List ? json.cast<Map<String, dynamic>>() : <Map<String, dynamic>>[]) {
      final upload = UploadModel.toDomain(record);
      _uploadsByKey[upload.key] = upload;
    }
    if (!_isDownloaderReady) await _startDownloader();
    await resumeWaiting();
  }

  Future<void> _startDownloader() async {
    _isDownloaderReady = true;
    await registerTusLogicalTaskHandler();
    FileDownloader().registerCallbacks(
      taskStatusCallback: _handleStatus,
      taskProgressCallback: _handleProgress,
    );
    await FileDownloader().configure(
      globalConfig: (Config.holdingQueue, (MAX_CONCURRENT_COUNT, null, null)),
    );
    await FileDownloader().start();
  }

  @override
  Future<void> enqueueSource({
    required String sessionId,
    required String fileId,
    required String extension,
  }) =>
      _add(
        key: Upload.sourceKey(fileId),
        kind: UploadKind.source,
        sessionId: sessionId,
        fileId: fileId,
        path: 'sessions/$sessionId/sources/$fileId.$extension',
      );

  @override
  Future<void> enqueueAnswer({
    required String sessionId,
    required String fileId,
    required String annotationId,
    required String mediaFileName,
  }) =>
      _add(
        key: Upload.answerKey(sessionId, mediaFileName),
        kind: UploadKind.answer,
        sessionId: sessionId,
        fileId: fileId,
        annotationId: annotationId,
        path: 'sessions/$sessionId/answers/$mediaFileName',
      );

  @override
  Future<void> enqueueManifest(Interview interview) async {
    final path = 'sessions/${interview.id}/manifest_r${interview.revision}.json';
    await File('${_root.path}/users/$_userId/$path').writeAsString(encodeManifest(interview), flush: true);
    await _add(
      key: Upload.manifestKey(interview.id, interview.revision),
      kind: UploadKind.manifest,
      sessionId: interview.id,
      path: path,
    );
  }

  @override
  Future<void> retryRejected(String sessionId) async {
    for (final upload in uploads) {
      if (upload.sessionId != sessionId || upload.status != UploadStatus.rejected) continue;
      await _restart(upload, isExpired: false);
    }
  }

  @override
  Future<void> resumeWaiting() async {
    if (_server.isBlocked) return;
    final activeIds = (await FileDownloader().allTaskIds()).toSet();
    for (final upload in uploads) {
      if (upload.isPending && !activeIds.contains(upload.uploadId)) await _enqueue(upload);
    }
  }

  @override
  Future<void> discard(bool Function(Upload upload) test) async {
    final discarded = [for (final upload in uploads) if (test(upload)) upload];
    if (discarded.isEmpty) return;
    for (final upload in discarded) {
      _uploadsByKey.remove(upload.key);
    }
    await FileDownloader().cancelTasksWithIds([for (final upload in discarded) upload.uploadId]);
    _saveAndNotify();
  }

  @override
  String encodeManifest(Interview interview) => SessionManifestModel.encode(
        interview,
        createdBy: _createdBy,
        uploads: [
          for (final file in interview.files) ...[
            ?_uploadsByKey[Upload.sourceKey(file.id)],
            for (final annotation in file.annotations)
              ?_uploadsByKey[Upload.answerKey(interview.id, annotation.mediaFileName)],
          ],
        ],
      );

  @override
  Future<void> simulate(SimulatedCase simulation) async {
    _server.simulation = simulation;
    for (final key in simulation == SimulatedCase.rejected ? const <String>[] : _simulatedRejectKeys.toList()) {
      final upload = _uploadsByKey[key];
      if (upload != null) _replace(upload.copyWith(status: UploadStatus.waiting));
      _simulatedRejectKeys.remove(key);
    }
    if (_server.isBlocked) {
      final pending = [for (final upload in uploads) if (upload.isPending) upload];
      for (final upload in pending) {
        _replace(upload.copyWith(status: UploadStatus.waiting));
      }
      await FileDownloader().cancelTasksWithIds([for (final upload in pending) upload.uploadId]);
      return;
    }
    if (simulation == SimulatedCase.expired) {
      final answer = uploads.where((u) => u.kind == UploadKind.answer).lastOrNull;
      if (answer != null) await _restart(answer, isExpired: true);
    }
    await resumeWaiting();
  }

  Future<void> _add({
    required String key,
    required UploadKind kind,
    required String sessionId,
    required String path,
    String fileId = '',
    String annotationId = '',
  }) async {
    final file = File('${_root.path}/users/$_userId/$path');
    if (!file.existsSync()) return;
    final checksum = Crc32();
    await file.openRead().forEach(checksum.add);
    final upload = Upload(
      key: key,
      uploadId: _nextUploadId(),
      kind: kind,
      sessionId: sessionId,
      fileId: fileId,
      annotationId: annotationId,
      path: path,
      size: await file.length(),
      crc32: checksum.value,
    );
    final previous = _uploadsByKey[key];
    if (previous != null && previous.isPending) await FileDownloader().cancelTaskWithId(previous.uploadId);
    _replace(upload);
    await _enqueue(upload);
  }

  /// 새 업로드로 처음부터 다시 올린다.
  Future<void> _restart(Upload upload, {required bool isExpired}) async {
    final restarted = upload.copyWith(
      uploadId: _nextUploadId(),
      status: UploadStatus.waiting,
      progress: 0,
      isRestarted: isExpired,
    );
    _replace(restarted);
    await _enqueue(restarted);
  }

  Future<void> _enqueue(Upload upload) async {
    if (_server.isBlocked) return;
    if (_server.simulation == SimulatedCase.rejected) {
      await Future<void>.delayed(SIMULATED_REJECT_DELAY);
      if (_uploadsByKey[upload.key]?.uploadId != upload.uploadId) return;
      _simulatedRejectKeys.add(upload.key);
      _replace(upload.copyWith(status: UploadStatus.rejected));
      return;
    }
    final separatorIndex = upload.path.lastIndexOf('/');
    final fileName = upload.path.substring(separatorIndex + 1);
    await FileDownloader().enqueue(TusUploadTask.create(
      url: '$_baseUrl/tus/files',
      taskId: upload.uploadId,
      filename: fileName,
      directory: 'users/$_userId/${upload.path.substring(0, separatorIndex)}',
      baseDirectory: BaseDirectory.applicationSupport,
      // 업로드 전용의 짧은 토큰 자리. 로그인 토큰을 넣지 않는다.
      headers: const {'Authorization': 'Bearer mock-upload-token'},
      priority: _PRIORITIES_BY_KIND[upload.kind]!,
      chunkSize: CHUNK_SIZE,
      subTaskRetries: SUB_TASK_RETRY_COUNT,
      uploadMetadata: {
        'upload_id': upload.uploadId,
        'session_id': upload.sessionId,
        'kind': upload.kind.name,
        if (upload.fileId.isNotEmpty) 'file_id': upload.fileId,
        if (upload.annotationId.isNotEmpty) 'annotation_id': upload.annotationId,
        'file_name': fileName,
        'media_type': fileName.split('.').last,
      },
    ));
  }

  void _handleStatus(TaskStatusUpdate update) {
    final upload = _findByUploadId(update.task.taskId);
    if (upload == null || !upload.isPending) return;
    switch (update.status) {
      case TaskStatus.running:
        _replace(upload.copyWith(status: UploadStatus.uploading));
      case TaskStatus.complete:
        _replace(upload.copyWith(status: UploadStatus.done, progress: 1));
      case TaskStatus.notFound || TaskStatus.failed:
        _handleFailure(upload, update);
      case TaskStatus.canceled || TaskStatus.paused:
        _replace(upload.copyWith(status: UploadStatus.waiting));
      case TaskStatus.enqueued || TaskStatus.waitingToRetry:
        break;
    }
  }

  void _handleFailure(Upload upload, TaskStatusUpdate update) {
    final exception = update.exception;
    final code = exception is TaskHttpException ? exception.httpResponseCode : update.responseStatusCode;
    final isExpired = update.status == TaskStatus.notFound || EXPIRED_CODES.contains(code);
    // 다시 올린 것도 바로 만료되면 서버 문제다. 끝없이 반복하지 않고 대기로 둔다.
    if (isExpired && !upload.isRestarted) {
      unawaited(_restart(upload, isExpired: true));
    } else {
      final status = REJECTED_CODES.contains(code) ? UploadStatus.rejected : UploadStatus.waiting;
      _replace(upload.copyWith(status: status));
    }
  }

  void _handleProgress(TaskProgressUpdate update) {
    final upload = _findByUploadId(update.task.taskId);
    if (upload == null || !upload.isPending || update.progress < 0) return;
    _uploadsByKey[upload.key] = upload.copyWith(progress: update.progress.clamp(0, 1));
    if (update.hasNetworkSpeed) _speeds.add((update.networkSpeed * _BYTES_PER_MEGABYTE).round());
    _changes.add(null);
  }

  Upload? _findByUploadId(String uploadId) => _uploadsByKey.values.where((u) => u.uploadId == uploadId).firstOrNull;

  void _replace(Upload upload) {
    _uploadsByKey[upload.key] = upload;
    _saveAndNotify();
  }

  void _saveAndNotify() {
    final file = _recordFile;
    final json = [for (final upload in uploads) UploadModel.toJson(upload)];
    _lastWrite = _lastWrite.then((_) => writeJsonFile(file, json)).catchError((_) {});
    _changes.add(null);
  }

  String _nextUploadId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastUploadNumber = now > _lastUploadNumber ? now : _lastUploadNumber + 1;
    return 'UP_${_userId}_$_lastUploadNumber';
  }
}
