import '../entities/annotation.dart';
import '../entities/asset.dart';
import '../entities/interview.dart';
import '../entities/roi.dart';
import '../entities/source_file.dart';
import '../entities/sync_event.dart';
import '../entities/time_range.dart';
import '../repositories/interview_repository.dart';
import '../repositories/settings_repository.dart';
import 'observable.dart';

/// 녹화가 끝난 답변. 저장하면 [Annotation]이 된다.
class AnswerDraft {
  final String question;
  final String interviewee;
  final TimeRange range;
  final int page;
  final List<Roi> rois;
  final RecordMode mode;
  final String temporaryPath;
  final int durationMs;
  final List<SyncEvent> syncEvents;

  /// `다시 녹화`로 바꿀 답변. 없으면 같은 질문에 같은 사람이 한 답변을 바꾼다.
  final String? replacedAnnotationId;

  const AnswerDraft({
    required this.question,
    required this.interviewee,
    required this.range,
    required this.page,
    required this.rois,
    required this.mode,
    required this.temporaryPath,
    required this.durationMs,
    required this.syncEvents,
    this.replacedAnnotationId,
  });
}

class _Undo {
  final String message;
  final List<Interview> interviews;
  final List<String> removedIds;
  final String? openId;
  final String? fileId;

  const _Undo(this.message, this.interviews, this.removedIds, this.openId, this.fileId);
}

/// 인터뷰 목록과 열어 둔 인터뷰를 관리한다. 바뀔 때마다 기기에 저장한다.
class InterviewUseCases with Observable {
  final InterviewRepository _repository;
  final SettingsRepository _settingsRepository;
  final DateTime Function() _now;

  InterviewUseCases(this._repository, this._settingsRepository, {this._now = DateTime.now});

  List<Interview> _interviews = const [];
  List<String> _recentInterviewees = const [];
  String _interviewerName = '';
  String? _openId;
  String? _fileId;
  _Undo? _undo;
  int _lastIdNumber = 0;
  bool _isLoading = false;

  List<Interview> get interviews => _interviews;

  bool get isLoading => _isLoading;

  List<String> get recentInterviewees => _recentInterviewees;

  /// 마지막으로 연 인터뷰
  Interview? get openInterview => findInterview(_openId);

  SourceFile? get currentFile {
    final interview = openInterview;
    return interview?.findFile(_fileId) ?? interview?.files.firstOrNull;
  }

  int get currentFileIndex {
    final file = currentFile;
    return file == null ? 0 : openInterview!.files.indexOf(file);
  }

  /// 준비 화면에서 고치는 질문. 파일이 없으면 인터뷰에 적어 둔 질문이다.
  List<ExpectedQuestion> get currentQuestions =>
      currentFile?.questions ?? openInterview?.draftQuestions ?? const [];

  /// 실행 취소할 수 있는 마지막 작업의 안내 문구
  String? get undoMessage => _undo?.message;

  /// 실행 취소할 작업이 바뀌었는지 구분한다.
  Object? get undoToken => _undo;

  Interview? findInterview(String? id) => _interviews.where((i) => i.id == id).firstOrNull;

  Future<void> open({required String userId, required String userName}) async {
    _interviewerName = userName;
    _openId = _fileId = null;
    _undo = null;
    _isLoading = true;
    notifyChanged();
    try {
      _interviews = await _repository.open(userId);
      _recentInterviewees = await _settingsRepository.loadRecentInterviewees();
    } finally {
      _isLoading = false;
      notifyChanged();
    }
  }

  void close() {
    _interviews = const [];
    _openId = _fileId = null;
    _undo = null;
    notifyChanged();
  }

  void openInterviewWithId(String id) {
    if (_openId != id) _fileId = null;
    _openId = id;
    notifyChanged();
  }

  void closeInterview() {
    _openId = _fileId = null;
    notifyChanged();
  }

  void selectFile(String fileId) {
    _fileId = fileId;
    notifyChanged();
  }

  // 파일 묶기

  /// 새 파일을 인터뷰 하나로 묶어 연다. 읽지 못한 파일은 건너뛰고 그 이름을 돌려준다.
  Future<List<String>> createInterview(
    List<NewFile> contents, {
    void Function(int doneCount)? onProgress,
  }) async {
    final id = _nextId('S');
    final (files, failedNames) = await _import(id, contents, onProgress);
    if (files.isEmpty) return failedNames;
    final interview = Interview(id: id, info: _mergedInfo(files), files: files, preparedAt: _now());
    _openId = id;
    _fileId = files.first.id;
    await _apply(saved: [interview]);
    return failedNames;
  }

  /// 파일 없이 인터뷰를 먼저 만들어 연다. 제목은 첫 파일을 더할 때 파일 이름으로 바뀐다.
  Future<void> createEmptyInterview() async {
    final now = _now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final id = _nextId('S');
    _openId = id;
    _fileId = null;
    await _apply(saved: [
      Interview(
        id: id,
        info: InterviewInfo(title: '새 인터뷰 ${now.month}월 ${now.day}일 $time', interviewer: _interviewerName),
        files: const [],
        preparedAt: now,
      ),
    ]);
  }

  /// 열어 둔 인터뷰에 새 파일을 추가하고 추가한 첫 파일로 넘어간다.
  Future<List<String>> appendNewFiles(
    List<NewFile> contents, {
    void Function(int doneCount)? onProgress,
  }) async {
    final target = openInterview!;
    final (files, failedNames) = await _import(target.id, contents, onProgress);
    if (files.isNotEmpty) await _append(files);
    return failedNames;
  }

  /// 파일이 이미 어떤 인터뷰에 있는지. 파일 하나는 인터뷰 하나에만 든다.
  bool hasFile(String fileId) => _interviews.any((interview) => interview.findFile(fileId) != null);

  /// 고른 서버 에셋을 받지 않은 서버 원본으로 묶어 연다.
  Future<void> createInterviewFromAssets(List<Asset> assets) async {
    final files = _filesOf(assets);
    final id = _nextId('S');
    _openId = id;
    _fileId = files.first.id;
    await _apply(saved: [Interview(id: id, info: _mergedInfo(files), files: files, preparedAt: _now())]);
  }

  /// 열어 둔 인터뷰에 서버 에셋을 더하고 더한 첫 파일로 넘어간다.
  Future<void> appendAssets(List<Asset> assets) => _append(_filesOf(assets));

  List<SourceFile> _filesOf(List<Asset> assets) => [
        for (final asset in assets)
          SourceFile(
            id: asset.id,
            name: asset.name,
            type: asset.type,
            origin: FileOrigin.server,
            isDownloaded: false,
            defaults: FileDefaults(title: _titleOf(asset.name), interviewer: _interviewerName),
          ),
      ];

  Future<void> _append(List<SourceFile> files) async {
    final target = openInterview!;
    _fileId = files.first.id;
    await _apply(saved: [
      _withAutoTitle(target.copyWith(
        files: target.files.isEmpty
            ? [files.first.copyWith(questions: target.draftQuestions), ...files.skip(1)]
            : [...target.files, ...files],
        draftQuestions: const [],
        status: target.status.isSending ? InterviewStatus.tagging : target.status,
      )),
    ]);
  }

  Future<void> moveFileForward(String fileId) async {
    final interview = openInterview!;
    final index = interview.files.indexWhere((f) => f.id == fileId);
    if (index < 1) return;
    await _apply(saved: [_withAutoTitle(interview.copyWith(files: _movedUp(interview.files, index)))]);
  }

  /// 파일을 인터뷰에서 뺀다. 뺀 파일은 자기 질문과 원래 정보를 가진 인터뷰로 목록에 남는다.
  Future<void> removeFile(String fileId) async {
    final interview = openInterview!;
    final file = interview.findFile(fileId)!;
    if (!interview.hasMultipleFiles || file.annotations.isNotEmpty) return;
    final defaults = file.defaults;
    final separated = Interview(
      id: _nextId('S'),
      preparedAt: interview.preparedAt,
      files: [file],
      status: file.questions.isEmpty ? InterviewStatus.unset : InterviewStatus.ready,
      info: InterviewInfo(
        title: defaults.title,
        subject: defaults.subject,
        job: defaults.job,
        interviewer: defaults.interviewer.isEmpty ? _interviewerName : defaults.interviewer,
        interviewees: defaults.interviewees,
      ),
    );
    final undo = _Undo('인터뷰에서 파일을 뺐습니다', [interview], [separated.id], _openId, fileId);
    _fileId = interview.files.firstWhere((f) => f.id != fileId).id;
    await _apply(
      saved: [
        separated,
        _withAutoTitle(interview.copyWith(files: [...interview.files]..remove(file))),
      ],
      undo: undo,
    );
  }

  /// 파일이 하나인 인터뷰의 원본을 다른 파일로 바꾼다.
  Future<List<String>> replaceFile(String interviewId, NewFile content) async {
    final interview = findInterview(interviewId)!;
    final (files, failedNames) = await _import(interviewId, [content], null);
    if (files.isNotEmpty) {
      final file = files.first.copyWith(questions: interview.files.first.questions);
      _fileId = file.id;
      await _apply(saved: [_withAutoTitle(interview.copyWith(files: [file]))]);
    }
    return failedNames;
  }

  Future<void> deleteInterview(String id) async {
    final interview = findInterview(id)!;
    final undo = _Undo(
      interview.files.length == 1 ? '파일을 삭제했습니다' : '인터뷰를 삭제했습니다',
      [interview],
      const [],
      _openId,
      _fileId,
    );
    if (_openId == id) _openId = _fileId = null;
    await _apply(removedIds: [id], undo: undo);
  }

  Future<void> markDownloaded(String interviewId, String fileId) => _editFile(
        interviewId,
        fileId,
        (file) => file.copyWith(isDownloaded: true),
      );

  /// 기기의 원본을 지운다. 서버가 받은 뒤에만 부른다.
  Future<void> purgeSources(String interviewId) async {
    final interview = findInterview(interviewId)!;
    if (interview.status != InterviewStatus.sent) return;
    await _apply(saved: [
      interview.copyWith(files: [for (final f in interview.files) f.copyWith(isDownloaded: false)]),
    ]);
    await _repository.deleteSources(interview);
  }

  Future<void> setAspectRatio(String fileId, double aspectRatio) async {
    final file = openInterview?.findFile(fileId);
    if (file == null || file.aspectRatio == aspectRatio) return;
    await _editFile(_openId!, fileId, (f) => f.copyWith(aspectRatio: aspectRatio));
  }

  // 공통 정보

  Future<void> updateInfo(InterviewInfo info) => _apply(saved: [openInterview!.copyWith(info: info)]);

  /// 답변자를 켜거나 끈다. 답변이 있는 답변자는 뺄 수 없어 false를 돌려준다.
  Future<bool> toggleInterviewee(String name) async {
    final interview = openInterview!;
    final interviewees = interview.info.interviewees;
    if (!interviewees.contains(name)) {
      await addInterviewee(name);
      return true;
    }
    if (interview.annotations.any((a) => a.interviewee == name)) return false;
    await updateInfo(interview.info.copyWith(interviewees: [...interviewees]..remove(name)));
    return true;
  }

  Future<void> addInterviewee(String name) async {
    final trimmed = name.trim();
    final info = openInterview!.info;
    if (trimmed.isEmpty) return;
    if (!_recentInterviewees.contains(trimmed)) {
      _recentInterviewees = [trimmed, ..._recentInterviewees];
      await _settingsRepository.addRecentInterviewee(trimmed);
    }
    if (info.interviewees.contains(trimmed)) return;
    await updateInfo(info.copyWith(interviewees: [...info.interviewees, trimmed]));
  }

  // 예상 질문

  Future<void> addQuestion(String text, {String caroOrder = ''}) =>
      _editQuestions((questions) => [...questions, ExpectedQuestion(text, caroOrder: caroOrder)]);

  /// 녹화 화면에서 추가한다. 기본 질문만 있었다면 덮어쓰지 않고 뒤에 붙인다. 추가한 질문의 순서를 돌려준다.
  /// 같은 질문이 있으면 새로 고른 CARO 인과 범위만 반영한다.
  Future<int> addQuestionWhileRecording(String text, {String caroOrder = ''}) async {
    final asked = currentFile!.askedQuestions;
    final index = asked.indexWhere((q) => q.text == text);
    if (index >= 0) {
      if (caroOrder.isNotEmpty) {
        await _editQuestions((_) => [
              for (final (i, q) in asked.indexed)
                i == index ? ExpectedQuestion(q.text, position: q.position, caroOrder: caroOrder) : q,
            ]);
      }
      return index;
    }
    await _editQuestions((_) => [...asked, ExpectedQuestion(text, caroOrder: caroOrder)]);
    return asked.length;
  }

  Future<void> editQuestion(int index, String text) => _editQuestions(
        (questions) => [
          for (final (i, q) in questions.indexed)
            i == index ? ExpectedQuestion(text, position: q.position, caroOrder: q.caroOrder) : q,
        ],
      );

  Future<void> setQuestionPosition(int index, int? position) => _editQuestions(
        (questions) => [
          for (final (i, q) in questions.indexed)
            i == index ? ExpectedQuestion(q.text, position: position, caroOrder: q.caroOrder) : q,
        ],
      );

  Future<void> setQuestionCaroOrder(int index, String caroOrder) => _editQuestions(
        (questions) => [
          for (final (i, q) in questions.indexed)
            i == index ? ExpectedQuestion(q.text, position: q.position, caroOrder: caroOrder) : q,
        ],
      );

  Future<void> removeQuestion(int index) => _editQuestions(
        (questions) => [...questions]..removeAt(index),
        undo: _Undo('질문을 삭제했습니다', [openInterview!], const [], _openId, currentFile?.id),
      );

  /// [from]번째 질문을 빼서 [to]번째 자리에 넣는다.
  Future<void> moveQuestion(int from, int to) => _editQuestions((questions) {
        final moved = [...questions];
        return moved..insert(to, moved.removeAt(from));
      });

  /// 같은 질문을 나머지 파일에도 추가한다. 위치는 파일마다 다르므로 비워 둔다.
  Future<void> askInAllFiles(int index) async {
    final interview = openInterview!;
    final question = currentFile!.questions[index];
    await _apply(saved: [
      interview.copyWith(files: [
        for (final file in interview.files)
          file.questions.any((q) => q.text == question.text)
              ? file
              : file.copyWith(questions: [
                  ...file.questions,
                  ExpectedQuestion(question.text, caroOrder: question.caroOrder),
                ]),
      ]),
    ]);
  }

  /// 빈 질문을 정리하고, 처음 물을 파일을 고른다.
  Future<void> startInterview() async {
    final interview = openInterview!;
    final files = [
      for (final file in interview.files)
        file.copyWith(questions: [
          for (final q in file.questions)
            if (q.text.trim().isNotEmpty) q,
        ]),
    ];
    _fileId = (files.where((f) => f.remainingQuestionCount > 0).firstOrNull ?? files.first).id;
    await _apply(saved: [
      interview.copyWith(
        files: files,
        status: interview.status == InterviewStatus.unset ? InterviewStatus.ready : null,
      ),
    ]);
  }

  // 답변

  /// 새 파일을 먼저 저장한 뒤 기존 답변을 바꾼다.
  Future<Annotation> saveAnswer(AnswerDraft draft) async {
    final interview = openInterview!;
    final file = currentFile!;
    final replaced = file.annotations.where((a) => a.id == draft.replacedAnnotationId).firstOrNull ??
        file.findAnswer(draft.question, draft.interviewee);
    final id = replaced?.id ?? interview.nextAnnotationId;
    final mediaFileName = await _repository.storeAnswer(
      sessionId: interview.id,
      annotationId: id,
      temporaryPath: draft.temporaryPath,
    );
    final annotation = Annotation(
      id: id,
      question: replaced?.question ?? draft.question,
      interviewee: draft.interviewee,
      startMs: draft.range.startMs,
      endMs: draft.range.endMs,
      page: draft.page,
      rois: draft.rois,
      mode: draft.mode,
      mediaFileName: mediaFileName,
      durationMs: draft.durationMs,
      syncEvents: draft.syncEvents,
    );
    final annotations = replaced == null
        ? [...file.annotations, annotation]
        : [for (final a in file.annotations) a.id == id ? annotation : a];
    final latest = findInterview(interview.id)!;
    await _apply(saved: [
      latest.replaceFile(latest.findFile(file.id)!.copyWith(annotations: annotations)).copyWith(
            status: InterviewStatus.tagging,
            interviewedAt: latest.interviewedAt ?? _now(),
          ),
    ]);
    return annotation;
  }

  /// 답변을 앱 밖에도 사본으로 둔다. 실패하면 false
  Future<bool> saveAnswerCopy(Annotation annotation) =>
      _repository.saveAnswerCopy(_openId!, annotation.mediaFileName, annotation.mode);

  Future<void> deleteAnswer(String annotationId) async {
    final interview = openInterview!;
    final file = interview.files.firstWhere((f) => f.annotations.any((a) => a.id == annotationId));
    await _apply(
      saved: [
        interview.replaceFile(file.copyWith(annotations: [
          for (final a in file.annotations)
            if (a.id != annotationId) a,
        ])),
      ],
      undo: _Undo('답변을 삭제했습니다', [interview], const [], _openId, file.id),
    );
  }

  Future<void> editTranscript(String annotationId, String text) => _editAnnotation(
        _openId!,
        annotationId,
        (a) => a.copyWith(transcript: text, isTranscriptEdited: true),
      );

  /// STT 결과를 반영한다. [transcript]가 null이면 만들지 못한 것이다. 사람이 고친 자막은 그대로 둔다.
  Future<void> applyTranscript(String interviewId, String annotationId, String? transcript) => _editAnnotation(
        interviewId,
        annotationId,
        (a) => a.copyWith(
          transcript: a.isTranscriptEdited ? null : transcript,
          transcriptStatus: transcript == null ? TranscriptStatus.failed : TranscriptStatus.done,
        ),
      );

  Future<void> setStatus(String interviewId, InterviewStatus status, {int? revision}) async {
    final interview = findInterview(interviewId);
    if (interview == null) return;
    await _apply(saved: [interview.copyWith(status: status, revision: revision)], keepsUndo: true);
  }

  // 실행 취소

  Future<void> undo() async {
    final undo = _undo;
    if (undo == null) return;
    _openId = undo.openId;
    _fileId = undo.fileId;
    await _apply(saved: undo.interviews, removedIds: undo.removedIds);
  }

  void clearUndo() {
    _undo = null;
    notifyChanged();
  }

  // 보관 위치

  String sourcePath(SourceFile file, {String? interviewId}) =>
      _repository.sourcePath(interviewId ?? _openId!, file);

  String answerPath(Annotation annotation) => _repository.answerPath(_openId!, annotation.mediaFileName);

  Future<StorageUsage> measureUsage() => _repository.measureUsage();

  Future<(List<SourceFile>, List<String>)> _import(
    String sessionId,
    List<NewFile> contents,
    void Function(int doneCount)? onProgress,
  ) async {
    final files = <SourceFile>[];
    final failedNames = <String>[];
    for (final (index, content) in contents.indexed) {
      onProgress?.call(index);
      final type = MediaType.fromFileName(content.name);
      if (type == null) {
        failedNames.add(content.name);
        continue;
      }
      final file = SourceFile(
        id: _nextId('FILE'),
        name: content.name,
        type: type,
        isCapturedInApp: content.isCapturedInApp,
        defaults: FileDefaults(title: _titleOf(content.name), interviewer: _interviewerName),
      );
      try {
        await _repository.importSource(sessionId: sessionId, file: file, content: content);
        files.add(file);
      } on Exception {
        failedNames.add(content.name);
      }
    }
    return (files, failedNames);
  }

  InterviewInfo _mergedInfo(List<SourceFile> files) => InterviewInfo(
        title: _autoTitleOf(files),
        interviewer: _interviewerName,
      );

  Interview _withAutoTitle(Interview interview) => interview.info.isTitleEdited
      ? interview
      : interview.copyWith(info: interview.info.copyWith(title: _autoTitleOf(interview.files)));

  String _autoTitleOf(List<SourceFile> files) =>
      files.first.defaults.title + (files.length > 1 ? ' 외 ${files.length - 1}개' : '');

  String _titleOf(String fileName) =>
      fileName.replaceFirst(RegExp(r'\.\w+$'), '').replaceAll('_', ' ');

  List<T> _movedUp<T>(List<T> items, int index) =>
      [...items]..insert(index - 1, items[index])..removeAt(index + 1);

  String _nextId(String prefix) {
    final now = _now().millisecondsSinceEpoch;
    _lastIdNumber = now > _lastIdNumber ? now : _lastIdNumber + 1;
    return '${prefix}_$_lastIdNumber';
  }

  Future<void> _editQuestions(
    List<ExpectedQuestion> Function(List<ExpectedQuestion> questions) edit, {
    _Undo? undo,
  }) {
    final interview = openInterview!, file = currentFile;
    final questions = edit(currentQuestions);
    return _apply(
      saved: [
        file == null
            ? interview.copyWith(draftQuestions: questions)
            : interview.replaceFile(file.copyWith(questions: questions)),
      ],
      undo: undo,
    );
  }

  Future<void> _editFile(String interviewId, String fileId, SourceFile Function(SourceFile file) edit) async {
    final interview = findInterview(interviewId);
    final file = interview?.findFile(fileId);
    if (interview == null || file == null) return;
    await _apply(saved: [interview.replaceFile(edit(file))], keepsUndo: true);
  }

  Future<void> _editAnnotation(
    String interviewId,
    String annotationId,
    Annotation Function(Annotation annotation) edit,
  ) async {
    final interview = findInterview(interviewId);
    final file = interview?.files.where((f) => f.annotations.any((a) => a.id == annotationId)).firstOrNull;
    if (file == null) return;
    await _editFile(
      interviewId,
      file.id,
      (f) => f.copyWith(annotations: [for (final a in f.annotations) a.id == annotationId ? edit(a) : a]),
    );
  }

  /// 화면에는 바로 반영하고 기기 저장이 끝나면 돌아온다. 새 인터뷰는 목록 맨 앞에 넣는다.
  Future<void> _apply({
    List<Interview> saved = const [],
    List<String> removedIds = const [],
    _Undo? undo,
    bool keepsUndo = false,
  }) async {
    final savedById = {for (final interview in saved) interview.id: interview};
    final keptIds = {for (final interview in _interviews) interview.id};
    _interviews = [
      for (final interview in saved)
        if (!keptIds.contains(interview.id)) interview,
      for (final interview in _interviews)
        if (!removedIds.contains(interview.id)) savedById[interview.id] ?? interview,
    ];
    if (!keepsUndo) _undo = undo;
    notifyChanged();
    await _repository.commit(saved: saved, removedIds: removedIds);
  }
}
