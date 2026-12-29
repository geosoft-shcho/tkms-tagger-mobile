import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../domain/entities/annotation.dart';
import 'microphone.dart';
import 'web_media.dart';

/// [microphoneLost]는 고른 마이크가 빠진 것이다.
enum RecordFailure { denied, startFailed, microphoneLost }

class RecordException implements Exception {
  final RecordFailure failure;

  const RecordException(this.failure);
}

/// 답변을 영상으로 찍을 카메라
enum CameraFacing { front, back }

/// [Microphone]은 음성만 녹음할 때 쓴다. null이면 기기가 정한다. 영상은 카메라 플러그인이 마이크를 고르지 못한다.
typedef CreateRecorder = AnswerRecorder Function(RecordMode mode, CameraFacing facing, Microphone? microphone);

/// 답변 녹화. 실패하면 [RecordException]을 던진다.
abstract class AnswerRecorder {
  /// 권한을 확인하고 바로 녹화할 수 있게 준비한다.
  Future<void> prepare();

  Future<void> start();

  /// 같은 파일에 이어 녹화할 수 있게 멈춘다.
  Future<void> pause();

  Future<void> resume();

  /// 임시 파일 경로
  Future<String> stop();

  /// 소리 크기(0~1). 음성만 녹음할 때 파형을 그린다.
  Stream<double> get levels;

  /// 카메라 화면. 음성만 녹음하면 null
  Widget? buildPreview();

  Future<void> close();
}

AnswerRecorder createAnswerRecorder(RecordMode mode, CameraFacing facing, Microphone? microphone) =>
    mode == RecordMode.audio ? _AudioAnswerRecorder(microphone) : _CameraAnswerRecorder(facing);

class _CameraAnswerRecorder implements AnswerRecorder {
  static const Set<String> _DENIED_CODES = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
    'AudioAccessDenied',
    'AudioAccessDeniedWithoutPrompt',
    'AudioAccessRestricted',
  };

  final CameraFacing _facing;
  final Stopwatch _stopwatch = Stopwatch();
  CameraController? _controller;
  bool _isClosed = false;

  _CameraAnswerRecorder(this._facing);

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
      final direction = _facing == CameraFacing.front ? CameraLensDirection.front : CameraLensDirection.back;
      final chosen = cameras.where((c) => c.lensDirection == direction).firstOrNull;
      final controller = CameraController(chosen ?? cameras.first, ResolutionPreset.medium);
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
      _stopwatch
        ..reset()
        ..start();
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _controller!.pauseVideoRecording();
      _stopwatch.stop();
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<void> resume() async {
    try {
      await _controller!.resumeVideoRecording();
      _stopwatch.start();
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<String> stop() async {
    try {
      final recording = await _controller!.stopVideoRecording();
      if (!kIsWeb) return recording.path;
      final extension = (recording.mimeType ?? '').contains('mp4') ? 'mp4' : 'webm';
      return await saveWebRecording(recording, extension: extension, duration: _stopwatch.elapsed);
    } on CameraException {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Widget? buildPreview() {
    final controller = _controller;
    if (controller == null) return null;
    return kIsWeb ? _WebCameraPreview(controller) : CameraPreview(controller);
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

/// 화면 배치가 바뀌어 다시 붙으면 브라우저가 카메라 화면을 멈추므로 다시 재생한다.
class _WebCameraPreview extends StatefulWidget {
  final CameraController controller;

  const _WebCameraPreview(this.controller);

  @override
  State<_WebCameraPreview> createState() => _WebCameraPreviewState();
}

class _WebCameraPreviewState extends State<_WebCameraPreview> {
  /// 화면이 실제로 붙은 뒤에 멈추므로 그보다 늦게 재생한다.
  static const Duration _ATTACH_DELAY = Duration(milliseconds: 300);

  @override
  void initState() {
    super.initState();
    unawaited(_replay());
  }

  Future<void> _replay() async {
    await Future<void>.delayed(_ATTACH_DELAY);
    if (!mounted) return;
    try {
      await widget.controller.pausePreview();
      await widget.controller.resumePreview();
    } on CameraException {
      // 그사이 카메라를 닫았으면 할 일이 없다.
    }
  }

  @override
  Widget build(BuildContext context) => CameraPreview(widget.controller);
}

class _AudioAnswerRecorder implements AnswerRecorder {
  static const Duration _LEVEL_INTERVAL = Duration(milliseconds: 100);
  static const double _SILENCE_DECIBELS = -50;

  final Microphone? _microphone;
  final AudioRecorder _recorder = AudioRecorder();

  _AudioAnswerRecorder(this._microphone);

  /// STT에 바로 쓸 수 있는 형식. 블루투스 통화 연결은 마이크를 직접 골랐을 때만 켠다.
  RecordConfig get _config {
    final microphone = _microphone;
    return RecordConfig(
      encoder: AudioEncoder.wav,
      sampleRate: 16000,
      numChannels: 1,
      device: microphone == null ? null : InputDevice(id: microphone.id, label: microphone.name),
      androidConfig: AndroidRecordConfig(manageBluetooth: microphone != null),
    );
  }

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
    // 웹은 경로를 쓰지 않고 멈출 때 주소를 돌려준다.
    final folder = kIsWeb ? '' : (await getTemporaryDirectory()).path;
    final path = '$folder/answer_${DateTime.now().millisecondsSinceEpoch}.wav';
    try {
      await _recorder.start(_config, path: path);
    } on Exception {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _recorder.pause();
    } on Exception {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<void> resume() async {
    try {
      await _recorder.resume();
    } on Exception {
      throw const RecordException(RecordFailure.startFailed);
    }
  }

  @override
  Future<String> stop() async {
    final path = await _recorder.stop();
    if (kIsWeb && path != null) return saveWebRecording(XFile(path), extension: 'wav', duration: Duration.zero);
    if (path == null || !File(path).existsSync()) throw const RecordException(RecordFailure.startFailed);
    return path;
  }

  @override
  Widget? buildPreview() => null;

  @override
  Future<void> close() => _recorder.dispose();
}
