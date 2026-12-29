import 'dart:async';
import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';

import '../../../domain/entities/annotation.dart';
import '../../../domain/entities/interview.dart';
import '../../../domain/entities/record_phase.dart';
import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/entities/sync_event.dart';
import '../../../domain/entities/time_range.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../core/media/answer_recorder.dart';
import '../../core/media/media_player.dart';
import '../../core/media/microphone.dart';
import '../../core/net_condition_texts.dart';
import '../../core/step_view_model.dart';
import '../../navigation/app_coordinator.dart';

/// 파일 조작 아래에 여는 상세 도구. 동시에 하나만 연다.
enum StudioPanel { range, roi }

/// 녹화하기 전에 질문에 맞춰 둔 것. 다른 질문이나 파일을 보고 와도 남긴다.
typedef _Draft = ({List<Roi> rois, TimeRange? range, int page});

class StudioViewModel extends StepViewModel {
  static const List<double> RATES = [0.5, 1, 1.5, 2];
  static const int NUDGE_MS = 100;
  static const int PIP_CORNER_COUNT = 3;
  static const Duration ELAPSED_INTERVAL = Duration(milliseconds: 200);

  final InterviewUseCases _interviewUseCases;
  final TransferUseCases _transferUseCases;
  final NetworkUseCases _networkUseCases;
  final CreateRecorder _createRecorder;
  final ListMicrophones _listMicrophones;

  /// 원본 재생기. 지금 파일 하나만 연다.
  final PlayerSlot slot;

  /// 녹화한 시간(밀리초). 화면 전체를 다시 그리지 않도록 따로 알린다.
  final ValueNotifier<int> elapsedMs = ValueNotifier(0);

  /// 녹음 중인 소리 크기
  final ValueNotifier<List<double>> levels = ValueNotifier(const []);

  RecordPhase _phase = RecordPhase.idle;
  RecordMode _mode = RecordMode.videoAudio;
  CameraFacing _facing = CameraFacing.back;
  List<Microphone> _microphones = const [];

  /// 음성만 녹음할 마이크. null이면 기기가 정한다.
  Microphone? _microphone;
  String? _lostMicrophoneName;
  AnswerRecorder? _recorder;
  bool _isRecorderReady = false;

  /// 권한 창이 뜨면 앱이 잠시 가려진다. 그동안은 카메라를 닫거나 다시 열지 않는다.
  bool _isPreparing = false;

  /// 거부한 뒤에는 `녹화 시작`을 누를 때만 권한을 다시 묻는다.
  bool _isDenied = false;
  bool _isInterrupted = false;
  bool _isCopyFailed = false;
  bool _isZoomed = false;

  /// 멈출 때 원본이 재생 중이었으면 이어서 녹화할 때 다시 재생한다.
  bool _shouldResumeSource = false;

  String? _loadedInterviewId;
  String? _loadedFileKey;
  int _questionIndex = 0;
  String? _interviewee;
  TimeRange? _range;
  List<Roi> _rois = const [];
  int _page = 1;
  int _pageCount = 1;
  int _pendingStartMs = 0;

  /// 처음 구간을 그대로 쓰면 기억하지 않는다.
  bool _isRangeEdited = false;
  final Map<(String fileId, String question), _Draft> _draftsByQuestion = {};

  /// 다시 녹화로 바꿀 답변
  String? _redoAnnotationId;
  String? _savedAnnotationId;

  /// 확인 화면에서 왔으면 저장한 뒤 그 답변을 펼쳐 보여준다.
  bool _isRedoFromReplay = false;

  StudioPanel? _panel;
  RoiShape _tool = RoiShape.rect;
  bool _isLooping = false;
  double _rate = 1;
  int _pipCorner = 0;

  final Stopwatch _stopwatch = Stopwatch();
  final List<SyncEvent> _syncEvents = [];
  Timer? _elapsedTimer;
  StreamSubscription<double>? _levelSubscription;
  MediaPlayer? _watchedPlayer;
  int _lastPositionMs = 0;

  StudioViewModel(
    this._interviewUseCases,
    this._transferUseCases,
    this._networkUseCases,
    AppCoordinator coordinator,
    OpenPlayer openPlayer,
    this._createRecorder,
    this._listMicrophones,
  )   : slot = PlayerSlot(openPlayer),
        super(coordinator, AppStep.studio, [_interviewUseCases, _transferUseCases, _networkUseCases]) {
    slot.addListener(_watchPlayer);
  }

  // 화면이 읽는 값

  Interview? get interview => _interviewUseCases.openInterview;

  /// 파일 없이 만든 인터뷰면 false. 이때는 파일을 추가하라고만 안내하고 카메라를 열지 않는다.
  bool get hasFile => _interviewUseCases.currentFile != null;

  /// 파일이 없을 때 준비해 둔 질문
  List<ExpectedQuestion> get draftQuestions =>
      [for (final q in interview!.draftQuestions) if (q.text.trim().isNotEmpty) q];

  SourceFile get file => _interviewUseCases.currentFile!;

  int get fileIndex => _interviewUseCases.currentFileIndex;

  int get fileCount => interview!.files.length;

  String get filePath => _interviewUseCases.sourcePath(file);

  List<ExpectedQuestion> get questions => file.askedQuestions;

  int get questionIndex => _questionIndex.clamp(0, questions.length - 1);

  String get question => questions[questionIndex].text;

  String get caroOrder => questions[questionIndex].caroOrder;

  bool get isQuestionAnswered => file.isAnswered(question);

  List<String> get interviewees => interview!.info.interviewees;

  bool get hasMultipleInterviewees => interviewees.length > 1;

  /// 지금 녹화할 답변자. 고르지 않았으면 첫 번째 사람
  String get interviewee => interviewees.contains(_interviewee) ? _interviewee! : interviewees.firstOrNull ?? '';

  bool hasAnswered(String name) => file.findAnswer(question, name) != null;

  /// 이 질문에 아직 답하지 않은 다음 답변자
  String? get nextInterviewee => interviewees.where((name) => !hasAnswered(name)).firstOrNull;

  /// 최근 답변자 가운데 아직 고르지 않은 사람
  List<String> get intervieweeSuggestions =>
      [for (final name in _interviewUseCases.recentInterviewees) if (!interviewees.contains(name)) name];

  RecordPhase get phase => _phase;

  bool get isRecording => _phase.isBusy;

  bool get isPaused => _phase == RecordPhase.paused;

  bool get isDone => _phase == RecordPhase.done;

  bool get isInterrupted => _isInterrupted;

  bool get isCopyFailed => _isCopyFailed;

  RecordMode get mode => _mode;

  CameraFacing get facing => _facing;

  List<Microphone> get microphones => _microphones;

  Microphone? get microphone => _microphone;

  /// 골랐는데 빠진 마이크. 다시 고르거나 창을 닫을 때까지 알린다.
  String? get lostMicrophoneName => _lostMicrophoneName;

  Widget? buildCameraPreview() => _isRecorderReady ? _recorder?.buildPreview() : null;

  TimeRange? get range => _range;

  List<Roi> get rois => _rois;

  int get page => _page;

  int get pageCount => _pageCount;

  StudioPanel? get panel => _panel;

  bool get isDrawing => _panel == StudioPanel.roi;

  bool get isZoomed => _isZoomed;

  RoiShape get tool => _tool;

  bool get isLooping => _isLooping;

  double get rate => _rate;

  int get pipCorner => _pipCorner;

  String get savedNotice =>
      NetConditionTexts.savedNoticeOf(_networkUseCases.condition, _transferUseCases.pendingCount);

  /// 질문이 남은 다음 파일. 지금 파일 뒤부터 찾고 없으면 앞에서 찾는다.
  int? get nextFileIndex {
    final files = interview!.files;
    for (var offset = 1; offset < files.length; offset++) {
      final index = (fileIndex + offset) % files.length;
      if (files[index].remainingQuestionCount > 0) return index;
    }
    return null;
  }

  // 화면을 오갈 때

  /// 인터뷰 메뉴에서 보던 파일을 빼면 남은 파일로 옮긴다.
  @override
  void notifyListeners() {
    final isFileGone = isActive && _workFileId != null && interview != null && interview!.findFile(_workFileId) == null;
    if (isFileGone && _loadedInterviewId == interview!.id && !isRecording) {
      return _moveTo(file, file.firstUnansweredIndex);
    }
    super.notifyListeners();
  }

  @override
  void didEnter() {
    if (!hasFile) return;
    final redoId = coordinator.takeRedoAnnotationId();
    final requestedQuestion = coordinator.takeRequestedQuestion();
    if (redoId != null) {
      _startRedo(redoId);
    } else if (requestedQuestion != null) {
      _moveTo(file, max(questions.indexWhere((q) => q.text == requestedQuestion), 0));
    } else if (!_canKeepWork) {
      _moveToRemainingQuestion();
    } else {
      _openCurrentFile(startMs: _lastPositionMs);
    }
    _isDenied = false;
    unawaited(_openRecorder());
  }

  @override
  void didLeave() {
    if (isRecording) unawaited(didTapStop(isInterrupted: true));
    unawaited(_closeRecorder());
    unawaited(slot.close());
    _loadedFileKey = null;
  }

  /// 같은 질문을 준비하던 중이면 구간과 부위를 그대로 둔다. 다른 메뉴를 보고 왔으면 저장한 화면도 그대로 둔다.
  bool get _canKeepWork =>
      _loadedInterviewId == interview!.id &&
      _workFileId == file.id &&
      (_phase == RecordPhase.idle || (isDone && coordinator.isReturningFromMenu));

  String? _workFileId;
  String? _workQuestion;

  void _moveToRemainingQuestion() {
    final files = interview!.files;
    final start = file.remainingQuestionCount > 0 ? fileIndex : (nextFileIndex ?? fileIndex);
    _moveTo(files[start], files[start].firstUnansweredIndex);
  }

  void _startRedo(String annotationId) {
    final target = interview!.files.firstWhere((f) => f.annotations.any((a) => a.id == annotationId));
    final annotation = target.annotations.firstWhere((a) => a.id == annotationId);
    final index = target.askedQuestions.indexWhere((q) => q.text == annotation.question);
    _moveTo(target, max(index, 0));
    _redoAnnotationId = annotationId;
    _isRedoFromReplay = true;
    _interviewee = annotation.interviewee;
    _rois = annotation.rois;
    _page = annotation.page;
    _pendingStartMs = annotation.startMs;
    _pendingEndMs = annotation.endMs;
    _isRangeEdited = false;
    _applyRange();
  }

  int? _pendingEndMs;

  /// 저장했거나 다시 녹화하려고 불러온 값은 기억하지 않는다.
  void _keepDraft() {
    if (_loadedInterviewId != interview!.id) return _draftsByQuestion.clear();
    final fileId = _workFileId, question = _workQuestion;
    if (fileId == null || question == null || isDone || _redoAnnotationId != null) return;
    if (_rois.isEmpty && !_isRangeEdited) {
      _draftsByQuestion.remove((fileId, question));
    } else {
      _draftsByQuestion[(fileId, question)] = (rois: _rois, range: _isRangeEdited ? _range : null, page: _page);
    }
  }

  /// 파일과 질문을 정하고 답변자를 처음 상태로 돌린다. 구간과 부위는 그 질문에 맞춰 둔 것이 있으면 되살린다.
  void _moveTo(SourceFile target, int index) {
    _keepDraft();
    if (file.id != target.id) _interviewUseCases.selectFile(target.id);
    final question = target.askedQuestions[index];
    final draft = _draftsByQuestion[(target.id, question.text)];
    _loadedInterviewId = interview!.id;
    final isNewFile = _workFileId != target.id;
    _workFileId = target.id;
    _workQuestion = question.text;
    _questionIndex = index;
    _phase = RecordPhase.idle;
    _isInterrupted = false;
    _isZoomed = false;
    _redoAnnotationId = null;
    _isRedoFromReplay = false;
    _interviewee = null;
    _panel = null;
    _rois = draft?.rois ?? const [];
    _page = draft?.page ?? (target.type.isDocument ? question.position ?? 1 : 1);
    // 같은 파일이면 뷰어가 쪽 수를 다시 알리지 않는다.
    if (isNewFile) _pageCount = _page;
    _pendingStartMs = draft?.range?.startMs ?? (target.type == MediaType.video ? question.position ?? 0 : 0);
    _pendingEndMs = draft?.range?.endMs;
    _isRangeEdited = draft?.range != null;
    _range = null;
    _openCurrentFile(startMs: _pendingStartMs);
    notifyListeners();
  }

  void _openCurrentFile({required int startMs}) {
    final key = '${file.id}-${file.isDownloaded}';
    if (_loadedFileKey == key) {
      _applyRange();
      unawaited(slot.player?.pause());
      _seek(startMs);
      return;
    }
    _loadedFileKey = key;
    if (file.type != MediaType.video || !file.isDownloaded) {
      unawaited(slot.close());
      return;
    }
    unawaited(_openVideo(file, startMs));
  }

  Future<void> _openVideo(SourceFile video, int startMs) async {
    final player = await slot.open(filePath);
    if (player == null || _workFileId != video.id) return;
    _applyRange();
    await player.setRate(_rate);
    await player.seekTo(startMs);
    await _interviewUseCases.setAspectRatio(video.id, player.aspectRatio);
  }

  /// 영상 길이를 안 뒤에 구간을 정한다. 이미 정한 구간은 그대로 둔다.
  void _applyRange() {
    final totalMs = slot.player?.durationMs;
    if (file.type != MediaType.video || totalMs == null) return;
    final endMs = _pendingEndMs;
    if (endMs != null) {
      _range = TimeRange.of(_pendingStartMs, min(endMs, totalMs), totalMs);
      _pendingEndMs = null;
    } else {
      _range ??= TimeRange.initial(totalMs: totalMs, fromMs: _pendingStartMs);
    }
    notifyListeners();
  }

  void didLoadPageCount(int count) {
    _pageCount = count;
    _page = _page.clamp(1, count);
    notifyListeners();
  }

  // 파일과 질문 이동

  void didChangeZoom(bool isZoomed) {
    _isZoomed = isZoomed;
    notifyListeners();
  }

  void didStepFile(int offset) {
    final index = fileIndex + offset;
    if (index >= 0 && index < fileCount) didSelectFile(interview!.files[index].id);
  }

  void didSelectFile(String fileId) {
    if (isRecording) return;
    final target = interview!.findFile(fileId)!;
    _moveTo(target, target.firstUnansweredIndex);
  }

  void didSelectQuestion(String fileId, int index) {
    if (!isRecording) _moveTo(interview!.findFile(fileId)!, index);
  }

  /// 파일의 처음과 끝에서는 앞뒤 파일의 질문으로 이어진다.
  void didStepQuestion(int offset) {
    if (isRecording) return;
    final index = questionIndex + offset;
    if (index >= 0 && index < questions.length) return _moveTo(file, index);
    final nextFile = fileIndex + offset;
    if (nextFile < 0 || nextFile >= fileCount) return;
    final target = interview!.files[nextFile];
    _moveTo(target, offset < 0 ? target.askedQuestions.length - 1 : 0);
  }

  /// 녹화한 뒤 `다음 질문`
  void didTapNextQuestion() {
    final count = questions.length;
    for (var offset = 1; offset <= count; offset++) {
      final index = (questionIndex + offset) % count;
      if (!file.isAnswered(questions[index].text)) return _moveTo(file, index);
    }
    final next = nextFileIndex;
    if (next != null) _moveTo(interview!.files[next], interview!.files[next].firstUnansweredIndex);
  }

  Future<void> didAddQuestion(ExpectedQuestion question) async {
    if (isRecording) return;
    final index = await _interviewUseCases.addQuestionWhileRecording(question.text, caroOrder: question.caroOrder);
    _moveTo(file, index);
  }

  void didTapReview() => coordinator.goToReplay(openedAnnotationId: _isRedoFromReplay ? _savedAnnotationId : null);

  // 답변자

  void didTapInterviewee(String name) {
    if (isRecording) return;
    _interviewee = name;
    _redoAnnotationId = null;
    _isRedoFromReplay = false;
    _returnToReady();
  }

  Future<void> didAddInterviewee(String name) async {
    await _interviewUseCases.addInterviewee(name);
    didTapInterviewee(name.trim());
  }

  void _returnToReady() {
    if (isDone) {
      _phase = RecordPhase.idle;
      _isInterrupted = false;
      _isCopyFailed = false;
      _seek(_range?.startMs ?? 0);
    }
    notifyListeners();
  }

  // 파일 조작

  Future<void> didTapPlay() async {
    final player = slot.player;
    if (player == null) return;
    if (player.isPlaying) {
      await player.pause();
    } else {
      if (player.positionMs >= player.durationMs) await player.seekTo(0);
      await player.play();
    }
    _log();
  }

  void didSeek(int positionMs) {
    _seek(positionMs);
    _log(positionMs: positionMs);
  }

  Future<void> didTapNudge(int direction) async {
    final player = slot.player;
    if (player == null) return;
    await player.pause();
    didSeek((player.positionMs + direction * NUDGE_MS).clamp(0, player.durationMs));
  }

  Future<void> didTapRate() async {
    _rate = RATES[(RATES.indexOf(_rate) + 1) % RATES.length];
    notifyListeners();
    await slot.player?.setRate(_rate);
    _log();
  }

  void didTapLoop() {
    _isLooping = !_isLooping;
    notifyListeners();
  }

  void didChangeRange(TimeRange range) {
    _range = range;
    _isRangeEdited = true;
    notifyListeners();
  }

  void didTapRangeStart() => didChangeRange(_range!.startAt(slot.player!.positionMs));

  void didTapRangeEnd() => didChangeRange(_range!.endAt(slot.player!.positionMs));

  void didTapPage(int offset) {
    _page = (_page + offset).clamp(1, _pageCount);
    notifyListeners();
    _log();
  }

  void didTapPanel(StudioPanel panel) {
    _panel = _panel == panel ? null : panel;
    notifyListeners();
    if (isDrawing && (slot.player?.isPlaying ?? false)) unawaited(didTapPlay());
  }

  void didTapTool(RoiShape tool) {
    _tool = tool;
    notifyListeners();
  }

  void didDrawRoi(Roi roi) => _setRois([..._rois, roi]);

  void didTapUndoRoi() => _setRois(_rois.sublist(0, _rois.length - 1));

  void didTapClearRois() => _setRois(const []);

  void _setRois(List<Roi> rois) {
    _rois = rois;
    notifyListeners();
    _log();
  }

  void didTapPip() {
    _pipCorner = (_pipCorner + 1) % PIP_CORNER_COUNT;
    notifyListeners();
  }

  void _seek(int positionMs) {
    final player = slot.player;
    _lastPositionMs = positionMs;
    if (player != null) unawaited(player.seekTo(positionMs));
  }

  void _watchPlayer() {
    _watchedPlayer?.removeListener(_handlePlayerTick);
    _watchedPlayer = slot.player?..addListener(_handlePlayerTick);
    notifyListeners();
  }

  /// 구간이 끝나면 반복 중에는 처음으로, 녹화 중에는 멈춘다. 답변 녹화는 계속된다.
  void _handlePlayerTick() {
    final player = _watchedPlayer, range = _range;
    if (player == null) return;
    final positionMs = player.positionMs;
    final hasReachedEnd = range != null && _lastPositionMs < range.endMs && positionMs >= range.endMs;
    _lastPositionMs = positionMs;
    if (!hasReachedEnd || !player.isPlaying) return;
    if (_isLooping) return didSeek(range.startMs);
    if (_phase == RecordPhase.recording) unawaited(_stopAtRangeEnd(player, range.endMs));
  }

  Future<void> _stopAtRangeEnd(MediaPlayer player, int endMs) async {
    await player.pause();
    didSeek(endMs);
  }

  // 녹화

  Future<void> didTapMode(RecordMode mode) async {
    if (_mode == mode || isRecording) return;
    _mode = mode;
    _isDenied = false;
    notifyListeners();
    await _closeRecorder();
    await _openRecorder();
  }

  Future<void> didTapFacing(CameraFacing facing) async {
    if (_facing == facing || isRecording || _mode == RecordMode.audio) return;
    _facing = facing;
    _isDenied = false;
    notifyListeners();
    await _closeRecorder();
    await _openRecorder();
  }

  /// 음성만으로 바꾸고 마이크 권한을 확인한다. 허용했을 때만 마이크를 읽고 true를 돌려준다.
  Future<bool> prepareMicrophones() async {
    if (_mode == RecordMode.audio) {
      _isDenied = false;
      await _openRecorder();
    } else {
      await didTapMode(RecordMode.audio);
    }
    if (_isDenied) return false;
    await refreshMicrophones();
    return true;
  }

  void didCloseMicrophones() => _lostMicrophoneName = null;

  Future<void> didTapMicrophone(Microphone? microphone) async {
    if (_microphone?.id == microphone?.id || isRecording || _mode != RecordMode.audio) return;
    _microphone = microphone;
    _isDenied = false;
    notifyListeners();
    await _closeRecorder();
    await _openRecorder();
  }

  /// 연결된 마이크를 다시 읽는다. 고른 마이크가 빠졌으면 기기가 정하게 되돌리고 [lostMicrophoneName]에 남긴다.
  Future<void> refreshMicrophones() async {
    final microphones = await _listMicrophones();
    if (isDisposed) return;
    _microphones = microphones;
    final chosen = _microphone;
    if (chosen == null || microphones.any((m) => m.id == chosen.id)) return notifyListeners();
    _lostMicrophoneName = chosen.name;
    _microphone = null;
    await _closeRecorder();
    await _openRecorder();
  }

  /// 시작하지 못하면 이유를 돌려준다.
  Future<RecordFailure?> didTapRecord() async {
    if (!_phase.canMoveTo(RecordPhase.preparing)) return null;
    _setPhase(RecordPhase.preparing);
    _panel = null;
    _redoAnnotationId ??= file.findAnswer(question, interviewee)?.id;
    final startMs = _range?.startMs ?? 0;
    try {
      if (_mode == RecordMode.audio && _microphone != null) {
        await refreshMicrophones();
        if (_microphone == null) throw const RecordException(RecordFailure.microphoneLost);
      }
      await _openRecorder(shouldThrow: true);
      final player = slot.player;
      if (player != null) {
        // 원본 소리가 답변에 섞이지 않게 한다.
        await player.setMuted(isMuted: true);
        await player.seekTo(startMs);
      }
      await _recorder!.start();
    } on RecordException catch (error) {
      await slot.player?.setMuted(isMuted: false);
      _setPhase(RecordPhase.error);
      return error.failure;
    }
    _startClock();
    _setPhase(RecordPhase.recording);
    _lastPositionMs = startMs;
    await slot.player?.play();
    _log(positionMs: startMs);
    return null;
  }

  /// 음성만 녹음으로 바꿔 바로 시작한다.
  Future<RecordFailure?> didTapRecordAudioOnly() async {
    await didTapMode(RecordMode.audio);
    return didTapRecord();
  }

  Future<void> didTapPause() async {
    if (_phase != RecordPhase.recording) return;
    try {
      await _recorder!.pause();
    } on RecordException {
      await didTapStop(isInterrupted: true);
      return;
    }
    _stopwatch.stop();
    final player = slot.player;
    _shouldResumeSource = player?.isPlaying ?? false;
    await player?.pause();
    _log();
    _setPhase(RecordPhase.paused);
  }

  Future<void> didTapResume() async {
    if (_phase != RecordPhase.paused) return;
    try {
      await _recorder!.resume();
    } on RecordException {
      await didTapStop(isInterrupted: true);
      return;
    }
    _stopwatch.start();
    _setPhase(RecordPhase.recording);
    if (_shouldResumeSource) await slot.player?.play();
    _log();
  }

  Future<RecordFailure?> didTapStop({bool isInterrupted = false}) async {
    if (!_phase.canMoveTo(RecordPhase.saving)) return null;
    _setPhase(RecordPhase.saving);
    _stopClock();
    final durationMs = max(_stopwatch.elapsedMilliseconds, 1);
    final savedInterview = interview!;
    try {
      final player = slot.player;
      await player?.pause();
      await player?.setMuted(isMuted: false);
      final path = await _recorder!.stop();
      final annotation = await _interviewUseCases.saveAnswer(AnswerDraft(
        question: question,
        interviewee: interviewee,
        range: _range ?? TimeRange.of(0, 0, 0),
        page: _page,
        rois: _rois,
        mode: _mode,
        temporaryPath: path,
        durationMs: durationMs,
        syncEvents: List.of(_syncEvents),
        replacedAnnotationId: _redoAnnotationId,
      ));
      _savedAnnotationId = annotation.id;
      _draftsByQuestion.remove((_workFileId, _workQuestion));
      _isCopyFailed = !await _interviewUseCases.saveAnswerCopy(annotation);
    } on Exception {
      _setPhase(RecordPhase.error);
      return RecordFailure.startFailed;
    }
    _redoAnnotationId = null;
    _isInterrupted = isInterrupted;
    _setPhase(RecordPhase.done);
    final latest = _interviewUseCases.findInterview(savedInterview.id);
    if (latest != null) unawaited(_transferUseCases.uploadAnswers(latest));
    return null;
  }

  void didTapRecordAgain() {
    _redoAnnotationId = _savedAnnotationId;
    _returnToReady();
  }

  Future<void> _openRecorder({bool shouldThrow = false}) async {
    if (_isRecorderReady || (_isDenied && !shouldThrow)) return;
    final recorder = _recorder ??= _createRecorder(_mode, _facing, _microphone);
    _isPreparing = true;
    try {
      await recorder.prepare();
      _isDenied = false;
      if (_recorder != recorder) return;
      _isRecorderReady = true;
      notifyListeners();
      // 준비하는 동안 앱이 가려졌으면 카메라를 놓고, 돌아올 때 다시 연다.
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) await _closeRecorder();
    } on RecordException catch (error) {
      _isDenied = error.failure == RecordFailure.denied;
      if (_recorder == recorder) await _closeRecorder();
      if (shouldThrow) rethrow;
    } finally {
      _isPreparing = false;
    }
  }

  Future<void> _closeRecorder() async {
    final recorder = _recorder;
    _recorder = null;
    _isRecorderReady = false;
    notifyListeners();
    // 화면이 카메라를 놓은 다음 정리한다.
    await Future<void>.delayed(Duration.zero);
    await recorder?.close();
  }

  void _startClock() {
    _syncEvents.clear();
    elapsedMs.value = 0;
    levels.value = const [];
    _stopwatch
      ..reset()
      ..start();
    _elapsedTimer = Timer.periodic(ELAPSED_INTERVAL, (_) => elapsedMs.value = _stopwatch.elapsedMilliseconds);
    _levelSubscription = _recorder!.levels.listen((level) => levels.value = [...levels.value, level]);
  }

  void _stopClock() {
    _stopwatch.stop();
    _elapsedTimer?.cancel();
    unawaited(_levelSubscription?.cancel());
  }

  /// 녹화 중 원본의 상태가 바뀔 때마다 녹화 시작 기준 시각과 함께 남긴다.
  void _log({int? positionMs}) {
    if (_phase != RecordPhase.recording) return;
    final player = slot.player;
    _syncEvents.add(SyncEvent(
      timeMs: _syncEvents.isEmpty ? 0 : _stopwatch.elapsedMilliseconds,
      positionMs: positionMs ?? player?.positionMs ?? 0,
      isPlaying: player?.isPlaying ?? false,
      rate: _rate,
      roiCount: _rois.length,
    ));
  }

  void _setPhase(RecordPhase next) {
    if (!_phase.canMoveTo(next)) return;
    _phase = next;
    notifyListeners();
  }

  @override
  void didForeground() {
    if (hasFile && !_isPreparing) unawaited(_openRecorder());
  }

  /// 전화나 앱 전환으로 화면이 가려지면 그때까지 녹화한 것을 저장한다.
  @override
  void didBackground() => unawaited(_handleHidden());

  Future<void> _handleHidden() async {
    if (_phase.canMoveTo(RecordPhase.saving)) await didTapStop(isInterrupted: true);
    if (_phase == RecordPhase.saving || _phase == RecordPhase.preparing) return;
    await slot.player?.pause();
    if (!_isPreparing) await _closeRecorder();
  }

  @override
  void dispose() {
    _stopClock();
    slot.removeListener(_watchPlayer);
    _watchedPlayer?.removeListener(_handlePlayerTick);
    super.dispose();
    elapsedMs.dispose();
    levels.dispose();
    slot.dispose();
  }
}
