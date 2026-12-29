# 인터뷰 필터에 CARO 인과 범위

## 목표
인터뷰 목록의 필터에서 C 조건, A 조치, R 근거, O 결과로 인터뷰를 찾는다.

## 먼저 읽을 것
1. `README.md` 목적 절
2. `.cursor/skills/apply-guidelines/SKILL.md` (가이드라인 저장소는 워킹 트리 밖에서 읽기만)
3. `lib/src/domain/entities/interview_filter.dart`, `lib/src/domain/use_cases/browse_use_cases.dart`, `lib/src/presentation/features/home/filter_widgets.dart`
4. 화면안 `docs/temp/wireframe/redesign.html`, 계약 `docs/prompts/2026-12/27_TKMS_Tagger_서버연동_API_목록.md` 12장

## 현재 상태
- 필터는 형식, 답변자, 질문자, 날짜, 주제, 작업이다. CARO는 질문마다 `caroOrder`로 저장되지만 찾을 수 없다.

## 바꿀 것
1. `FilterField.caro`: 인터뷰의 질문 하나라도 그 글자가 있으면 맞는다. 순서는 따지지 않는다. 파일 없이 준비한 질문도 본다.
2. 고를 수 있는 값은 C, A, R, O 순서로 늘 모두 보인다. CARO를 고른 질문이 하나도 없는 인터뷰는 `미지정`이다.
3. 여러 글자를 고르면 다른 조건처럼 하나라도 있으면 맞는다.
4. API 목록의 `InterviewFilter.scopes`, 화면안, 테스트, `docs/decisions.md`를 맞춘다.

## 유지할 것
- 다른 조건의 순서와 동작, 검색 대상, 표의 열

## 이번 작업에서 만들지 않음
- 순서까지 같은 것 찾기, 고른 글자를 모두 가진 것만 찾기, 목록에 CARO 표시

## 복잡한 코드 제거 및 금지
- 한 화면·한 동작을 위해 새 추상 계층, 전략, 팩토리, 제네릭 헬퍼를 만들지 않는다.
- 같은 역할의 위젯, ViewModel, UseCase, 화면 흐름이 있으면 그것을 쓴다.
- 이번 변경으로 쓰이지 않게 된 분기, 플래그, 래퍼, 죽은 코드는 제거한다.
- 조건 중첩과 모드 플래그 조합으로 경우를 늘리지 않는다.
- 호출을 한 겹 감싸기 위한 파일은 만들지 않는다. 파일 분리는 책임이 분명할 때만 한다.
- 새 상태관리, 새 디자인 시스템, 카드 UI를 도입하지 않는다.
- 프롬프트 범위 밖의 리팩터, 이름 정리, 스타일 통일을 끼워 넣지 않는다.

## 완료 확인
- `./scripts/agent_check.sh` 통과 (`dart analyze`), `flutter test` 전체 통과
- 폰과 태블릿의 가로·세로에서 글자 1.3배로도 필터 시트가 넘치지 않는다.
