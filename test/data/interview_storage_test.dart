import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/data/models/interview_model.dart';
import 'package:tkms_tagger/src/data/models/session_manifest_model.dart';
import 'package:tkms_tagger/src/data/repositories/interview_repository_impl.dart';
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/interview.dart';
import 'package:tkms_tagger/src/domain/entities/roi.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/entities/sync_event.dart';
import 'package:tkms_tagger/src/domain/entities/time_range.dart';
import 'package:tkms_tagger/src/domain/use_cases/interview_use_cases.dart';

import '../support/fakes.dart';

class _TinyAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(Uint8List.fromList(utf8.encode(key)));
}

void main() {
  late Directory root;
  late int answerNumber;
  setUp(() {
    root = Directory.systemTemp.createTempSync('tagger_test');
    answerNumber = 0;
  });
  tearDown(() => root.deleteSync(recursive: true));

  /// 앱을 새로 켠 것처럼 저장소부터 다시 만든다.
  Future<InterviewUseCases> openApp({String userId = 'engineer01'}) async {
    final useCases = InterviewUseCases(
      InterviewRepositoryImpl(root, assets: _TinyAssets()),
      FakeSettingsRepository(),
    );
    await useCases.open(userId: userId, userName: '이엔지니어');
    return useCases;
  }

  AnswerDraft draft({String interviewee = '김명장', String? question, String? replacedId, RecordMode mode = RecordMode.videoAudio}) {
    final file = File('${root.path}/temporary_${answerNumber++}.mp4')..writeAsStringSync('answer');
    return AnswerDraft(
      question: question ?? SourceFile.DEFAULT_QUESTION,
      interviewee: interviewee,
      range: TimeRange.of(1000, 5000, 60000),
      page: 1,
      rois: const [Roi(shape: RoiShape.rect, points: [RoiPoint(0.1, 0.2), RoiPoint(0.5, 0.6)])],
      mode: mode,
      temporaryPath: file.path,
      durationMs: 4000,
      syncEvents: const [SyncEvent(timeMs: 0, positionMs: 1000, isPlaying: true, rate: 1, roiCount: 1)],
      replacedAnnotationId: replacedId,
    );
  }

  Future<InterviewUseCases> openWithNewInterview() async {
    final app = await openApp();
    await app.createInterview([newFile('작업.mp4'), newFile('도면.pdf')]);
    await app.addInterviewee('김명장');
    return app;
  }

  test('여러 파일은 고른 순서대로 인터뷰 하나로 묶고, 읽지 못한 파일은 이름을 알려준다', () async {
    final app = await openApp();
    final failed = await app.createInterview([
      newFile('작업.mp4'),
      newFile('깨진파일.pdf', isReadable: false),
      newFile('모르는형식.zip'),
      newFile('사진.jpg', isCapturedInApp: true),
    ]);
    expect(failed, ['깨진파일.pdf', '모르는형식.zip']);
    expect(app.openInterview!.files.map((f) => f.name), ['작업.mp4', '사진.jpg']);
    expect(app.openInterview!.files.last.isCapturedInApp, isTrue);
    expect(app.interviews.first.id, app.openInterview!.id);
  });

  test('앱을 다시 켜도 인터뷰, 질문, 답변, 부위가 그대로 남는다', () async {
    final app = await openWithNewInterview();
    await app.addQuestion('왜 그렇게 하셨나요?');
    await app.setQuestionPosition(0, 15000);
    final saved = await app.saveAnswer(draft(question: '왜 그렇게 하셨나요?'));
    final id = app.openInterview!.id;

    final reopened = await openApp();
    final interview = reopened.findInterview(id)!;
    expect(InterviewModel.toJson(interview), InterviewModel.toJson(app.openInterview!));
    expect(interview.annotations.single.rois.single.points, const [RoiPoint(0.1, 0.2), RoiPoint(0.5, 0.6)]);
    expect(File(reopened.sourcePath(interview.files.first, interviewId: id)).existsSync(), isTrue);
    reopened.openInterviewWithId(id);
    expect(File(reopened.answerPath(saved)).existsSync(), isTrue);
  });

  test('저장하다 깨진 임시 파일이 있어도 마지막으로 저장한 내용을 연다', () async {
    final app = await openWithNewInterview();
    final id = app.openInterview!.id;
    final session = File('${root.path}/users/engineer01/sessions/$id/session.json');
    expect(session.existsSync(), isTrue);
    File('${session.path}.tmp').writeAsStringSync('{"id": "잘린');
    expect((await openApp()).findInterview(id)!.files, hasLength(2));
  });

  test('사용자마다 폴더를 나누어 서로의 파일이 보이지 않는다', () async {
    final first = await openWithNewInterview();
    final id = first.openInterview!.id;
    final second = await openApp(userId: 'engineer02');
    expect(second.findInterview(id), isNull);
    expect((await openApp()).findInterview(id), isNotNull);
  });

  test('파일 순서 바꾸기, 빼기, 실행 취소', () async {
    final app = await openWithNewInterview();
    final id = app.openInterview!.id;
    final [video, pdf] = app.openInterview!.files;
    await app.moveFileForward(pdf.id);
    expect(app.openInterview!.files.map((f) => f.id), [pdf.id, video.id]);
    app.selectFile(video.id);
    await app.removeFile(video.id);
    expect(app.openInterview!.files.map((f) => f.id), [pdf.id]);
    expect(app.currentFile!.id, pdf.id);
    expect(app.interviews.where((i) => i.files.first.id == video.id), hasLength(1));
    await app.undo();
    expect(app.findInterview(id)!.files.map((f) => f.id), [pdf.id, video.id]);
    expect(app.interviews.where((i) => i.files.any((f) => f.id == video.id)), hasLength(1));
    expect(File(app.sourcePath(video, interviewId: id)).existsSync(), isTrue);
  });

  test('답변이 있는 파일은 빼지 않고, 답변이 있는 답변자도 빼지 않는다', () async {
    final app = await openWithNewInterview();
    await app.saveAnswer(draft());
    await app.removeFile(app.currentFile!.id);
    expect(app.openInterview!.files, hasLength(2));
    expect(await app.toggleInterviewee('김명장'), isFalse);
    await app.deleteAnswer('TAG_01');
    expect(await app.toggleInterviewee('김명장'), isTrue);
    expect(app.openInterview!.info.interviewees, isEmpty);
  });

  test('다른 사람의 답변은 쌓고, 같은 사람이 다시 녹화하면 그 답변을 바꾼다', () async {
    final app = await openWithNewInterview();
    await app.addInterviewee('박명장');
    expect(app.openInterview!.info.interviewees, ['김명장', '박명장']);
    final first = await app.saveAnswer(draft());
    await app.saveAnswer(draft(interviewee: '박명장'));
    app.selectFile(app.openInterview!.files.last.id);
    await app.saveAnswer(draft());
    expect(app.openInterview!.annotations.map((a) => a.id), ['TAG_01', 'TAG_02', 'TAG_03']);

    app.selectFile(app.openInterview!.files.first.id);
    final again = await app.saveAnswer(draft());
    expect(again.id, first.id);
    expect(again.mediaFileName, isNot(first.mediaFileName));
    expect(app.openInterview!.annotations, hasLength(3));
    expect(File(app.answerPath(first)).existsSync(), isTrue, reason: '실행 취소를 위해 바로 지우지 않는다');
  });

  test('녹화 중 질문을 추가해도 기본 질문의 답변을 덮어쓰지 않는다', () async {
    final app = await openWithNewInterview();
    await app.saveAnswer(draft());
    final index = await app.addQuestionWhileRecording('손목은 어떻게 하나요?');
    expect(index, 1);
    expect(app.currentFile!.askedQuestions.map((q) => q.text), [SourceFile.DEFAULT_QUESTION, '손목은 어떻게 하나요?']);
    expect(app.currentFile!.firstUnansweredIndex, 1);
    expect(app.currentFile!.annotations, hasLength(1));
  });

  test('사람이 고친 자막은 STT 결과로 덮어쓰지 않는다', () async {
    final app = await openWithNewInterview();
    final answer = await app.saveAnswer(draft());
    await app.editTranscript(answer.id, '직접 고친 자막');
    await app.applyTranscript(app.openInterview!.id, answer.id, 'STT 결과');
    expect(app.openInterview!.annotations.single.transcript, '직접 고친 자막');
    expect(app.openInterview!.annotations.single.transcriptStatus, TranscriptStatus.done);
  });

  test('전송을 마친 인터뷰만 기기에서 원본을 지울 수 있다', () async {
    final app = await openWithNewInterview();
    final interview = app.openInterview!;
    final path = app.sourcePath(interview.files.first, interviewId: interview.id);
    await app.purgeSources(interview.id);
    expect(File(path).existsSync(), isTrue);
    await app.setStatus(interview.id, InterviewStatus.sent);
    await app.purgeSources(interview.id);
    expect(File(path).existsSync(), isFalse);
    expect(app.openInterview!.isDownloaded, isFalse);
  });

  test('서버로 보낼 세션 정보에서 모든 답변의 파일과 답변자를 찾을 수 있다', () async {
    final app = await openWithNewInterview();
    await app.addInterviewee('박명장');
    await app.saveAnswer(draft());
    await app.saveAnswer(draft(interviewee: '박명장', mode: RecordMode.audio));
    final json = SessionManifestModel.toJson(app.openInterview!, createdBy: 'engineer01', uploads: const []);
    final metadata = json['metadata'] as Map<String, dynamic>;
    final fileIds = [for (final f in json['source_files'] as List) (f as Map)['file_id']];
    final annotations = (json['tacit_annotations'] as List).cast<Map<String, dynamic>>();
    expect(metadata['interviewee'], '김명장');
    expect(metadata['interviewees'], ['김명장', '박명장']);
    expect(annotations.map((a) => a['interviewee']), ['김명장', '박명장']);
    expect(annotations.map((a) => a['annotation_id']).toSet(), hasLength(2));
    expect(annotations.every((a) => fileIds.contains(a['file_id'])), isTrue);
    expect(annotations.last['expert_response'], containsPair('record_type', 'AUDIO'));
    expect(annotations.first['timeline'], {'start_ms': 1000, 'end_ms': 5000});
    expect(jsonDecode(jsonEncode(json)), isA<Map<String, dynamic>>());
  });

  test('파일 없이 만든 인터뷰는 다시 켜도 남고, 준비한 질문은 처음 더한 파일로 옮겨진다', () async {
    var app = await openApp();
    await app.createEmptyInterview();
    final id = app.openInterview!.id;
    expect(app.openInterview!.info.title, startsWith('새 인터뷰 '));
    await app.addQuestion('무엇을 보고 판단하나요?');
    await app.addInterviewee('김명장');

    app = await openApp();
    app.openInterviewWithId(id);
    expect(app.openInterview!.files, isEmpty);
    expect((app.currentFile, app.currentFileIndex), (null, 0));
    expect(app.currentQuestions.single.text, '무엇을 보고 판단하나요?');

    await app.appendNewFiles([newFile('작업.mp4'), newFile('도면.pdf')]);
    final interview = app.openInterview!;
    expect(interview.files.map((f) => f.questions.length), [1, 0]);
    expect(interview.draftQuestions, isEmpty);
    expect(interview.info.title, '작업 외 1개');
    expect(interview.info.interviewees, ['김명장']);
  });

  test('태그가 든 이전 저장본도 연다', () async {
    final app = await openWithNewInterview();
    final json = InterviewModel.toJson(app.openInterview!)..remove('draft_questions');
    (json['info'] as Map<String, dynamic>)['tags'] = ['#6G용접'];
    final interview = InterviewModel.toDomain(json);
    expect(interview.files, hasLength(2));
    expect(interview.draftQuestions, isEmpty);
    final manifest = SessionManifestModel.toJson(interview, createdBy: 'engineer01', uploads: const []);
    expect((manifest['metadata'] as Map<String, dynamic>).containsKey('tags'), isFalse);
  });

  test('CARO 순서는 다시 켜도 남고 세션 정보로 보낸다. 이전 저장본은 빈 값으로 읽는다', () async {
    var app = await openWithNewInterview();
    final id = app.openInterview!.id;
    await app.addQuestion('무엇을 보나요?', caroOrder: 'CAR');
    await app.addQuestion('왜 그런가요?');
    app = await openApp();
    app.openInterviewWithId(id);
    expect(app.currentQuestions.map((q) => q.caroOrder), ['CAR', '']);
    final manifest = SessionManifestModel.toJson(app.openInterview!, createdBy: 'engineer01', uploads: const []);
    final sent = (manifest['expected_questions'] as List<Object?>).cast<Map<String, dynamic>>();
    expect(sent.take(2).map((q) => q['scope']), ['CAR', '']);

    final json = InterviewModel.toJson(app.openInterview!);
    for (final file in (json['files'] as List<Object?>).cast<Map<String, dynamic>>()) {
      for (final question in (file['questions'] as List<Object?>).cast<Map<String, dynamic>>()) {
        question.remove('caro_order');
      }
    }
    expect(InterviewModel.toDomain(json).files.first.questions.first.caroOrder, isEmpty);
  });
}
