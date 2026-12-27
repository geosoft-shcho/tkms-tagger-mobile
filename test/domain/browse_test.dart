import 'package:flutter_test/flutter_test.dart';
import 'package:tkms_tagger/src/data/datasources/local/sample_data.dart';
import 'package:tkms_tagger/src/domain/use_cases/browse_use_cases.dart';

void main() {
  final now = DateTime(2026, 12, 24, 14);
  final interviews = SampleData.create(now);
  const browse = BrowseUseCases();
  Map<String, int> count(GroupBy by, [PersonRole role = PersonRole.interviewee]) => browse
      .group(interviews, by: by, now: now, role: role)
      .map((key, value) => MapEntry(key, value.length));

  test('형식으로 묶으면 여러 형식을 묶은 인터뷰는 따로 모인다', () {
    expect(count(GroupBy.category), {'여러 형식': 1, '동영상': 5, '이미지': 3, 'PDF': 2, '텍스트': 2});
  });

  test('태그가 여러 개면 태그마다 보이고, 없으면 미지정이다', () {
    final counts = count(GroupBy.tag);
    expect(counts['#변형'], 2);
    expect(counts['미지정'], 1);
  });

  test('인물은 답변자별과 질문자별로 묶는다', () {
    expect(count(GroupBy.person)['김명장'], 2);
    expect(count(GroupBy.person, PersonRole.interviewer).keys, containsAll(['이엔지니어', '최엔지니어']));
  });

  test('날짜는 오늘, 이번 주, 월별로 묶는다', () {
    expect(count(GroupBy.date).keys, containsAll(['오늘', '이번 주', '2026년 11월']));
  });

  test('주제와 작업 번호로 묶는다', () {
    expect(count(GroupBy.subject)['초층 처짐 방지'], 2);
    expect(count(GroupBy.job)['미지정'], 1);
  });

  test('묶인 다른 파일의 이름, 태그, 인물로도 찾는다', () {
    int found(String query) => browse.search(interviews, query).length;
    expect(found('탱크용접_시공도면'), 1);
    expect(found(' ex006 '), 2);
    expect(found('정명장'), 3);
    expect(found('없는 단어'), 0);
    expect(found(''), interviews.length);
  });
}
