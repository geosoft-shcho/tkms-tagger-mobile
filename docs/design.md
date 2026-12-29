# TKMS Tagger 모바일 앱 설계

화면 문구와 규칙은 `docs/temp/2026-12-24_TKMS_Tagger_Flutter_Prototype_Prompt.md`(명세)와 `docs/temp/wireframe/index.html`이 기준이다. 이 문서는 코드가 그 규칙을 어떻게 지키는지 적는다. 명세와 다르게 한 점은 `docs/decisions.md`에 있다.

## 폴더 구조

```
lib/src/
  domain/        순수 Dart. entities, repositories(인터페이스), use_cases
  data/          repositories(구현), models(JSON), datasources(local 파일, remote Mock 서버)
  presentation/
    core/        di, themes, media(재생·녹화), widgets(공통)
    features/    splash, auth, home, metadata, studio, replay, add_files
    navigation/  app_router(go_router), app_coordinator(화면 이동)
```

- 화면마다 ViewModel이 하나 있고, ViewModel은 UseCase만 부른다. 화면 이동은 `AppCoordinator`가 맡는다.
- 화면이 함께 쓰는 상태는 UseCase가 가진다. 인터뷰 목록과 열어 둔 인터뷰는 `InterviewUseCases`, 전송은 `TransferUseCases`, 통신 상황은 `NetworkUseCases`다. 바뀌면 `Observable`로 알리고 ViewModel이 화면을 다시 그린다. 목록은 `InterviewFilter` 하나를 받는 `BrowseUseCases.find`로만 조회한다.
- 메뉴는 `인터뷰 / 전송 / 내 정보` 3개(`AppMenu`)이고, 업무 화면 4개(`AppStep`)는 모두 인터뷰에 든다. 전송이나 내 정보에서 인터뷰로 돌아오면 `AppCoordinator`가 보던 업무 화면을 연다. 두 화면은 앱 전체 상태만 보여주므로 `AppViewModel`을 쓴다.
- 업무 화면 4개와 전송, 내 정보는 `StatefulShellRoute.indexedStack`이라 오가도 입력이 남는다. 화면을 떠나면 `StepViewModel.didLeave`에서 재생기와 카메라를 놓는다.
- 서버를 붙일 때는 `core/di/dependencies.dart`의 `registerRepositories`에서 구현만 바꾼다.

## 공통 컴포넌트

| 컴포넌트 | 역할 |
|---|---|
| `ScreenFrame` | 로그인한 뒤 모든 화면의 틀. 상단, 단계 탭, 통신 띠, 본문, 강조 버튼, 앱 메뉴. 녹화 중에는 상단과 탭 대신 녹화 시간 줄을 둔다 |
| `AppMenuBar` | 앱 메뉴. 세로는 아래, 가로는 왼쪽에 둔다. 녹화 중에는 흐리게 두고 누를 수 없으며, 글자를 입력하는 동안 아래 메뉴는 숨긴다. 전송의 숫자는 다 보내지 못한 인터뷰 수이고, 실패가 있으면 빨강이다 |
| `AppHeader`, `InterviewHeader`, `StepTabs` | 목록·전송·내 정보의 상단(로고, 이름), 인터뷰의 상단(목록으로, 제목, 메뉴)과 `준비 / 녹화 / 확인·전송` 탭. 가로로 든 폰에서는 제목과 탭이 한 줄이다 |
| `MediaFrame` | 동영상·PDF·이미지·텍스트 뷰어. 원본 비율을 지키고 부위를 콘텐츠 기준 0~1 좌표로 그린다 |
| `EmptySource` | 파일이 없는 인터뷰의 원본 자리. 준비와 녹화 화면이 `MediaFrame`과 같은 크기로 쓴다 |
| `CaroPicker` | 질문에 붙이는 CARO 인과 범위(C 조건, A 조치, R 근거, O 결과) 버튼, 뜻 펼치기, 누른 순서의 미리보기. 질문 추가 시트(준비, 녹화)와 준비 화면의 질문 고치기가 함께 쓴다 |
| `MicrophoneDialog` | 음성만 녹음할 마이크를 고르는 창. 마이크 권한을 받은 뒤에만 연다 |
| `ScreenFooter` | 화면 아래의 안내, 보조 버튼, 강조 버튼. 가로로 든 폰에서는 한 줄에 둔다 |
| `OrientationGuard` | 녹화 중 방향 고정과 동영상 가로 전체 화면. 그 밖에는 모든 방향을 허용한다 |
| `AccordionList` | 하나만 펼쳐지는 답변 목록 |
| `FileSwitcher`, `SwipeArea` | 준비와 녹화 화면의 파일 전환 줄, 그리고 미리보기·원본·질문 카드를 밀어 넘기기 |
| `PlaybackRow`, `PageActions` | 재생 버튼·막대·시간 한 줄, 문서의 쪽 넘기기 한 줄 |
| `PickerButton`, `RowButton`, `LinkButton` | 지금 값을 보여주고 시트나 도구를 여는 버튼, 제목과 설명이 있는 목록 한 줄, 카드 제목 옆 글자 버튼 |
| `interview_edit/` | 준비·녹화·확인·전송 어디서나 여는 인터뷰 메뉴, 정보, 파일 편집 시트 |
| `IconAction`, `ToolRow` | 이름 있는 아이콘 버튼(48dp 이상)과 폭을 나눠 갖는 한 줄 |
| `NetBanner` | 통신 띠. 정상이면 아무것도 그리지 않는다. 누르면 전송으로 간다 |
| `buildCardRows` | 전송의 카드를 폭에 맞춰 1~3열로 놓는다 |
| `InterviewTable` | 인터뷰 목록의 표. 폰 세로는 이름·상태, 폭 600 이상은 답변자·날짜, 태블릿의 폭 840 이상은 주제 열을 더 보인다 |
| `SurfaceCard` | 내용을 묶는 면. 카드 모양은 여기서만 정한다 |
| `StatusBadge` | 상태를 아이콘, 글자, 옅은 바탕으로 함께 보여준다 |
| `AppDialog` | 세로로 든 폰은 아래에서 올라오는 시트, 그 밖에는 가운데 창. `footer`는 내용을 스크롤해도 아래에 남는다 |

## 웹 개발용 실행

대상은 iOS와 Android이고, 웹은 개발 중 확인에만 쓴다. 화면, ViewModel, UseCase, 저장소 코드는 기기와 같고 아래만 다르다.

| 다른 점 | 웹 | 위치 |
|---|---|---|
| 파일 저장 | `IOOverrides`로 `dart:io`의 파일을 메모리에 둔다 | `data/datasources/local/web_storage.dart` |
| 전송 | 탭이 열려 있는 동안 직접 TUS로 올린다 | `WebUploadClient` (`data/datasources/remote/upload_client.dart`) |
| 재생과 녹화 | 메모리 파일과 브라우저 주소(`blob:`)를 서로 바꾼다. 영상 답변은 WebM이다 | `presentation/core/media/web_media.dart` |
| 화면 틀 | 폭 600 이상인 창에서 폰·태블릿 크기로 보여주고, 앱이 정한 방향을 따라 돈다 | `presentation/core/preview/` |

로컬 TUS 서버는 `localhost`와 `127.0.0.1`에서 연 웹만 허용한다(CORS).

## 디자인 시스템

색, 글자, 크기는 `core/themes/app_theme.dart`에만 둔다. 화면과 위젯에는 `Color(0x…)`와 `fontSize:`를 직접 쓰지 않는다. 시작 화면의 배경 `#111111`만 예외다(운영체제가 그리는 시작 화면과 같아야 한다).

| 역할 (`AppPalette`) | 밝은 화면 | 어두운 화면 | 쓰는 곳 |
|---|---|---|---|
| `canvas` / `surface` | `#F4F6F9` / `#FFFFFF` | `#14171B` / `#1C1F24` | 화면 바탕 / 카드, 상단, 대화상자 |
| `ink` / `sub` | `#17202C` / `#556070` | `#E8EAED` / `#A9B1BD` | 본문 / 보조 글자 |
| `line` / `lineStrong` | `#DDE2E9` / `#7C8797` | `#33383F` / `#7A8494` | 나눔선 / 입력란과 칩의 테두리 |
| `primary` / `onPrimary` / `primarySoft` | `#2B5788` / `#FFFFFF` / `#E3ECF6` | `#A7B8D1` / `#14171B` / `#2B3646` | 주 버튼, 선택, 현재 탭, 부위 표시 |
| `recording` / `onRecording` / `recordingSoft` | `#D3200F` / `#FFFFFF` / `#FDEAE7` | `#FF6A5A` / `#14171B` / `#43231F` | 녹화와 오류만 |
| `success` / `successSoft` | `#1E7A45` / `#E2F3E9` | `#7CCB95` / `#1F3829` | 전송 완료, 다시 연결됨 |
| `warning` / `warningSoft` | `#8A5A00` / `#FCF0D9` | `#E0A14A` / `#3D2F1A` | 전송 대기, 통신 안내, 보내기 전 주의 |
| `neutralSoft` | `#E9EDF2` | `#2A2D32` | 아이콘 버튼, 메뉴, 비활성 버튼 |
| `letterbox` / `onMedia` / `mediaScrim` | `#14171B` / `#FFFFFF` / 80% | 같음 | 영상 여백과 그 위의 글자 |

- **글자**: Pretendard 400·600·700. 크기는 `AppTypeScale`에서만 정하고, 짧은 변이 600dp 이상이면 태블릿 크기를 쓴다. 제목 자간은 -2%다. 기기의 글자 크기 설정은 그 위에 곱해진다.

  | 쓰는 곳 | 폰 (크기/줄 높이) | 태블릿 |
  |---|---|---|
  | 질문, 서비스 이름 (`title`) | 24/32 | 28/36 |
  | 대화상자 제목 (`subtitle`) | 20/28 | 22/30 |
  | 화면 이름, 주 버튼 (`heading`) | 18/26 | 20/28 |
  | 본문, 입력란, 카드 제목 (`body`) | 16/24 | 18/26 |
  | 보조 설명, 시간 (`caption`) | 14/20 | 16/24 |
  | 배지, 아이콘 이름 (`label`) | 13/18 | 14/20 |
  | 단계 탭과 앱 메뉴 (`nav`) | 14/20 | 16/24 |

- **간격** 4·8·12·16·24, **모서리** 8(배지)·12(버튼, 칩, 입력란)·16(카드, 대화상자)·원(배지, 메뉴의 고른 표시).
- **깊이**: 카드 1단계, 대화상자와 안내 띠 2단계. 어두운 화면은 그림자 없이 면의 색으로 구분한다.
- **버튼 상태**는 `AppPalette.createButtonStyle` 한 곳에서 정한다. 누르면 어두워지고, 비활성은 투명하게 만들지 않고 `sub` 글자로 읽히게 둔다.
- **움직임**은 180ms다. 기기의 `동작 줄이기`를 켜면 0이 된다.
- 명암비는 `test/presentation/design_system_test.dart`가 두 화면 모두 검사한다.

쓰면 안 되는 예: 빨강을 선택이나 강조에 쓰기, 상태를 색으로만 구분하기, 한 화면에 `PrimaryButton`을 둘 이상 두기, 카드 모양을 `Container`로 다시 만들기, 필수 항목을 자리 표시 글자로만 알리기.

## 상태 전이

**녹화** (`RecordPhase`). 표에 없는 이동은 무시한다.

```
idle → preparing → recording → saving → done
          └→ error ←────────────┘       └→ preparing(다시 녹화) / idle(다음 질문)
                     recording ⇄ paused → saving
```

`preparing`, `recording`, `paused`, `saving` 동안 파일 전환, 화면 이동, 방향 전환을 막는다. `paused`는 같은 답변 파일에 이어 녹화하려고 녹화기와 원본을 함께 멈춘 상태이고, 멈춘 시간은 답변 시각에 들어가지 않는다. 앱이 가려지면 그때까지 녹화한 것을 저장한다.

**인터뷰** (`InterviewStatus`)

```
미설정 → 준비됨 → 태깅 중 → 전송 대기 → 전송 완료
                     ↑           └→ 전송 실패 → (다시 보내기) 전송 대기
                     └── 보낸 뒤 녹화하거나 파일을 추가하면 돌아온다
```

파일 없이 만든 인터뷰는 `미설정`이다. 질문은 `Interview.draftQuestions`에 두고, 첫 파일을 더하면 그 파일로 옮긴다. 녹화 화면은 파일을 추가하라고만 안내하고 카메라를 열지 않는다.

원본, 답변, 세션 정보가 **모두** 도착해야 전송 완료다. 하나라도 거부되면 전송 실패다.

**업로드** (`UploadStatus`): `waiting → uploading → done`, `400·413·415`는 `rejected`, `404·410`은 새 업로드로 한 번 다시 시작한다.

**통신 상황** (`NetSnapshot`): 연결 변화, `/health` 응답, 전송 속도를 받아 하나를 고른다. 우선순위는 끊김 > 서버 접속 불가 > 거부 > 만료 > 자주 끊김 > 느림 > 다시 연결됨이다. 3초보다 짧은 끊김은 알리지 않고, 표시한 상황은 5초 동안 유지한다.

## 동기화 재생

녹화 중 원본을 재생·정지·이동하거나 부위를 바꿀 때마다 `SyncEvent`(답변 시각, 원본 위치, 재생 여부, 배속, 부위 수)를 남긴다. 리플레이는 답변의 시각을 기준으로 삼아 그때의 원본 위치를 계산하고, 차이가 벌어지면 맞춘다. 원본의 소리는 녹화 중에 끈다.

## 기기 저장

```
{ApplicationSupport}/users/{user_id}/
  index.json                 목록 순서
  uploads.json               전송 현황
  captures/                  묶기 전의 촬영 파일
  sessions/{session_id}/
    session.json  sources/{file_id}.확장자  answers/resp_{annotation_id}.확장자
```

- JSON은 임시 파일에 쓰고 이름을 바꾼다. 경로는 상대 경로로만 남긴다.
- 파일을 다른 인터뷰로 옮길 때는 새 위치에 기록한 뒤 이전 것을 지운다. 도중에 꺼져 양쪽에 남으면 열 때 새 인터뷰의 것만 쓴다.
- 다시 녹화하거나 지운 답변 파일은 실행 취소를 위해 다음에 앱을 열 때까지 남긴다.
- 촬영본은 `captures/`로 옮긴 뒤 갤러리 기본 위치에도 사본을 둔다. 갤러리 사본은 앱이 지우지 않으며 인터뷰 복원에 쓰지 않는다.
- 답변 녹화는 `answers/`에 둔 뒤 영상은 갤러리 기본 위치, 음성은 파일 앱(Android `Download/TKMS Tagger`, iOS Documents)에 사본을 둔다. 사본은 앱이 지우지 않으며 재생·업로드·복원에 쓰지 않는다.
- 답변을 저장한 뒤 전송을 등록하기 전에 꺼져도, 앱을 열 때 `TransferUseCases`가 빠진 전송을 등록한다.

## `.proto` 초안

서버가 없어 코드 생성은 하지 않았다. 필드 이름은 앱이 만드는 JSON과 같다. **서버 팀 확인이 필요하다.**

```proto
syntax = "proto3";
package tkms.tagger.v1;

service AuthService {
  rpc Login(LoginRequest) returns (LoginResponse);
  rpc Refresh(RefreshRequest) returns (RefreshResponse);
  rpc Logout(LogoutRequest) returns (LogoutResponse);
}
service HealthService { rpc Ping(PingRequest) returns (PingResponse); }
service MediaService {
  rpc ListFiles(ListFilesRequest) returns (ListFilesResponse);
  rpc GetDownloadUrl(GetDownloadUrlRequest) returns (GetDownloadUrlResponse);
  rpc GetUploadStatus(GetUploadStatusRequest) returns (GetUploadStatusResponse);
}
service TranscriptionService {
  rpc GetTranscription(GetTranscriptionRequest) returns (GetTranscriptionResponse);
}
service SessionService {
  rpc GetSessionStatus(GetSessionStatusRequest) returns (GetSessionStatusResponse);
}

message LoginRequest { string login_id = 1; string password = 2; }
message LoginResponse { string access_token = 1; string refresh_token = 2; string user_id = 3; string user_name = 4; }
message RefreshRequest { string refresh_token = 1; }
message RefreshResponse { string access_token = 1; string refresh_token = 2; }
message LogoutRequest { string refresh_token = 1; }
message LogoutResponse {}
message PingRequest {}
message PingResponse { int64 server_time_ms = 1; }
message ListFilesRequest { string page_token = 1; }
message ListFilesResponse { repeated ServerFile files = 1; string next_page_token = 2; }
message ServerFile { string file_id = 1; string file_name = 2; int64 size = 3; int64 modified_at_ms = 4; }
message GetDownloadUrlRequest { string file_id = 1; }
message GetDownloadUrlResponse { string url = 1; }
message GetUploadStatusRequest { string upload_id = 1; }
message GetUploadStatusResponse {
  enum Status { STATUS_UNSPECIFIED = 0; RECEIVING = 1; DONE = 2; CORRUPT = 3; EXPIRED = 4; }
  string upload_url = 1; int64 offset = 2; Status status = 3;
}
message GetTranscriptionRequest { string session_id = 1; }
message GetTranscriptionResponse { TranscriptStatus status = 1; repeated Utterance utterances = 2; }
message Utterance { int64 start_ms = 1; int64 end_ms = 2; string text = 3; string annotation_id = 4; double confidence = 5; }
message GetSessionStatusRequest { string session_id = 1; }
message GetSessionStatusResponse {
  enum Status { STATUS_UNSPECIFIED = 0; WAITING_FILES = 1; COMPLETE = 2; REJECTED = 3; }
  Status status = 1; repeated string missing_file_ids = 2; string reason = 3;
}

enum TranscriptStatus { TRANSCRIPT_STATUS_UNSPECIFIED = 0; PENDING = 1; DONE = 2; FAILED = 3; }

message Session {
  string schema_version = 1;
  string session_id = 2;
  int32 revision = 3;
  string created_by = 4;
  SourceFile source_info = 5;            // 첫 번째 파일
  repeated SourceFile source_files = 6;
  Metadata metadata = 7;
  repeated ExpectedQuestion expected_questions = 8;
  repeated TacitAnnotation tacit_annotations = 9;
  repeated UploadInfo uploads = 10;
}
message SourceFile {
  int32 order = 1; string origin = 2; string file_id = 3; string file_name = 4;
  string media_type = 5; bool captured_in_app = 6;
}
message Metadata {
  string title = 1; string subject = 2; string situation = 3; string job = 4;
  string interviewer = 5; string interviewee = 6;   // 첫 번째 답변자
  repeated string interviewees = 7; string prepared_at = 8; optional string interviewed_at = 9;
  string tag_type = 10;                             // 항상 MANUAL
  repeated string keywords = 11;
}
message ExpectedQuestion {
  string file_id = 1; string question = 2; bool is_default = 3;
  optional int64 ref_ms = 4; optional int32 ref_page = 5;
  string scope = 6;                                 // CARO 인과 범위 코드. C, A, R, O를 누른 순서. 예: "CAR". 고르지 않으면 빈 문자열
}
message TacitAnnotation {
  string annotation_id = 1; string file_id = 2; string question = 3; string interviewee = 4;
  Timeline timeline = 5; DocumentPosition document_position = 6;
  repeated ScreenRoi screen_roi = 7; ExpertResponse expert_response = 8;
}
message Timeline { int64 start_ms = 1; int64 end_ms = 2; }
message DocumentPosition { optional int32 page = 1; optional int32 paragraph = 2; }
message ScreenRoi { string shape = 1; repeated double normalized_bbox = 2; repeated Point points = 3; }
message Point { double x = 1; double y = 2; }  // JSON에서는 [x, y]
message ExpertResponse {
  string record_type = 1; string media_file = 2; int64 duration_ms = 3;
  TranscriptStatus transcript_status = 4; repeated TranscriptLine transcript = 5; repeated SyncEvent sync_events = 6;
}
message TranscriptLine { int64 start_ms = 1; int64 end_ms = 2; string text = 3; }
message SyncEvent { int64 t_ms = 1; string type = 2; SyncPayload payload = 3; }
message SyncPayload { int64 position_ms = 1; bool playing = 2; double rate = 3; int32 roi_count = 4; }
message UploadInfo {
  string upload_id = 1; string kind = 2; string file_id = 3; string annotation_id = 4; int64 size = 5; string crc32 = 6;
}
```
