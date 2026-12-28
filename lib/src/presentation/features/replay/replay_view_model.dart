import 'dart:async';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/interview.dart';
import '../../../domain/entities/net_condition.dart';
import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/entities/sync_event.dart';
import '../../../domain/use_cases/auth_use_cases.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../core/media/media_player.dart';
import '../../core/media/waveform_loader.dart';
import '../../core/net_condition_texts.dart';
import '../../core/step_view_model.dart';
import '../../navigation/app_coordinator.dart';

class ReplayViewModel extends StepViewModel {
  /// 원본이 답변과 이만큼 어긋나면 맞춘다.
  static const int MAX_DRIFT_MS = 200;
  static const Duration MIN_CORRECTION_INTERVAL = Duration(seconds: 1);

  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final AuthUseCases _authUseCases;

  /// 펼친 답변 하나의 원본과 녹화만 연다.
  final PlayerSlot sourceSlot;
  final PlayerSlot answerSlot;

  String? _interviewId;
  String? _openId;
  bool _isAllClosed = false;
  String? _loadedKey;
  List<double> _waveform = const [];
  List<Roi> _visibleRois = const [];
  MediaPlayer? _answerPlayer;
  SyncEvent? _appliedEvent;
  bool _isCorrecting = false;
  final Stopwatch _sinceCorrection = Stopwatch();

  ReplayViewModel(
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    this._authUseCases,
    AppCoordinator coordinator,
    OpenPlayer openPlayer,
  )   : sourceSlot = PlayerSlot(openPlayer),
        answerSlot = PlayerSlot(openPlayer),
        super(coordinator, AppStep.replay, [
          _interviewUseCases,
          _transferUseCases,
          _networkUseCases,
          _authUseCases,
        ]) {
    answerSlot.addListener(_watchAnswer);
  }

  Interview? get interview => _interviewUseCases.openInterview;

  /// 펼친 답변. 처음에는 첫 답변이다.
  Annotation? get opened {
    if (_isAllClosed) return null;
    final annotations = interview?.annotations ?? const <Annotation>[];
    return annotations.where((a) => a.id == _openId).firstOrNull ?? annotations.firstOrNull;
  }

  SourceFile? get openedFile {
    final annotation = opened;
    if (annotation == null) return null;
    return interview!.files.firstWhere((f) => f.annotations.any((a) => a.id == annotation.id));
  }

  String pathOf(SourceFile file) => _interviewUseCases.sourcePath(file);

  List<double> get waveform => _waveform;

  /// 지금 재생 위치까지 그린 부위
  List<Roi> get visibleRois => _visibleRois;

  bool get isBlocked => _networkUseCases.condition.isBlocked;

  bool get isExpired => _authUseCases.isExpired;

  double get sendProgress => _transferUseCases.sendProgressOf(interview!);

  String get savedNotice =>
      NetConditionTexts.savedNoticeOf(_networkUseCases.condition, _transferUseCases.pendingCount);

  bool get isNormal => _networkUseCases.condition == NetCondition.normal;

  int get byteCount => _transferUseCases.uploadsOf(interview!).fold(0, (sum, u) => sum + u.size);

  String get manifest => _transferUseCases.encodeManifest(interview!);

  String get sendLabel => switch (interview!.status) {
        InterviewStatus.queued => '전송 상태 보기',
        _ when isBlocked => '전송 예약하기',
        InterviewStatus.failed => '다시 보내기',
        InterviewStatus.sent => '수정본 다시 보내기',
        _ => 'TKMS로 보내기',
      };

  @override
  void notifyListeners() {
    if (isActive) _syncPlayers();
    super.notifyListeners();
  }

  @override
  void didEnter() {
    final requestedId = coordinator.takeOpenedAnnotationId();
    if (_interviewId != interview?.id) _openId = null;
    _interviewId = interview?.id;
    _openId = requestedId ?? _openId;
    _isAllClosed = false;
  }

  @override
  void didLeave() {
    _loadedKey = null;
    _closePlayers();
  }

  @override
  void didBackground() {
    unawaited(sourceSlot.player?.pause());
    unawaited(answerSlot.player?.pause());
  }

  void didTapAnswer(String annotationId) {
    _isAllClosed = opened?.id == annotationId;
    _openId = annotationId;
    notifyListeners();
  }

  void didTapRedo(String annotationId) => coordinator.goToRedo(annotationId);

  Future<void> didTapDelete(String annotationId) => _interviewUseCases.deleteAnswer(annotationId);

  Future<void> didEditTranscript(String annotationId, String text) =>
      _interviewUseCases.editTranscript(annotationId, text);

  void didTapRecordFile(String fileId) {
    _interviewUseCases.selectFile(fileId);
    coordinator.go(AppStep.studio);
  }

  void didTapGoToStudio() => coordinator.go(AppStep.studio);

  void didTapRelogin() => coordinator.goToLogin(returnStep: AppStep.replay);

  Future<void> didTapSend() async {
    await answerSlot.player?.pause();
    await _transferUseCases.send(interview!.id);
  }

  void didTapNextFile() {
    _interviewUseCases.closeInterview();
    coordinator.go(AppStep.home);
  }

  // 함께 재생. 답변이 기준이고 원본이 따라간다.

  Future<void> didTapPlay() async {
    final player = answerSlot.player;
    if (player == null) return;
    if (player.isPlaying) return player.pause();
    if (player.positionMs >= player.durationMs - MAX_DRIFT_MS) await player.seekTo(0);
    _appliedEvent = null;
    await player.play();
  }

  void _syncPlayers() {
    final annotation = opened, file = openedFile;
    final key = annotation == null ? null : '${annotation.mediaFileName}-${file!.id}-${file.isDownloaded}-$_interviewId';
    if (key == _loadedKey) return;
    _loadedKey = key;
    _closePlayers();
    if (annotation == null) return;
    _visibleRois = _roisAt(annotation, SyncEvent.activeAt(annotation.syncEvents, 0));
    unawaited(_openPlayers(annotation, file!, key!));
  }

  void _closePlayers() {
    _waveform = const [];
    _appliedEvent = null;
    unawaited(sourceSlot.close());
    unawaited(answerSlot.close());
  }

  Future<void> _openPlayers(Annotation annotation, SourceFile file, String key) async {
    final answerPath = _interviewUseCases.answerPath(annotation);
    final isAudio = annotation.mode == RecordMode.audio;
    if (file.type == MediaType.video && file.isDownloaded) {
      final source = await sourceSlot.open(pathOf(file));
      await source?.setMuted(isMuted: true);
      await source?.seekTo(annotation.startMs);
    }
    if (_loadedKey != key) return;
    await answerSlot.open(answerPath, isAudio: isAudio);
    if (!isAudio) return;
    final waveform = await loadWaveform(answerPath);
    if (_loadedKey != key) return;
    _waveform = waveform;
    notifyListeners();
  }

  void _watchAnswer() {
    _answerPlayer?.removeListener(_handleAnswerTick);
    _answerPlayer = answerSlot.player?..addListener(_handleAnswerTick);
    notifyListeners();
  }

  void _handleAnswerTick() {
    final annotation = opened, answer = _answerPlayer;
    if (annotation == null || answer == null) return;
    final event = SyncEvent.activeAt(annotation.syncEvents, answer.positionMs);
    final rois = _roisAt(annotation, event);
    if (rois.length != _visibleRois.length) {
      _visibleRois = rois;
      notifyListeners();
    }
    unawaited(_followAnswer(annotation, answer, event));
  }

  /// 녹화할 때의 원본 조작을 그대로 되풀이한다.
  Future<void> _followAnswer(Annotation annotation, MediaPlayer answer, SyncEvent? event) async {
    final source = sourceSlot.player;
    if (source == null || _isCorrecting) return;
    _isCorrecting = true;
    try {
      final hasEventChanged = !identical(event, _appliedEvent);
      _appliedEvent = event;
      if (hasEventChanged && event != null) await source.setRate(event.rate);
      final expectedMs = SyncEvent.sourcePositionAt(
        annotation.syncEvents,
        answer.positionMs,
        fallbackMs: annotation.startMs,
      ).clamp(0, source.durationMs);
      final hasDrifted = (source.positionMs - expectedMs).abs() > MAX_DRIFT_MS;
      final canCorrect =
          hasEventChanged || !_sinceCorrection.isRunning || _sinceCorrection.elapsed > MIN_CORRECTION_INTERVAL;
      if (hasDrifted && canCorrect) {
        _sinceCorrection
          ..reset()
          ..start();
        await source.seekTo(expectedMs);
      }
      final shouldPlay = answer.isPlaying && (event?.isPlaying ?? false) && expectedMs < source.durationMs;
      if (shouldPlay && !source.isPlaying) await source.play();
      if (!shouldPlay && source.isPlaying) await source.pause();
    } finally {
      _isCorrecting = false;
    }
  }

  static List<Roi> _roisAt(Annotation annotation, SyncEvent? event) =>
      event == null ? annotation.rois : annotation.rois.take(event.roiCount).toList();

  @override
  void dispose() {
    answerSlot.removeListener(_watchAnswer);
    _answerPlayer?.removeListener(_handleAnswerTick);
    super.dispose();
    sourceSlot.dispose();
    answerSlot.dispose();
  }
}
