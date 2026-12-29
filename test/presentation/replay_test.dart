import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/data/datasources/local/sample_data.dart';
import 'package:tkms_tagger/src/domain/entities/annotation.dart';
import 'package:tkms_tagger/src/domain/entities/interview.dart';
import 'package:tkms_tagger/src/domain/entities/net_condition.dart';
import 'package:tkms_tagger/src/domain/repositories/auth_repository.dart';
import 'package:tkms_tagger/src/presentation/core/widgets/accordion_list.dart';
import 'package:tkms_tagger/src/presentation/features/replay/replay_view.dart';
import 'package:tkms_tagger/src/presentation/features/replay/replay_view_model.dart';
import 'package:tkms_tagger/src/presentation/navigation/app_coordinator.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

/// 첫 파일에 답변 [count]개가 있는 샘플
FakeInterviewRepository repositoryWithAnswers(int count) {
  final samples = SampleData.create(DateTime(2026, 12, 24, 14));
  return FakeInterviewRepository(interviews: [
    for (final interview in samples)
      if (interview.id != BUNDLE_ID)
        interview
      else
        interview.copyWith(
          status: InterviewStatus.tagging,
          files: [
            interview.files.first.copyWith(annotations: [
              for (var i = 1; i <= count; i++)
                Annotation(
                  id: 'TAG_${'$i'.padLeft(2, '0')}',
                  question: '질문 $i',
                  interviewee: '정명장',
                  startMs: 1000,
                  endMs: 5000,
                  page: 1,
                  rois: const [],
                  mode: RecordMode.videoAudio,
                  mediaFileName: 'answer_$i.mp4',
                  durationMs: 4000,
                  syncEvents: const [],
                ),
            ]),
            ...interview.files.skip(1),
          ],
        ),
  ]);
}

void main() {
  const tall = Size(412, 2400);
  ReplayViewModel replayOf(AppHarness app) => app.viewModel(ReplayView);
  Finder header(int number) => find.textContaining('질문 $number', findRichText: true).first;

  Future<void> openReplay(AppHarness app) async {
    await app.start(size: tall);
    await app.open(AppStep.replay);
  }

  appTest('답변이 20개여도 하나만 펼치고 재생기는 2개를 넘지 않는다', (app) async {
    await openReplay(app);
    final ids = [for (final a in app.interviewUseCases.openInterview!.annotations) a.id];
    for (final id in [ids[4], ids[19], ids[0]]) {
      final list = find.byType(AccordionList).evaluate().first.widget as AccordionList;
      if (list.openId != id) list.onToggle(id);
      await app.settle();
      final openIds = {
        for (final element in find.byType(AccordionList).evaluate()) ?(element.widget as AccordionList).openId,
      };
      expect(openIds, {id});
      expect(FakePlayer.openPlayers.length, lessThanOrEqualTo(2));
    }
  }, interviews: () => repositoryWithAnswers(20));

  appTest('함께 재생하다 접으면 멈추고 재생기를 정리한다', (app) async {
    await openReplay(app);
    final list = find.byType(AccordionList).evaluate().first.widget as AccordionList;
    if (list.openId == null) await app.tap(header(1));
    await app.tapNamed('원본과 답변 함께 재생');
    expect(FakePlayer.openPlayers.where((p) => p.isPlaying), isNotEmpty);
    (find.byType(AccordionList).evaluate().first.widget as AccordionList).onToggle('TAG_01');
    await app.settle();
    expect(FakePlayer.openPlayers, isEmpty);
  }, interviews: () => repositoryWithAnswers(2));

  appTest('펼침 상태를 화면 읽기 프로그램에 알린다', (app) async {
    final semantics = app.tester.ensureSemantics();
    await openReplay(app);
    final openCount = find.byWidgetPredicate((w) => w is Semantics && w.properties.expanded == true).evaluate().length;
    expect(openCount, lessThanOrEqualTo(1));
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.expanded == false), findsWidgets);
    semantics.dispose();
  }, interviews: () => repositoryWithAnswers(3));

  appTest('답변을 지우고 실행 취소하면 돌아온다', (app) async {
    await openReplay(app);
    if (find.text('삭제').evaluate().isEmpty) await app.tap(header(1));
    await app.tapText('삭제');
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(1));
    await app.interviewUseCases.undo();
    await app.settle();
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(2));
  }, interviews: () => repositoryWithAnswers(2));

  appTest('다시 녹화는 그 답변의 구간과 답변자를 불러온 녹화 화면으로 간다', (app) async {
    await openReplay(app);
    if (find.text('다시 녹화').evaluate().isEmpty) await app.tap(header(1));
    await app.tapText('다시 녹화');
    expect(app.coordinator.currentStep.value, AppStep.studio);
    await app.record();
    expect(app.interviewUseCases.openInterview!.annotations, hasLength(2));
  }, interviews: () => repositoryWithAnswers(2));

  appTest('보내기 전에 빠진 답변을 알려주고, 모두 도착하면 마친다', (app) async {
    await openReplay(app);
    await app.tapText('TKMS로 보내기');
    expect(find.text('답변이 없는 파일이 2개 있습니다.'), findsOneWidget);
    await app.tapText('보내기');
    expect(find.text('보내는 중'), findsOneWidget);
    app.transfer.finish((_) => true);
    await app.settle();
    expect(find.text('전송을 마쳤습니다'), findsOneWidget);
    await app.tapNamed('닫기');
    expect(replayOf(app).interview!.status, InterviewStatus.sent);
    expect(find.text('수정본 다시 보내기'), findsOneWidget);
  }, interviews: () => repositoryWithAnswers(2));

  appTest('끊긴 동안에는 전송을 예약한다', (app) async {
    await openReplay(app);
    await app.causeCondition(NetCondition.offline);
    await app.tapText('전송 예약하기');
    await app.tap(find.text('전송 예약하기').last);
    expect(find.text('전송을 예약했습니다'), findsOneWidget);
    expect(app.interviewUseCases.openInterview!.status, InterviewStatus.queued);
  }, interviews: () => repositoryWithAnswers(2));

  appTest('로그인이 만료되면 보내기 전에만 다시 로그인하게 한다', (app) async {
    app.auth.refreshResult = RefreshResult.rejected;
    await openReplay(app);
    await app.tapText('TKMS로 보내기');
    if (find.text('다시 로그인해 주세요').evaluate().isEmpty) await app.tapText('보내기');
    expect(find.text('다시 로그인해 주세요'), findsOneWidget);
    expect(app.transfer.uploads.where((u) => u.key.contains('manifest')), isEmpty);
  }, interviews: () => repositoryWithAnswers(2));

  appTest('답변 없는 질문을 누르면 그 질문을 녹화하러 간다', (app) async {
    await openReplay(app);
    final file = app.interviewUseCases.openInterview!.files[2];
    await app.tapText(file.askedQuestions.first.text);
    expect(app.coordinator.currentStep.value, AppStep.studio);
    expect(app.interviewUseCases.currentFile!.id, file.id);
  }, interviews: () => repositoryWithAnswers(2));
}
