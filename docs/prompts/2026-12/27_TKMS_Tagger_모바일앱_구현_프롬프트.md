# TKMS Tagger 플러터 모바일 앱 구현

승인되면 이 문서를 `docs/prompts/2026-12/27_TKMS_Tagger_모바일앱_구현_프롬프트.md`로 그대로 저장하고, 그 문서를 기준으로 구현한다.

## Context
레포에는 기획서, 작업 프롬프트, 와이어프레임만 있고 `lib/main.dart`는 Flutter 기본 카운터 앱이다. 와이어프레임의 흐름(스플래시 → 로그인 → 파일 선택 → 인터뷰 준비 → 질문·녹화 → 확인·전송)을 실제 기기에서 끝까지 조작할 수 있는 앱으로 만든다. TKMS 서버는 아직 없으므로 조회는 Mock으로, 파일 전송은 로컬 TUS 서버로 검증한다.

## 결정 사항
| 항목 | 결정 | 근거 |
|---|---|---|
| 코드 구조 | 가이드라인의 `domain/data/presentation`, ViewModel, UseCase, Coordinator | 사용자 선택. 작업 프롬프트의 `lib/features`, "UseCase 금지"보다 우선 |
| 전송 | `background_downloader` TUS + Mac의 로컬 TUS 서버 | 사용자 선택 |
| 앱 식별자 | `com.example.tkms_tagger_mobile` 유지 | 사용자 선택 |
| 서버 조회(로그인, 목록, STT, 세션 상태, Ping) | repository 인터페이스 뒤 Mock, 화면에 "샘플" 표시 | 서버 미구현 |
| Connect RPC·protobuf | 패키지만 설치. `.proto` 초안은 `docs/design.md`에 두고 코드 생성과 호출은 하지 않음 | 서버 연동 보류 |
| 작업 프롬프트의 단계별 승인 | 와이어프레임은 승인된 것으로 보고, 설계 승인은 이 계획 승인으로 대신함 | 이번 구현 요청 |

## 먼저 읽을 것
1. `docs/temp/2026-12-24_TKMS_Tagger_Flutter_Prototype_Prompt.md` (이하 "명세". 화면 문구·규칙의 기준)
2. `docs/temp/wireframe/index.html` (배치와 동작의 기준)
3. `docs/temp/2026-12-22_TKMS_Tagger_Mobile_App.md` 3장 (JSON 필드)
4. `.cursor/skills/apply-guidelines/SKILL.md`. `README.md`는 Flutter 기본 문서라 목적 절이 없다

## 현재 상태 (확인한 사실)
- `lib/main.dart` 122줄, `test/widget_test.dart` 30줄: Flutter 기본 예제
- 명세의 `pubspec.yaml`은 레포 밖 사본에서 `pub get`과 Android 디버그 빌드에 성공했다. `camera_android_camerax`, `record_android`의 KGP 경고만 나온다
- `scripts/agent_check.sh`, `docs/decisions.md`, `docs/design.md`가 없다
- 에뮬레이터 `Medium_Phone_API_36.1`(1080×2400, 전면 카메라 emulated)이 있다. 태블릿 AVD와 iOS 시뮬레이터 런타임은 없다

## 바꿀 것

### 1. 프로젝트 기반
- `pubspec.yaml`: 명세 내용 그대로(패키지 이름 `tkms_tagger`). 자산 항목에 샘플 미디어 `assets/sample/`과 환경값 `.env`(로컬 서버 주소만, 비밀값 없음)를 추가한다
- 로고를 `assets/logo/`로 복사하고 앱 아이콘과 스플래시를 생성한다
- Android: `minSdk 24`, `allowBackup=false`, 카메라·마이크·인터넷 권한. **HTTP 허용은 디버그 매니페스트에만** 넣는다(로컬 TUS용)
- iOS: 권한 사유 문구, 최소 버전 14 이상, 방향 설정, `AppDelegate.swift`에 `BDPlugin` 연결
- `scripts/agent_check.sh`: `dart analyze`와 인자로 받은 테스트 실행
- `scripts/tus_server/`: 로컬 검증용 TUS 1.0.0 서버. 표준 라이브러리만 쓰고 끊김, 지연, 응답 유실, `410`, `415`를 켜고 끌 수 있다

### 2. 코드 배치 (`lib/src/`)
- `domain/entities`: Interview(1) : SourceFile(N), ExpectedQuestion, Annotation, Roi, SyncEvent, NetCondition. 순수 Dart
- `domain/repositories`: Auth, Interview, Media, Transcription, Transfer, Settings
- `domain/use_cases`: 기능 단위로 묶는다(인증, 인터뷰 편집, 답변 저장, 전송, 그룹·검색). 호출만 전달하는 파일을 메서드마다 만들지 않는다
- `data`: 세션 JSON 저장(임시 파일에 쓰고 이름 변경), Mock 원격 데이터소스, TUS 전송, 보안 저장소
- `presentation/core/widgets`: `AppHeader`, `BottomNav`, `IconAction`, `AccordionList`, `MediaFrame`, `FileSwitcher`, `NetBanner`
- `presentation/features`: `splash`, `auth`, `home`, `metadata`, `studio`, `replay`. 화면당 ViewModel 1개
- `presentation/navigation/app_coordinator.dart`: go_router, 로그인 `redirect`, `StatefulShellRoute.indexedStack`

### 3. 구현 순서 (단계마다 분석·테스트를 통과하고 앱이 실행되는 상태 유지)
1. 기반, 테마, 공통 위젯, 모델, 샘플 데이터, 로그인 유지, 화면 뼈대
2. 기기 보관, TUS 전송, `NetMonitor`, 디버그용 `상황 바꾸기`, 로컬 TUS 서버
3. 파일 선택: 인터뷰 카드, 6종 그룹, 검색, 여러 개 선택, 기기 파일·촬영·서버 추가
4. 인터뷰 준비: 파일 전환, 미리보기, 예상 질문과 위치 연결, 공통 정보
5. 질문·녹화: 뷰어 4종, 구간, 부위, 카메라·음성 녹화, 답변자 여러 명
6. 확인·전송: 아코디언, 동기화 재생, 자막 수정, 보내기, JSON 보기
7. 예외 상태, 태블릿 배치, 동영상 가로 전체 화면

### 4. 문서
- `docs/design.md`: 구조, 상태 전이, 저장 구조, `.proto` 초안
- `docs/decisions.md`: 명세와 다르게 한 점, 서버 팀·보안 담당자 확인 항목
- `README.md`: 실행 방법과 로컬 TUS 서버 사용법

## 유지할 것
- `docs/temp/`의 원본 문서와 와이어프레임, `.cursor/`, 앱 식별자
- `web`, `linux`, `macos`, `windows` 폴더 (지원 대상은 아니지만 지우지 않는다)

## 이번 작업에서 만들지 않음
- 실제 TKMS 서버 연동, Connect RPC 호출, protobuf 코드 생성
- AI 추천·자동 태깅, 태깅 방식 선택, 회원가입, 웹 지원
- 커밋과 푸시 (요청하면 진행)

## 복잡한 코드 제거 및 금지
- 한 화면·한 동작을 위해 새 추상 계층, 전략, 팩토리, 제네릭 헬퍼를 만들지 않는다.
- 같은 역할의 위젯, ViewModel, UseCase, 화면 흐름이 있으면 그것을 쓴다.
- 이번 변경으로 쓰이지 않게 된 분기, 플래그, 래퍼, 죽은 코드는 제거한다.
- 조건 중첩과 모드 플래그 조합으로 경우를 늘리지 않는다.
- 호출을 한 겹 감싸기 위한 파일은 만들지 않는다. 파일 분리는 책임이 분명할 때만 한다.
- 새 상태관리, 새 디자인 시스템, 카드 UI를 도입하지 않는다. (명세가 정한 `fluent_ui`, `provider`, 인터뷰 카드는 예외)
- 프롬프트 범위 밖의 리팩터, 이름 정리, 스타일 통일을 끼워 넣지 않는다.

## 완료 확인
1. **정적 검사**: `./scripts/agent_check.sh` 통과, `flutter analyze` 0건
2. **자동 테스트**: 명세 4단계의 필수 테스트. 도메인 로직(그룹, ROI 좌표, 구간, 답변자, 파일 묶기, `NetCondition`, JSON 왕복), 저장 복구, 위젯(4개 화면 × 통신 상황 8가지), 배치(6가지 크기 × 글자 1.3배, 가로 3가지)
3. **로컬 TUS**: 업로드 중 끊김 후 이어 올리기, 중복 방지, `410` 재업로드, `415` 실패 표시
4. **Android 에뮬레이터** (`Medium_Phone_API_36.1`, 서버 주소 `10.0.2.2`)
   - 로그인 → 파일 선택 → 준비 → 답변 2개 이상 녹화 → 재생 → 전송 완료를 화면 캡처로 확인
   - 비행기 모드에서 녹화·전송 예약 후, 연결하면 자동 전송되는지 확인
   - 앱을 종료했다 다시 열어 로그인과 답변이 남는지, 카메라 권한을 거부하면 안내가 나오는지 확인
   - 태블릿 배치는 에뮬레이터 화면 크기를 임시로 바꿔 확인하고 되돌린다
5. **결과 보고**: 명세의 완료 기준별로 통과, 실패, 미확인을 나눠 적는다

**이번에 확인할 수 없는 것**: iOS 실행(시뮬레이터 런타임 없음), 실기기의 카메라·마이크 품질과 녹화·재생 동시 성능, 제조사별 절전 상태의 백그라운드 전송. 미확인으로 보고한다.
