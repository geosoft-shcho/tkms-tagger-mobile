import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/interview.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/entities/time_range.dart';
import 'package:tkms_tagger/src/domain/entities/upload.dart';
import 'package:tkms_tagger/src/domain/use_cases/interview_use_cases.dart';
import 'package:tkms_tagger/src/domain/use_cases/transfer_use_cases.dart';

import '../support/fakes.dart';

void main() {
  late FakeTransferRepository repository;
  late FakeTranscriptionRepository transcription;
  late InterviewUseCases interviews;
  late TransferUseCases transfer;

  setUp(() async {
    repository = FakeTransferRepository();
    transcription = FakeTranscriptionRepository();
    interviews = InterviewUseCases(FakeInterviewRepository(), FakeSettingsRepository());
    transfer = TransferUseCases(repository, transcription, FakeMediaRepository(), interviews);
    await interviews.open(userId: 'engineer01', userName: '이엔지니어');
    await transfer.open('engineer01');
    await interviews.createInterview([newFile('작업.mp4'), newFile('도면.pdf')]);
    await interviews.addInterviewee('김명장');
    await interviews.saveAnswer(AnswerDraft(
      question: SourceFile.DEFAULT_QUESTION,
      interviewee: '김명장',
      range: TimeRange.of(0, 1000, 60000),
      page: 1,
      rois: const [],
      mode: RecordMode.videoAudio,
      temporaryPath: '/fake/a.mp4',
      durationMs: 1000,
      syncEvents: const [],
    ));
  });

  Interview current() => interviews.openInterview!;

  test('세션 정보와 모든 파일이 도착해야 전송 완료다', () async {
    await transfer.send(current().id);
    expect(current().status, InterviewStatus.queued);
    expect(transfer.uploadsOf(current()), hasLength(4));
    repository.finish((u) => u.kind != UploadKind.source);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.queued);
    repository.finish((_) => true);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.sent);
  });

  test('답변이 세션 정보보다 먼저 도착해도 상태가 바뀌지 않는다', () async {
    await transfer.uploadAnswers(current());
    repository.finish((_) => true);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.tagging);
    expect(current().annotations.single.transcript, '샘플 자막 TAG_01');
  });

  test('일부 파일만 거부돼도 전송 실패이고, 다시 보내면 이어진다', () async {
    await transfer.send(current().id);
    repository.finish((u) => u.kind == UploadKind.source, UploadStatus.rejected);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.failed);
    await transfer.send(current().id);
    expect(current().revision, 2);
    repository.finish((_) => true);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.sent);
  });

  test('답변을 저장하거나 보내기를 누른 직후 꺼져도, 다시 열면 전송을 등록한다', () async {
    expect(repository.uploads, isEmpty);
    await transfer.open('engineer01');
    expect(repository.uploads.map((u) => u.kind), [UploadKind.answer]);
    await interviews.setStatus(current().id, InterviewStatus.queued, revision: 1);
    await transfer.open('engineer01');
    expect(repository.uploads, hasLength(4));
    repository.finish((_) => true);
    await pumpEventQueue();
    expect(current().status, InterviewStatus.sent);
  });

  test('같은 파일을 두 번 등록하지 않는다', () async {
    await transfer.uploadSources(current());
    await transfer.uploadAnswers(current());
    final ids = {for (final upload in repository.uploads) upload.uploadId};
    await transfer.uploadSources(current());
    await transfer.uploadAnswers(current());
    expect({for (final upload in repository.uploads) upload.uploadId}, ids);
  });

  test('자막을 만들지 못하면 실패로 표시한다', () async {
    transcription.canTranscribe = false;
    await transfer.uploadAnswers(current());
    repository.finish((_) => true);
    await pumpEventQueue();
    expect(current().annotations.single.transcriptStatus, TranscriptStatus.failed);
  });

  test('지운 답변의 남은 전송을 거둔다', () async {
    await transfer.uploadAnswers(current());
    await interviews.deleteAnswer('TAG_01');
    await transfer.discardOrphans();
    expect(repository.uploads.where((u) => u.kind == UploadKind.answer), isEmpty);
  });
}
