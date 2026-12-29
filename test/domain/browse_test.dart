import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/data/datasources/local/sample_data.dart';
import 'package:tkms_tagger/src/domain/entities/interview_filter.dart';
import 'package:tkms_tagger/src/domain/entities/source_file.dart';
import 'package:tkms_tagger/src/domain/use_cases/browse_use_cases.dart';

void main() {
  final now = DateTime(2026, 12, 24, 14);
  final interviews = SampleData.create(now);
  const browse = BrowseUseCases();
  int found(Map<FilterField, Set<String>> values, {String query = ''}) =>
      browse.find(interviews, InterviewFilter(query: query, valuesByField: values), now: now).length;
  List<String> options(FilterField field) => browse.optionsOf(interviews, field, now: now);

  test('조건이 없으면 모두 최근 순으로 나오고, 날짜가 같으면 원래 순서를 지킨다', () {
    final all = browse.find(interviews, const InterviewFilter(), now: now);
    expect(all, hasLength(interviews.length));
    expect(all.first.id, interviews.first.id);
    for (var i = 1; i < all.length; i++) {
      expect(all[i].date.isAfter(all[i - 1].date), isFalse);
    }
  });

  test('여러 형식을 묶은 인터뷰는 든 형식마다 찾는다', () {
    expect(found({FilterField.type: {'동영상'}}), 6);
    expect(found({FilterField.type: {'PDF'}}), 3);
    expect(options(FilterField.type), unorderedEquals(['동영상', '이미지', 'PDF', '텍스트']));
  });

  test('같은 기준의 값은 하나라도, 다른 기준과 검색어는 모두 맞아야 한다', () {
    expect(found({FilterField.type: {'동영상', 'PDF'}}), 8);
    expect(found({FilterField.type: {'동영상'}, FilterField.interviewee: {'정명장'}}), 2);
    expect(found({FilterField.type: {'동영상'}, FilterField.interviewee: {'정명장'}}, query: '곡가공'), 1);
  });

  test('답변자가 여러 명이면 누구로도 찾는다', () {
    final first = interviews.first;
    final both = first.copyWith(info: first.info.copyWith(interviewees: ['가명장', '나명장']));
    for (final name in ['가명장', '나명장']) {
      final filter = InterviewFilter(valuesByField: {FilterField.interviewee: {name}});
      expect(browse.find([both], filter, now: now), hasLength(1));
    }
  });

  test('질문자, 주제, 작업으로 거르고 빈 값은 미지정으로 찾는다', () {
    expect(options(FilterField.interviewer), unorderedEquals(['이엔지니어', '최엔지니어']));
    expect(found({FilterField.subject: {'초층 처짐 방지'}}), 2);
    expect(found({FilterField.job: {InterviewFilter.UNASSIGNED}}), 1);
    expect(options(FilterField.job).last, InterviewFilter.UNASSIGNED);
  });

  test('오늘은 이번 주와 이번 달에도 든다', () {
    expect(options(FilterField.date), ['오늘', '이번 주', '2026년 12월', '2026년 11월']);
    expect(found({FilterField.date: {'오늘'}}), 4);
    expect(found({FilterField.date: {'이번 주'}}), 8);
    expect(found({FilterField.date: {'2026년 11월'}}), 5);
  });

  test('값을 다시 고르면 빠지고, 값을 지워도 검색어는 남는다', () {
    final filter = const InterviewFilter(query: '용접').toggle(FilterField.interviewee, '정명장').toggle(FilterField.type, 'PDF');
    expect(filter.valueCount, 2);
    expect(filter.toggle(FilterField.interviewee, '정명장').valuesByField.keys, [FilterField.type]);
    expect(filter.withoutValues().query, '용접');
    expect(filter.withoutValues().valueCount, 0);
  });

  test('묶인 다른 파일의 이름과 인물로도 찾는다', () {
    expect(found({}, query: '탱크용접_시공도면'), 1);
    expect(found({}, query: ' ex006 '), 2);
    expect(found({}, query: '정명장'), 3);
    expect(found({}, query: '없는 단어'), 0);
  });

  test('파일이 없는 인터뷰는 형식 미지정으로 찾는다', () {
    final empty = interviews.first.copyWith(files: const []);
    const filter = InterviewFilter(valuesByField: {FilterField.type: {InterviewFilter.UNASSIGNED}});
    expect(browse.find([...interviews.skip(1), empty], filter, now: now).single.id, empty.id);
  });

  test('CARO는 질문 하나라도 그 글자가 있으면 순서와 관계없이 찾는다', () {
    final file = interviews.first.files.first;
    final asked = interviews.first.copyWith(files: [
      file.copyWith(questions: const [ExpectedQuestion('가', caroOrder: 'RC'), ExpectedQuestion('나')]),
    ]);
    final drafted = interviews[1].copyWith(files: const [], draftQuestions: const [ExpectedQuestion('다', caroOrder: 'O')]);
    final all = [asked, drafted, interviews[2]];
    List<String> idsOf(Set<String> values) => [
          for (final interview in browse.find(all, InterviewFilter(valuesByField: {FilterField.caro: values}), now: now))
            interview.id,
        ];
    expect(idsOf({'C 조건'}), [asked.id]);
    expect(idsOf({'A 조치'}), isEmpty);
    expect(idsOf({'C 조건', 'O 결과'}), unorderedEquals([asked.id, drafted.id]));
    expect(idsOf({InterviewFilter.UNASSIGNED}), [interviews[2].id]);
    expect(browse.optionsOf(all, FilterField.caro, now: now), ['C 조건', 'A 조치', 'R 근거', 'O 결과', '']);
  });
}
