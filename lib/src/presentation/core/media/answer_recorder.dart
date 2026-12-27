import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../domain/entities/annotation.dart';

enum RecordFailure { denied, startFailed }

class RecordException implements Exception {
  final RecordFailure failure;

  const RecordException(this.failure);
}

typedef CreateRecorder = AnswerRecorder Function(RecordMode mode);

/// 답변 녹화. 실패하면 [RecordException]을 던진다.
abstract class AnswerRecorder {
  /// 권한을 확인하고 바로 녹화할 수 있게 준비한다.
  Future<void> prepare();

  Future<void> start();

  /// 임시 파일 경로
  Future<String> stop();

  /// 소리 크기(0~1). 음성만 녹음할 때 파형을 그린다.
  Stream<double> get levels;

  /// 카메라 화면. 음성만 녹음하면 null
  Widget? buildPreview();

  Future<void> close();
}

AnswerRecorder createAnswerRecorder(RecordMode mode) =>
    mode == RecordMode.audio ? _AudioAnswerRecorder() : _CameraAnswerRecorder();

class _CameraAnswerRecorder implements AnswerRecorder {
  static const Set<String> _DENIED_CODES = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
    'AudioAccessDenied',
    'AudioAccessDeniedWithoutPrompt',
    'AudioAccessRestricted',
  };

  CameraController? _controller;
  bool _isClosed = false;

  @override
  Stream<double> get levels => const Stream.empty();

  /// 기기의 카메라는 하나라 여닫기가 겹치면 플러그인이 실패한다. 앞의 일이 끝난 뒤 차례로 한다.
  static Future<void> _lastTask = Future.value();

  static Future<void> _runInOrder(Future<void> Function() task) {
    final result = _lastTask.then((_) => task());
    _lastTask = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> prepare() => _runInOrder(_open);

  Future<void> _open() async {
    if (_controller != null || _isClosed) return;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw const RecordException(RecordFailure.startFailed);
      final front = cameras.where((c) => c.lensDirection == CameraLensDirection.front).firstOrNull;
      final controller = CameraController(front ?? cameras.first, ResolutionPreset.medium);
      try {
        await controller.initialize();
      } on CameraException {
        await controller.dispose();
        rethrow;
      }
      if (_isClosed) {
        await controller.dispose();
        return;
      }
      _controller = controller;
    } on CameraException catch (error) {
      throw RecordException(
        _DENIED_CODES.contains(error.code) ? RecordFailure.denied : RecordFailure.startFailed,
      );
    }
  }

  @override
  Future<void> start() async {
    try {
      await _controller!.startVideoRecording();
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<String> stop() async {
    try {
      return (await _controller!.stopVideoRecording()).path;
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Widget? buildPreview() {
    final controller = _controller;
    return controller == null ? null : CameraPreview(controller);
  }

  @override
  Future<void> close() {
    _isClosed = true;
    return _runInOrder(() async {
      final controller = _controller;
      _controller = null;
      await controller?.dispose();
    });
  }
}

class _AudioAnswerRecorder implements AnswerRecorder {
  static const Duration _LEVEL_INTERVAL = Duration(milliseconds: 100);
  static const double _SILENCE_DECIBELS = -50;

  /// STT에 바로 쓸 수 있는 형식
  static const RecordConfig _CONFIG = RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1);

  final AudioRecorder _recorder = AudioRecorder();

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(_LEVEL_INTERVAL)
      .map((amplitude) => (1 - amplitude.current / _SILENCE_DECIBELS).clamp(0.0, 1.0));

  @override
  Future<void> prepare() async {
    if (!await _recorder.hasPermission()) throw const RecordException(RecordFailure.denied);
  }

  @override
  Future<void> start() async {
    final folder = await getTemporaryDirectory();
    final path = '${folder.path}/answer_${DateTime.now().millisecondsSinceEpoch}.wav';
    try {
      await _recorder.start(_CONFIG, path: path);
    } on Exception {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<String> stop() async {
    final path = await _recorder.stop();
    if (path == null || !File(path).existsSync()) throw const RecordException(RecordFailure.startFailed);
    return path;
  }

  @override
  Widget? buildPreview() => null;

  @override
  Future<void> close() => _recorder.dispose();
}
