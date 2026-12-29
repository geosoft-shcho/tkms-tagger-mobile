/// 인터뷰 목록을 거르는 기준
enum FilterField {
  type('형식'),
  interviewee('답변자'),
  interviewer('질문자'),
  date('날짜'),
  subject('주제'),
  job('작업'),
  caro('CARO 인과 범위');

  final String label;

  const FilterField(this.label);
}

/// 인터뷰 목록 조회 한 번의 조건. 같은 기준의 값은 하나라도, 다른 기준과 [query]는 모두 맞아야 한다.
class InterviewFilter {
  /// 값이 비어 있는 인터뷰를 찾는 값
  static const String UNASSIGNED = '';

  final String query;

  /// 고른 값이 없는 기준은 담지 않는다.
  final Map<FilterField, Set<String>> valuesByField;

  const InterviewFilter({this.query = '', this.valuesByField = const {}});

  int get valueCount => valuesByField.values.fold(0, (sum, values) => sum + values.length);

  bool contains(FilterField field, String value) => valuesByField[field]?.contains(value) ?? false;

  InterviewFilter withQuery(String query) => InterviewFilter(query: query, valuesByField: valuesByField);

  InterviewFilter withoutValues() => InterviewFilter(query: query);

  InterviewFilter toggle(FilterField field, String value) {
    final values = {...?valuesByField[field]};
    if (!values.remove(value)) values.add(value);
    return InterviewFilter(
      query: query,
      valuesByField: {
        for (final other in FilterField.values)
          if (other == field ? values : valuesByField[other] case final kept? when kept.isNotEmpty) other: kept,
      },
    );
  }
}
