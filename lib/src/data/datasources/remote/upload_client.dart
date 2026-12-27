import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:background_downloader/background_downloader.dart';
import 'package:background_downloader/tus.dart';
import 'package:http/http.dart' as http;

/// 파일을 실제로 올리는 일. 결과는 [start]에 넘긴 함수로 알린다.
abstract class UploadClient {
  static const int MAX_CONCURRENT_COUNT = 2;

  Future<void> start({
    required void Function(TaskStatusUpdate update) onStatus,
    required void Function(TaskProgressUpdate update) onProgress,
  });

  Future<Set<String>> fetchActiveIds();

  Future<void> enqueue(TusUploadTask task);

  Future<void> cancel(List<String> taskIds);
}

/// 운영체제에 맡겨 앱이 닫혀 있어도 이어서 올린다.
class BackgroundUploadClient implements UploadClient {
  @override
  Future<void> start({
    required void Function(TaskStatusUpdate update) onStatus,
    required void Function(TaskProgressUpdate update) onProgress,
  }) async {
    await registerTusLogicalTaskHandler();
    FileDownloader().registerCallbacks(taskStatusCallback: onStatus, taskProgressCallback: onProgress);
    await FileDownloader().configure(
      globalConfig: (Config.holdingQueue, (UploadClient.MAX_CONCURRENT_COUNT, null, null)),
    );
    await FileDownloader().start();
  }

  @override
  Future<Set<String>> fetchActiveIds() async => (await FileDownloader().allTaskIds()).toSet();

  @override
  Future<void> enqueue(TusUploadTask task) => FileDownloader().enqueue(task);

  @override
  Future<void> cancel(List<String> taskIds) => FileDownloader().cancelTasksWithIds(taskIds);
}

/// 웹 개발용. 백그라운드 전송 패키지가 웹을 지원하지 않아 탭이 열려 있는 동안만 올린다.
class WebUploadClient implements UploadClient {
  static const int MAX_FAILURE_COUNT = 5;
  static const int CHUNK_SIZE = 2 * 1024 * 1024;
  static const Map<String, String> _TUS_HEADERS = {'Tus-Resumable': '1.0.0'};
  static const int _BYTES_PER_MEGABYTE = 1000 * 1000;

  final Directory _root;
  final http.Client _client;
  final Duration _retryDelay;
  final List<TusUploadTask> _waiting = [];
  final Map<String, TusUploadTask> _runningById = {};
  late final void Function(TaskStatusUpdate update) _onStatus;
  late final void Function(TaskProgressUpdate update) _onProgress;

  WebUploadClient(this._root, {http.Client? client, this._retryDelay = const Duration(seconds: 1)})
      : _client = client ?? http.Client();

  @override
  Future<void> start({
    required void Function(TaskStatusUpdate update) onStatus,
    required void Function(TaskProgressUpdate update) onProgress,
  }) async {
    _onStatus = onStatus;
    _onProgress = onProgress;
  }

  @override
  Future<Set<String>> fetchActiveIds() async =>
      {for (final task in _waiting) task.taskId, ..._runningById.keys};

  @override
  Future<void> enqueue(TusUploadTask task) async {
    final index = _waiting.indexWhere((other) => other.priority > task.priority);
    _waiting.insert(index < 0 ? _waiting.length : index, task);
    _startNext();
  }

  @override
  Future<void> cancel(List<String> taskIds) async {
    _waiting.removeWhere((task) => taskIds.contains(task.taskId));
    taskIds.forEach(_runningById.remove);
    _startNext();
  }

  void _startNext() {
    while (_runningById.length < UploadClient.MAX_CONCURRENT_COUNT && _waiting.isNotEmpty) {
      final task = _waiting.removeAt(0);
      _runningById[task.taskId] = task;
      unawaited(_run(task));
    }
  }

  bool _isRunning(TusUploadTask task) => identical(_runningById[task.taskId], task);

  Future<void> _run(TusUploadTask task) async {
    _onStatus(TaskStatusUpdate(task, TaskStatus.running));
    TaskStatusUpdate result;
    try {
      await _upload(task);
      result = TaskStatusUpdate(task, TaskStatus.complete);
    } on TaskException catch (error) {
      result = TaskStatusUpdate(task, TaskStatus.failed, error);
    } on Exception catch (error) {
      result = TaskStatusUpdate(task, TaskStatus.failed, TaskException('$error'));
    }
    if (!_isRunning(task)) return;
    _runningById.remove(task.taskId);
    _onStatus(result);
    _startNext();
  }

  /// 끊기면 서버가 받은 곳을 물어 그 뒤부터 다시 보낸다.
  Future<void> _upload(TusUploadTask task) async {
    final bytes = await File('${_root.path}/${task.directory}/${task.filename}').readAsBytes();
    Uri? location;
    var failureCount = 0;
    while (_isRunning(task)) {
      try {
        location ??= await _create(task, bytes.length);
        var offset = await _fetchOffset(task, location);
        while (offset < bytes.length && _isRunning(task)) {
          offset = await _sendChunk(task, location, bytes, offset);
          failureCount = 0;
        }
        return;
      } on http.ClientException {
        if (++failureCount > MAX_FAILURE_COUNT) rethrow;
      } on TaskHttpException catch (error) {
        final canRetry = error.httpResponseCode >= 500 || {409, 423}.contains(error.httpResponseCode);
        if (!canRetry || ++failureCount > MAX_FAILURE_COUNT) rethrow;
      }
      await Future<void>.delayed(_retryDelay * failureCount);
    }
  }

  Future<Uri> _create(TusUploadTask task, int length) async {
    final metadata = (task.protocolData['uploadMetadata'] as Map? ?? const {}).cast<String, String>();
    final url = Uri.parse(task.url);
    final response = await _client.post(url, headers: {
      ...task.headers,
      ..._TUS_HEADERS,
      'Upload-Length': '$length',
      'Upload-Metadata': [
        for (final MapEntry(:key, :value) in metadata.entries) '$key ${base64Encode(utf8.encode(value))}',
      ].join(','),
    });
    _check(response, 201);
    return url.resolve(response.headers['location']!);
  }

  Future<int> _fetchOffset(TusUploadTask task, Uri location) async {
    final response = await _client.head(location, headers: {...task.headers, ..._TUS_HEADERS});
    _check(response, 200);
    return int.parse(response.headers['upload-offset']!);
  }

  Future<int> _sendChunk(TusUploadTask task, Uri location, Uint8List bytes, int offset) async {
    final stopwatch = Stopwatch()..start();
    final chunk = Uint8List.sublistView(bytes, offset, min(offset + CHUNK_SIZE, bytes.length));
    final response = await _client.patch(
      location,
      headers: {
        ...task.headers,
        ..._TUS_HEADERS,
        'Upload-Offset': '$offset',
        'Content-Type': 'application/offset+octet-stream',
      },
      body: chunk,
    );
    _check(response, 204);
    final nextOffset = int.parse(response.headers['upload-offset']!);
    if (_isRunning(task)) {
      final seconds = max(stopwatch.elapsedMilliseconds, 1) / Duration.millisecondsPerSecond;
      final speed = (nextOffset - offset) / _BYTES_PER_MEGABYTE / seconds;
      _onProgress(TaskProgressUpdate(task, nextOffset / bytes.length, bytes.length, speed));
    }
    return nextOffset;
  }

  void _check(http.Response response, int expectedCode) {
    if (response.statusCode != expectedCode) throw TaskHttpException('전송 실패', response.statusCode);
  }
}
