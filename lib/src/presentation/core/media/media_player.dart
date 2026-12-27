import 'dart:async';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import 'web_media.dart';

typedef OpenPlayer = Future<MediaPlayer> Function(String path, {required bool isAudio});

/// 원본과 답변을 재생한다. 위치는 밀리초로 다룬다.
abstract class MediaPlayer extends ChangeNotifier {
  int get positionMs;

  int get durationMs;

  bool get isPlaying;

  /// 회전값을 반영한 가로 / 세로
  double get aspectRatio;

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(int positionMs);

  Future<void> setRate(double rate);

  Future<void> setMuted({required bool isMuted});

  Widget buildView();

  Future<void> close();
}

Future<MediaPlayer> openMediaPlayer(String path, {required bool isAudio}) async {
  if (isAudio) {
    final player = AudioPlayer();
    await (kIsWeb ? player.setUrl('${await createWebMediaUrl(path)}') : player.setFilePath(path));
    return _AudioMediaPlayer(player);
  }
  // 원본 재생과 답변 녹화가 서로 끊지 않게 한다.
  final options = VideoPlayerOptions(mixWithOthers: true);
  final controller = kIsWeb
      ? VideoPlayerController.networkUrl(await createWebMediaUrl(path), videoPlayerOptions: options)
      : VideoPlayerController.file(File(path), videoPlayerOptions: options);
  try {
    await controller.initialize();
  } on Object {
    await controller.dispose();
    rethrow;
  }
  return _VideoMediaPlayer(controller);
}

class _VideoMediaPlayer extends MediaPlayer {
  final VideoPlayerController _controller;
  int? _seekingMs;

  _VideoMediaPlayer(this._controller) {
    _controller.addListener(notifyListeners);
  }

  @override
  int get positionMs => _seekingMs ?? _controller.value.position.inMilliseconds;

  @override
  int get durationMs => _controller.value.duration.inMilliseconds;

  @override
  bool get isPlaying => _controller.value.isPlaying;

  @override
  double get aspectRatio {
    final value = _controller.value;
    if (value.size.isEmpty) return 16 / 9;
    final ratio = value.size.width / value.size.height;
    return value.rotationCorrection % 180 == 0 ? ratio : 1 / ratio;
  }

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  /// 손잡이를 끄는 동안 요청이 몰리면 마지막 위치로만 옮긴다.
  @override
  Future<void> seekTo(int positionMs) async {
    final isSeeking = _seekingMs != null;
    _seekingMs = positionMs;
    notifyListeners();
    if (isSeeking) return;
    int target;
    do {
      target = _seekingMs!;
      await _controller.seekTo(Duration(milliseconds: target));
    } while (target != _seekingMs);
    _seekingMs = null;
  }

  @override
  Future<void> setRate(double rate) => _controller.setPlaybackSpeed(rate);

  @override
  Future<void> setMuted({required bool isMuted}) => _controller.setVolume(isMuted ? 0 : 1);

  @override
  Widget buildView() => VideoPlayer(_controller);

  @override
  Future<void> close() async {
    _controller.removeListener(notifyListeners);
    await _controller.dispose();
    dispose();
  }
}

class _AudioMediaPlayer extends MediaPlayer {
  final AudioPlayer _player;
  late final List<StreamSubscription<Object?>> _subscriptions;

  _AudioMediaPlayer(this._player) {
    _subscriptions = [
      _player.positionStream.listen((_) => notifyListeners()),
      _player.playerStateStream.listen((_) => notifyListeners()),
    ];
  }

  @override
  int get positionMs => _player.position.inMilliseconds;

  @override
  int get durationMs => _player.duration?.inMilliseconds ?? 0;

  @override
  bool get isPlaying => _player.playing && _player.processingState != ProcessingState.completed;

  @override
  double get aspectRatio => 16 / 9;

  /// 재생이 끝날 때가 아니라 시작하면 돌아온다.
  @override
  Future<void> play() async => unawaited(_player.play());

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seekTo(int positionMs) => _player.seek(Duration(milliseconds: positionMs));

  @override
  Future<void> setRate(double rate) => _player.setSpeed(rate);

  @override
  Future<void> setMuted({required bool isMuted}) => _player.setVolume(isMuted ? 0 : 1);

  @override
  Widget buildView() => const SizedBox.shrink();

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player.dispose();
    dispose();
  }
}

/// 재생기 자리 하나. 새로 열면 앞의 것을 정리해 재생기가 쌓이지 않게 한다.
class PlayerSlot extends ChangeNotifier {
  final OpenPlayer _openPlayer;
  MediaPlayer? _player;
  bool _hasError = false;
  String? _path;
  int _ticket = 0;

  PlayerSlot(this._openPlayer);

  MediaPlayer? get player => _player;

  bool get hasError => _hasError;

  /// 여는 사이 다른 파일로 바뀌면 null
  Future<MediaPlayer?> open(String path, {bool isAudio = false}) async {
    if (_path == path && _player != null) return _player;
    await close();
    final ticket = ++_ticket;
    _path = path;
    MediaPlayer? opened;
    try {
      opened = await _openPlayer(path, isAudio: isAudio);
    } on Exception {
      opened = null;
    }
    if (ticket != _ticket) {
      await opened?.close();
      return null;
    }
    _player = opened;
    _hasError = opened == null;
    notifyListeners();
    return opened;
  }

  Future<void> close() async {
    _ticket++;
    final closing = _player;
    _player = null;
    _path = null;
    _hasError = false;
    if (closing == null) return;
    notifyListeners();
    // 화면이 재생기를 놓은 다음 정리한다.
    await Future<void>.delayed(Duration.zero);
    await closing.close();
  }

  @override
  void notifyListeners() {
    if (hasListeners) super.notifyListeners();
  }
}
