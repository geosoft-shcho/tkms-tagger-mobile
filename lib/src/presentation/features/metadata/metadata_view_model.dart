import 'dart:async';

import '../../../domain/entities/interview.dart';
import '../../../domain/entities/source_file.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../app_view_model.dart';
import '../../core/format.dart';
import '../../core/media/media_player.dart';
import '../../core/step_view_model.dart';
import '../../navigation/app_coordinator.dart';

class MetadataViewModel extends StepViewModel {
  static const int SKIP_MS = 5000;

  final InterviewUseCases _interviewUseCases;
  final AppViewModel _appViewModel;

  /// 미리보기 재생기. 지금 파일 하나만 연다.
  final PlayerSlot slot;

  /// 미리보기로 열어 둔 파일
  String? _previewKey;
  int _page = 1;
  int _pageCount = 1;

  /// 쪽수를 아는 파일. 같은 파일로 돌아오면 뷰어가 쪽수를 다시 알리지 않는다.
  String? _pagedFileId;
  bool _isZoomed = false;

  /// 펼쳐서 고치는 중인 질문
  int? _editingIndex;

  MetadataViewModel(
    this._interviewUseCases,
    this._appViewModel,
    AppCoordinator coordinator,
    OpenPlayer openPlayer,
  )   : slot = PlayerSlot(openPlayer),
        super(coordinator, AppStep.metadata, [_interviewUseCases]);

  Interview? get interview => _interviewUseCases.openInterview;

  /// 파일 없이 만든 인터뷰면 false. 이때는 [file]을 읽지 않는다.
  bool get hasFile => _interviewUseCases.currentFile != null;

  SourceFile get file => _interviewUseCases.currentFile!;

  List<ExpectedQuestion> get questions => _interviewUseCases.currentQuestions;

  int get fileIndex => _interviewUseCases.currentFileIndex;

  String get filePath => _interviewUseCases.sourcePath(file);

  int get page => _page;

  int get pageCount => _pageCount;

  /// 확대한 상태에서는 밀기를 원본 이동으로 쓴다.
  bool get isZoomed => _isZoomed;

  int? get editingIndex => _editingIndex;

  bool get canStart => interview!.info.isComplete;

  /// 최근 답변자와 이미 고른 답변자
  List<String> get intervieweeOptions =>
      {..._interviewUseCases.recentInterviewees, ...interview!.info.interviewees}.toList();

  /// `질문 3개 · 1번 1, 2번 1, 3번 1`
  String get startSummary {
    final interview = this.interview!;
    if (!hasFile) {
      final count = questions.where((q) => q.text.trim().isNotEmpty).length;
      return '${count == 0 ? '' : '질문 $count개 · '}파일을 추가하면 녹화할 수 있습니다';
    }
    final counts = [
      for (final file in interview.files) file.questions.where((q) => q.text.trim().isNotEmpty).length,
    ];
    final total = counts.fold(0, (sum, count) => sum + count);
    final summary = total == 0
        ? '질문 없이 시작하면 자유롭게 설명을 듣습니다'
        : interview.hasMultipleFiles
            ? '질문 $total개 · ${[for (final (i, count) in counts.indexed) '${i + 1}번 $count'].join(', ')}'
            : '질문 $total개';
    if (canStart) return summary;
    return '$summary · ${interview.info.interviewees.isEmpty ? '답변자를 고르세요' : '제목과 질문자를 입력하세요'}';
  }

  /// `00:15` 또는 `3쪽`
  String positionTextOf(int position) =>
      file.type == MediaType.video ? formatTime(position) : '$position${file.type.pageUnit}';

  bool canAskInAllFiles(ExpectedQuestion question) =>
      interview!.hasMultipleFiles &&
      question.text.trim().isNotEmpty &&
      interview!.files.any((f) => !f.questions.any((q) => q.text == question.text));

  @override
  void notifyListeners() {
    if (isActive) _syncPreview();
    super.notifyListeners();
  }

  @override
  void didEnter() => _previewKey = null;

  @override
  void didLeave() {
    _previewKey = null;
    unawaited(slot.close());
  }

  @override
  void didBackground() => unawaited(slot.player?.pause());

  /// 지금 파일이 바뀌면 미리보기를 처음 위치에서 다시 연다.
  void _syncPreview() {
    if (interview == null) return;
    final current = _interviewUseCases.currentFile;
    final key = current == null ? interview!.id : '${current.id}-${current.isDownloaded}';
    if (_previewKey == key) return;
    _previewKey = key;
    if (current != null && _pagedFileId != current.id) {
      _pagedFileId = current.id;
      _page = _pageCount = 1;
    }
    _isZoomed = false;
    _editingIndex = null;
    if (current == null || current.type != MediaType.video || !current.isDownloaded) {
      unawaited(slot.close());
      return;
    }
    unawaited(_openVideo(current));
  }

  Future<void> _openVideo(SourceFile video) async {
    final player = await slot.open(filePath);
    if (player != null) await _interviewUseCases.setAspectRatio(video.id, player.aspectRatio);
  }

  void didLoadPageCount(int count) {
    _pageCount = count;
    notifyListeners();
  }

  void didChangeZoom(bool isZoomed) {
    _isZoomed = isZoomed;
    notifyListeners();
  }

  // 미리보기

  Future<void> didTapPlay() async {
    final player = slot.player;
    if (player == null) return;
    if (player.isPlaying) return player.pause();
    if (player.positionMs >= player.durationMs) await player.seekTo(0);
    await player.play();
  }

  void didTapSkip(int offsetMs) {
    final player = slot.player;
    if (player != null) unawaited(player.seekTo((player.positionMs + offsetMs).clamp(0, player.durationMs)));
  }

  void didSeek(int positionMs) => unawaited(slot.player?.seekTo(positionMs));

  void didTapPage(int offset) {
    _page = (_page + offset).clamp(1, _pageCount);
    _isZoomed = false;
    notifyListeners();
  }

  // 파일

  void didStepFile(int offset) {
    final index = fileIndex + offset;
    if (index >= 0 && index < interview!.files.length) didSelectFile(interview!.files[index].id);
  }

  void didSelectFile(String fileId) => _interviewUseCases.selectFile(fileId);

  // 예상 질문

  Future<void> didTapAddQuestion(ExpectedQuestion question) =>
      _interviewUseCases.addQuestion(question.text, caroOrder: question.caroOrder);

  Future<void> didEditCaroOrder(int index, String order) => _interviewUseCases.setQuestionCaroOrder(index, order);

  Future<void> didEditQuestion(int index, String text) => _interviewUseCases.editQuestion(index, text);

  void didTapQuestion(int? index) {
    _editingIndex = index;
    notifyListeners();
  }

  Future<void> didTapRemoveQuestion(int index) {
    _editingIndex = null;
    return _interviewUseCases.removeQuestion(index);
  }

  /// 고치던 질문은 번호가 바뀌어도 펼쳐 둔다.
  Future<void> didMoveQuestion(int from, int to) {
    final editing = _editingIndex;
    if (editing == from) {
      _editingIndex = to;
    } else if (editing != null && from < editing && editing <= to) {
      _editingIndex = editing - 1;
    } else if (editing != null && to <= editing && editing < from) {
      _editingIndex = editing + 1;
    }
    return _interviewUseCases.moveQuestion(from, to);
  }

  Future<void> didTapAskInAllFiles(int index) => _interviewUseCases.askInAllFiles(index);

  /// 미리보기의 지금 위치를 질문에 연결하거나 연결을 푼다.
  Future<void> didTapConnectPosition(int index) {
    final isConnected = file.questions[index].position != null;
    final current =
        file.type == MediaType.video ? ((slot.player?.positionMs ?? 0) / 1000).round() * 1000 : _page;
    return _interviewUseCases.setQuestionPosition(index, isConnected ? null : current);
  }

  // 공통 정보

  Future<void> didTapInterviewee(String name) async {
    if (!await _interviewUseCases.toggleInterviewee(name)) {
      _appViewModel.showMessage('답변이 있는 답변자는 뺄 수 없습니다');
    }
  }

  Future<void> didAddInterviewee(String name) => _interviewUseCases.addInterviewee(name);

  Future<void> didTapStart() async {
    if (!canStart) return;
    await _interviewUseCases.startInterview();
    coordinator.go(AppStep.studio);
  }

  @override
  void dispose() {
    super.dispose();
    slot.dispose();
  }
}
