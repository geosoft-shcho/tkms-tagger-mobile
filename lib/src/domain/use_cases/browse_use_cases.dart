import '../entities/interview.dart';

enum GroupBy {
  category('형식'),
  tag('태그'),
  person('인물'),
  date('날짜'),
  subject('주제'),
  job('작업');

  final String label;

  const GroupBy(this.label);
}

enum PersonRole { interviewee, interviewer }

/// 파일 선택 화면의 그룹과 검색. 목록의 한 줄은 인터뷰 하나다.
class BrowseUseCases {
  static const String UNASSIGNED = '미지정';
  static const String MIXED_TYPES = '여러 형식';

  const BrowseUseCases();

  Map<String, List<Interview>> group(
    List<Interview> interviews, {
    required GroupBy by,
    required DateTime now,
    PersonRole role = PersonRole.interviewee,
  }) {
    final interviewsByGroup = <String, List<Interview>>{};
    for (final interview in interviews) {
      for (final key in _keysOf(interview, by, role, now)) {
        (interviewsByGroup[key.isEmpty ? UNASSIGNED : key] ??= []).add(interview);
      }
    }
    return interviewsByGroup;
  }

  List<Interview> search(List<Interview> interviews, String query) {
    final keyword = query.trim().toLowerCase();
    if (keyword.isEmpty) return interviews;
    return [
      for (final interview in interviews)
        if (_searchTextOf(interview).contains(keyword)) interview,
    ];
  }

  List<String> _keysOf(Interview interview, GroupBy by, PersonRole role, DateTime now) {
    final info = interview.info;
    switch (by) {
      case GroupBy.category:
        final types = {for (final file in interview.files) file.type};
        return [types.length > 1 ? MIXED_TYPES : types.first.label];
      case GroupBy.tag:
        return info.tags.isEmpty ? [''] : info.tags;
      case GroupBy.person:
        return [role == PersonRole.interviewer ? info.interviewer : info.interviewees.firstOrNull ?? ''];
      case GroupBy.date:
        return [_dateGroupOf(interview.interviewedAt ?? interview.preparedAt, now)];
      case GroupBy.subject:
        return [info.subject];
      case GroupBy.job:
        return [info.job];
    }
  }

  /// 오늘, 이번 주(월요일부터), 그 전은 월별
  String _dateGroupOf(DateTime date, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (!day.isBefore(today)) return '오늘';
    if (!day.isBefore(DateTime(now.year, now.month, now.day - (now.weekday - 1)))) return '이번 주';
    return '${date.year}년 ${date.month}월';
  }

  String _searchTextOf(Interview interview) {
    final info = interview.info;
    return [
      info.title,
      info.interviewer,
      ...info.interviewees,
      ...info.tags,
      info.subject,
      for (final file in interview.files) file.name,
    ].join(' ').toLowerCase();
  }
}
