import '../entities/interview.dart';
import '../entities/interview_filter.dart';
import '../entities/source_file.dart';

/// 인터뷰 목록 조회. 조건은 모두 [InterviewFilter] 하나로 받는다.
class BrowseUseCases {
  const BrowseUseCases();

  /// [filter]에 맞는 인터뷰를 최근 순으로 준다. 날짜가 같으면 원래 순서를 지킨다.
  List<Interview> find(List<Interview> interviews, InterviewFilter filter, {required DateTime now}) {
    final keyword = filter.query.trim().toLowerCase();
    final found = [
      for (final interview in interviews)
        if (_searchTextOf(interview).contains(keyword) && _matches(interview, filter, now)) interview,
    ];
    final orders = {for (final (index, interview) in found.indexed) interview.id: index};
    return found
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : orders[a.id]!.compareTo(orders[b.id]!);
      });
  }

  /// [field]에서 고를 수 있는 값. 날짜는 최근 순, CARO는 늘 네 글자 모두, 나머지는 많이 쓴 순이고 미지정은 끝에 둔다.
  List<String> optionsOf(List<Interview> interviews, FilterField field, {required DateTime now}) {
    final countsByValue = <String, int>{};
    for (final interview in find(interviews, const InterviewFilter(), now: now)) {
      for (final value in _valuesOf(interview, field, now)) {
        countsByValue[value] = (countsByValue[value] ?? 0) + 1;
      }
    }
    final options = countsByValue.keys.toList();
    if (field == FilterField.date) return options;
    if (field == FilterField.caro) {
      return [
        for (final code in CaroCode.values) code.title,
        if (options.contains(InterviewFilter.UNASSIGNED)) InterviewFilter.UNASSIGNED,
      ];
    }
    final orders = {for (final (index, option) in options.indexed) option: index};
    return options
      ..sort((a, b) {
        if (a == InterviewFilter.UNASSIGNED) return 1;
        if (b == InterviewFilter.UNASSIGNED) return -1;
        final byCount = countsByValue[b]!.compareTo(countsByValue[a]!);
        return byCount != 0 ? byCount : orders[a]!.compareTo(orders[b]!);
      });
  }

  bool _matches(Interview interview, InterviewFilter filter, DateTime now) =>
      filter.valuesByField.entries.every((entry) => _valuesOf(interview, entry.key, now).any(entry.value.contains));

  Set<String> _valuesOf(Interview interview, FilterField field, DateTime now) {
    final info = interview.info;
    final values = switch (field) {
      FilterField.type => [for (final file in interview.files) file.type.label],
      FilterField.interviewee => info.interviewees,
      FilterField.interviewer => [info.interviewer],
      FilterField.date => _periodsOf(interview.date, now),
      FilterField.subject => [info.subject],
      FilterField.job => [info.job],
      FilterField.caro => _caroTitlesOf(interview),
    };
    return values.isEmpty ? const {InterviewFilter.UNASSIGNED} : values.toSet();
  }

  /// 질문 하나라도 고른 CARO 글자. 순서는 따지지 않는다.
  List<String> _caroTitlesOf(Interview interview) {
    final orders = [
      for (final question in interview.draftQuestions) question.caroOrder,
      for (final file in interview.files)
        for (final question in file.questions) question.caroOrder,
    ];
    return [
      for (final code in CaroCode.values)
        if (orders.any((order) => order.contains(code.letter))) code.title,
    ];
  }

  /// 날짜가 드는 기간. 오늘은 이번 주(월요일부터)와 이번 달에도 든다.
  List<String> _periodsOf(DateTime date, DateTime now) => [
        if (!date.isBefore(DateTime(now.year, now.month, now.day))) '오늘',
        if (!date.isBefore(DateTime(now.year, now.month, now.day - (now.weekday - 1)))) '이번 주',
        '${date.year}년 ${date.month}월',
      ];

  String _searchTextOf(Interview interview) {
    final info = interview.info;
    return [
      info.title,
      info.interviewer,
      ...info.interviewees,
      info.subject,
      for (final file in interview.files) file.name,
    ].join(' ').toLowerCase();
  }
}
