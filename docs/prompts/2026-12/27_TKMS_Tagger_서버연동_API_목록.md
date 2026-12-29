# TKMS Tagger 서버 연동 API 목록

앱을 실제 TKMS 서버에 연결할 때 필요한 API를 정리한다. 앱 개발자와 서버 팀이 함께 본다.

- **모두 앱 쪽 제안이며 확정된 것이 없다.** 연동은 이 목록을 확정한 뒤 별도 작업 프롬프트로 진행한다.
- 마지막 수정: 2026-12-29
- 서버 개발자에게는 `docs/TKMS_Tagger_서버_API_요청서.md`를 전달한다. 앱의 파일 위치와 내부 동작을 뺀 문서다. API 번호가 이 문서와 다르므로 이름으로 가리키고, 계약이 바뀌면 함께 고친다
- 메시지 정의: `docs/design.md`의 "`.proto` 초안". 에셋 목록은 10.2, 인터뷰 목록과 임시저장은 `docs/TKMS_Tagger_서버_API_요청서.md` 부록 A가 최신이다
- 전송 정책: `docs/temp/2026-12-24_TKMS_Tagger_Flutter_Prototype_Prompt.md`의 "서버 이어 올리기 정책"

## 한눈에 보기

**연동할 API는 18개다.** 조회와 요청 14개(Connect RPC), 파일 올리기 3개(TUS 1.0.0), 파일 받기 1개(HTTPS GET). 실제 TKMS 서버에 연결된 것은 아직 없다.

### API 전체

앱 상태: 🟢 로컬 검증 서버로 동작 · 🟡 앱 안의 가짜 응답 · ⚪ 아직 없음

| 단계 | # | API | 하는 일 | 부르는 때 | 앱 상태 | 자세히 |
|---|---|---|---|---|---|---|
| **① 로그인과 전송** | 1 | `AuthService.Login` | 로그인 | 로그인 버튼 | 🟡 | 1장 |
| | 2 | `AuthService.Refresh` | 로그인 유지 | 앱을 열거나 다시 볼 때 | 🟡 | 1, 11장 |
| | 4 | 업로드 토큰 발급 (이름 미정) | 올리기 전용 토큰 | 파일을 올리기 전 | 🟡 | 1, 11장 |
| | 5 | `HealthService.Ping` | 통신 상태 확인 | 앱이 보이는 동안 15~60초마다 | 🟢 | 1, 11장 |
| | 11 | `POST /tus/files` | 올리기 시작 | 파일을 더할 때, 답변을 저장할 때, 보낼 때 | 🟢 | 2장 |
| | 12 | `PATCH {업로드 주소}` | 2MB씩 이어 올리기 | 11에 이어서 | 🟢 | 2장 |
| | 13 | `HEAD {업로드 주소}` | 받은 위치 확인 | 끊겼다 이어 올릴 때 | 🟢 | 2장 |
| **② 인터뷰 목록** | 15 | `SessionService.ListInterviews` | 임시저장과 보낸 인터뷰를 한 번에 조회 | 인터뷰 목록, 검색, 필터 | ⚪ 기기 목록만 거름 | 12장 |
| | 16 | `SessionService.SaveDraft` | 보내기 전 인터뷰를 서버에 임시저장 | 만들거나 고칠 때 | ⚪ 기기에만 저장 | 12장 |
| | 17 | `SessionService.GetInterview` | 인터뷰 하나의 전체 내용 | 이 기기에 없는 인터뷰를 열 때 | ⚪ | 12장 |
| | 18 | `SessionService.DeleteInterview` | 목록에서 삭제 | 삭제할 때 | ⚪ 기기에서만 삭제 | 12장 |
| **③ 완료 확인** | 8 | `MediaService.GetUploadStatus` | 파일 하나의 도착과 손상 확인 | 전송 재개, 전송 확인 | ⚪ | 1, 4장 |
| | 9 | `SessionService.GetSessionStatus` | 인터뷰 전체의 완료와 거부 확인 | 보낸 뒤 | ⚪ | 1, 4장 |
| **④ 자막** | 10 | `TranscriptionService.GetTranscription` | 답변의 STT 자막 | 답변이 다 올라간 뒤 (`보내기` 전에도) | 🟡 | 1, 4장 |
| **⑤ 서버 파일** | 6 | `AssetService.ListAssets` (이름 미정) | 서버 파일 찾기 | `서버에서 고르기` | 🟡 | 10장 |
| | 7 | `MediaService.GetDownloadUrl` | 받기 주소 | 서버 파일을 받을 때 | 🟡 | 1, 10장 |
| | 14 | `GET {받기 주소}` | 원본 받기 | 7에 이어서 | 🟡 | 2, 10장 |
| **⑥ 마무리** | 3 | `AuthService.Logout` | 갱신 토큰 무효화 | 로그아웃 | 🟡 | 1, 11장 |

### 사용자 흐름으로 보기

| 사용자가 하는 일 | 부르는 API | 서버로 가는 것 |
|---|---|---|
| 로그인 | 1 → 5, 2 → 15 | 아이디, 비밀번호 |
| 목록을 보고 찾음 | 15 | 검색어, 필터 |
| 새 인터뷰, 질문·CARO·순서 준비 | 16 | 임시저장. 파일이 없어도 저장한다 |
| 기기 파일이나 촬영본을 더함 | 4 → 11, 12 | 원본 파일 (`kind=source`) |
| 서버 파일을 고름 | 6 → 7, 14 | 없음. 다시 올리지 않는다 |
| 답변을 녹화해 저장 | 4 → 11, 12 → 10 | 답변 파일 (`kind=answer`) |
| `TKMS로 보내기` | 4 → 11, 12 → 9 | 세션 정보 (`kind=manifest`). 질문, CARO, 답변자, 구간, 부위가 모두 여기에 든다 |
| 통신이 끊겼다 돌아옴 | 13 → 12 | 남은 부분만 |
| 로그아웃 | 3 | 없음. 맡긴 업로드는 계속 간다 |

- **보내는 API는 따로 없다.** 임시저장(16)은 전송을 대신하지 않는다. 앱이 닫혀 있어도 전송이 끝나도록 원본, 답변, 세션 정보를 모두 같은 방식(11~13)으로 올린다.
- 답변과 자막 요청은 세션 정보보다 먼저 온다. 서버는 모르는 `session_id`라도 받아 두고, 자막은 `PENDING`으로 답한다.

### 최근 바뀐 것 (2026-12-28 ~ 29)

| 앱에서 바뀐 것 | API에 미치는 영향 | 자세히 |
|---|---|---|
| 서버에서 파일을 이름으로 찾아 고름 | `ListFiles` → `ListAssets`로 교체 | 10장 |
| 질문에 CARO 인과 범위 선택 | **필드 추가** `expected_questions[].scope` (예: `"CAR"`) | 3.2 |
| 질문을 끌어 순서 바꾸기 | 구조는 같다. **배열의 순서가 묻는 순서**이므로 서버가 정렬하지 않는다 | 9.1 |
| 태그 제거 | **필드 삭제** `metadata.tags` | 3장 |
| 파일 없이 인터뷰 만들기 | 임시저장(16)은 파일이 없어도 받는다. 보낼 때는 언제나 파일이 1개 이상이다 | 3.1 |
| 인터뷰 목록을 필터로 찾기, CARO 조건 | `ListInterviews`의 `filter`. CARO는 `filter.scopes` | 12장 |
| 인터뷰 목록을 서버에서 조회하기로 함 (**앱은 아직**) | **API 추가** `ListInterviews`, `SaveDraft`, `GetInterview`, `DeleteInterview`. 임시저장도 서버에 두어 목록을 한 번에 조회한다 | 12장 |
| 녹음할 마이크 선택 | 없음. 어떤 마이크를 썼는지 보내지 않는다 | 3장 |

### 먼저 정해야 시작할 수 있는 것

1. 로그인 방식: 회사 통합 로그인을 쓰는가
2. 통신 방식: Connect RPC를 쓰는가, REST를 쓰는가
3. 업로드 토큰을 주는 API와 토큰의 수명
4. 세션 정보의 형식: JSON(지금 앱)인가, Protobuf인가

나머지는 8장에 단계별로 모았다.

### 자세한 내용

| 장 | 내용 | 장 | 내용 |
|---|---|---|---|
| 1 | 조회와 요청의 값과 규칙 | 7 | 단계마다 끝나면 되는 것 |
| 2 | 파일 올리기와 받기, 응답 코드 | 8 | 서버 팀과 정할 것 전체 |
| 3 | 세션 정보, 파일 없는 인터뷰, CARO | 9 | 답변자가 여러 명일 때 |
| 4 | 서버가 스스로 해야 할 일 | 10 | 서버에서 고르기 (에셋) |
| 5 | 초안에서 보완할 점 | 11 | 로그인·로그아웃과 앱 전환 |
| 6 | 앱에서 바꿀 곳 | 12 | 인터뷰 목록과 임시저장 |

---

## 1. 조회와 요청 (Connect RPC)

| # | API | 보내는 값 | 받는 값 |
|---|---|---|---|
| 1 | `AuthService.Login` | 아이디, 비밀번호 | 접근 토큰, 갱신 토큰, 사용자 ID와 이름 |
| 2 | `AuthService.Refresh` | 갱신 토큰 | 새 접근 토큰, 새 갱신 토큰 |
| 3 | `AuthService.Logout` | 갱신 토큰 | 없음 |
| 4 | 업로드 토큰 발급 (**초안에 없음**) | 접근 토큰 | 업로드 전용 짧은 토큰, 만료 시각 |
| 5 | `HealthService.Ping` | 없음 | 서버 시각 |
| 6 | `AssetService.ListAssets` (미정, 10장) | `query`, `page_token` | 에셋 목록(ID, 이름, 형식, 크기, 수정 시각), 다음 쪽 |
| 7 | `MediaService.GetDownloadUrl` | 에셋은 `file_id`, 기기에서 올린 파일은 `upload_id` | 받기 주소 |
| 8 | `MediaService.GetUploadStatus` | `upload_id` | 업로드 주소, 받은 위치, `RECEIVING`·`DONE`·`CORRUPT`·`EXPIRED` |
| 9 | `SessionService.GetSessionStatus` | `session_id` | `WAITING_FILES`·`COMPLETE`·`REJECTED`, 빠진 파일, 이유 |
| 10 | `TranscriptionService.GetTranscription` | `session_id` | `PENDING`·`DONE`·`FAILED`, 답변별 시각이 붙은 문장 |
| 15 | `SessionService.ListInterviews` | 필터, `page_token`, 시간대 | 인터뷰 목록(상태 포함), 다음 쪽, 전체 개수, 필터에서 고를 값 |
| 16 | `SessionService.SaveDraft` | 세션 정보와 같은 JSON, `base_version`, `save_id` | 새 버전 |
| 17 | `SessionService.GetInterview` | `session_id` | 세션 정보 JSON, 상태, 버전 |
| 18 | `SessionService.DeleteInterview` | `session_id` | 없음 |

**지켜야 할 동작**

- **로그인 실패**는 아이디·비밀번호 오류와 서버 오류를 구분해 돌려준다. 앱의 안내가 다르다.
- **토큰 갱신**에서 거부는 갱신 토큰이 무효일 때만 쓴다. 앱은 거부를 만료로 보고, 통신 오류는 로그인을 유지한다.
- **Ping**은 로그인 없이 응답한다. 앱은 10초 안에 응답이 없으면 실패로 본다.
- **자막(10)** 은 세션 정보가 오기 전에도 부른다. 앱이 답변을 다 올리면 바로 요청하기 때문이다. 이때는 오류가 아니라 `PENDING`을 준다.
- **상태 조회(8~10)** 는 앱이 열려 있을 때 2초 간격으로 부르는 것을 제안한다.

## 2. 파일 올리기와 받기

| # | API | 역할 |
|---|---|---|
| 11 | `POST /tus/files` | 업로드를 만들고 `201`, `Location`, `Upload-Expires`를 돌려준다. 같은 `upload_id`가 다시 오면 기존 주소를 돌려준다 |
| 12 | `PATCH {업로드 주소}` | 2MB씩 이어 받고 새 `Upload-Offset`을 돌려준다. 도중에 끊겨도 받은 만큼 남긴다 |
| 13 | `HEAD {업로드 주소}` | 받은 위치를 돌려준다. `Cache-Control: no-store` |
| 14 | `GET {받기 주소}` | 원본을 받는다. `Range`와 `ETag`를 지원한다. 앱은 아직 처음부터만 받는다 |

로컬 서버(`scripts/tus_server/server.py`)는 11~13의 참고 구현이다. 끊김, 느린 응답, 보관 만료, 거부를 켜서 앱의 반응을 볼 수 있다. 앱에는 장애를 흉내 내는 분기가 없으므로(2026-12-28), 연동 전에는 이 서버로, 연동 뒤에는 실제 서버의 응답으로 앱의 반응을 확인한다.

### `Upload-Metadata`

| 이름 | 값 | 붙는 경우 |
|---|---|---|
| `upload_id` | `UP_{사용자 ID}_{숫자}`. 처음부터 다시 올리면 새로 만든다 | 항상 |
| `session_id` | 인터뷰 ID | 항상 |
| `kind` | `source` / `answer` / `manifest` | 항상 |
| `file_id` | 원본 ID. 답변이면 답변이 연결된 원본 | 원본, 답변 |
| `annotation_id` | 답변 ID | 답변 |
| `file_name` | 올리는 파일 이름 | 항상 |
| `media_type` | 지금은 확장자(`mp4`) | 항상 |

### 응답 코드와 앱의 처리

| 응답 | 의미 | 앱의 처리 |
|---|---|---|
| `409` | 위치가 다름 | `HEAD`로 확인하고 이어서 올린다 |
| `404`, `410` | 업로드가 없거나 보관 기간이 지남 | 새 `upload_id`로 처음부터 올린다 |
| `423`, `429`, `5xx` | 사용 중이거나 서버가 바쁨 | 간격을 늘려 다시 시도한다 |
| `401`, `403` | 업로드 토큰 만료 | 토큰을 새로 받아 다시 시도한다 (**앱에 아직 없음**) |
| `400`, `413`, `415` | 받을 수 없는 파일 | `전송 실패`로 표시한다 |

## 3. 세션 정보 (`kind=manifest`)

`TKMS로 보내기`를 누를 때 JSON 파일 하나로 올린다. 고쳐서 다시 보내면 `revision`이 1씩 커진다. 만드는 코드는 `lib/src/data/models/session_manifest_model.dart`다.

| 항목 | 내용 |
|---|---|
| `schema_version`, `session_id`, `revision`, `created_by` | 구조 버전(`0.3-draft`), 인터뷰 ID, 수정 번호, 보낸 사용자 |
| `source_info`, `source_files[]` | 첫 번째 원본, 원본 전체. 서버에서 온 파일은 `origin`이 `TKMS_SERVER`이고 다시 올리지 않는다 |
| `metadata` | 제목, 주제, 상황, 작업, 질문자, 답변자, 키워드 |
| `expected_questions[]` | 준비한 질문, CARO 인과 범위 코드(3.2), 원본에서의 위치 |
| `tacit_annotations[]` | 답변마다 질문, 답변자, 구간 또는 쪽, 부위, 자막, 녹화 중 원본 조작 |
| `uploads[]` | 원본과 답변의 `upload_id`, 크기, CRC32(16진수 8자리) |

전체 예시는 앱의 확인·전송 화면에서 `{ }` 버튼을 누르면 볼 수 있다.

- 태그는 보내지 않는다(2026-12-29에 `metadata.tags`를 뺐다). `metadata.tag_type`은 사람이 답변을 직접 연결했다는 표시(`MANUAL`)로, 태그 목록과 관계없이 그대로 보낸다.
- 음성 답변을 어느 마이크로 녹음했는지는 보내지 않는다. 어떤 마이크를 골라도 파일 형식은 WAV 16kHz 모노로 같다.

### 3.1 파일 없이 만든 인터뷰

앱은 파일을 고르지 않고 인터뷰를 먼저 만들 수 있다(2026-12-29). 답변자, 질문, 인터뷰 정보를 준비해 두고 파일은 나중에 더한다.

| 때 | 앱이 하는 일 | 부르는 API |
|---|---|---|
| 파일 없이 만들기, 질문 준비 | 기기에 저장하고 서버에도 임시저장한다 (12장) | 16 |
| 첫 파일을 더함 | 준비한 질문을 첫 파일로 옮긴다. 제목은 사용자가 고치지 않았으면 파일 이름으로 바꾼다 | 기기 파일이면 11~13, 서버 에셋이면 7, 14 |
| 녹화, 보내기 | 파일이 있는 인터뷰와 같다 | 같다 |

- **파일이 없으면 녹화할 수 없고, 답변이 없으면 보낼 수 없다.** 그래서 서버에 오는 세션 정보에는 언제나 `source_info`와 `source_files[]` 1개 이상이 있다. 비어 있으면 `REJECTED`로 돌려준다.
- 인터뷰 ID(`session_id`)는 파일을 더하기 전에 정해지고 바뀌지 않는다. 첫 업로드가 인터뷰를 만든 날보다 며칠 늦을 수 있다. `metadata.prepared_at`은 인터뷰를 만든 시각이다.
- 파일이 없는 인터뷰도 `SaveDraft`로 서버에 임시저장한다. 위의 `REJECTED` 규칙은 보낸 세션 정보에만 적용한다.

### 3.2 질문의 CARO 인과 범위 코드 (`scope`)

명장의 발화에 어떤 논리 요소가 들어가는지를 글자의 조합으로 나타낸다.

| 글자 | 화면 이름 | 뜻 |
|---|---|---|
| `C` (Context) | 조건 | 배관 규격, 루트 갭, 단차, 계측 환경 등 초기·실시간 작업 조건 |
| `A` (Action) | 조치 | 전류·전압 조정, 위빙 폭·속도 변경, 패스 분할 등 물리적 제어 행위 |
| `R` (Reasoning) | 근거 | 왜 그렇게 판단하고 조치했는가에 대한 명장의 물리적·경험적 근거 |
| `O` (Outcome) | 결과 | 비드 외관, 오목 비드 결함, 침투탐상(PT)·UT 합격 여부 등 품질 결과 |

사용자는 질문을 추가하거나 고칠 때 C, A, R, O 버튼을 눌러 순서를 정한다(2026-12-29). 앱은 누른 순서대로 글자를 이어 붙여 문자열 하나로 보낸다. 새 API는 없고 세션 정보의 필드 하나가 늘었다.

| 필드 | 형식 | 값 |
|---|---|---|
| `expected_questions[].scope` | 문자열, 0~4자 | 누른 순서. 예: C, A, R 순으로 누르면 `"CAR"`, 네 개 모두면 `"CARO"`나 `"ROCA"` |

```json
{ "file_id": "FILE_1", "question": "용융풀이 처질 때 무엇을 보나요?", "scope": "CAR", "is_default": false, "ref_ms": 12000 }
```

- 글자는 대문자 `C`, `A`, `R`, `O`만 쓰고 구분 기호를 넣지 않는다. 같은 글자는 한 번만 들어간다. 화면의 질문 목록에 보이는 `C → A → R`은 표시용이고 보내는 값이 아니다.
- **글자의 순서가 곧 값이다.** `"CAR"`와 `"RAC"`는 다르다. 서버는 정렬하거나 대소문자를 바꾸지 않고 그대로 저장한다.
- 고르지 않아도 된다. 이때 필드를 빼지 않고 `""`로 보낸다. 준비한 질문이 없어 앱이 넣는 기본 질문(`is_default: true`)도 `""`이다. 필드가 아예 없으면 이전 앱이 보낸 것이므로 `""`로 읽는다.
- 허용하지 않는 글자가 있거나 같은 글자가 두 번 나오면 `REJECTED`로 돌려준다.
- 순서는 질문에 붙는 값이다. 답변(`tacit_annotations[]`)에는 넣지 않으므로, 답변의 순서는 `(file_id, question)`이 같은 `expected_questions[]`에서 찾는다. 답변한 뒤 질문을 고치거나 지웠으면 맞는 항목이 없을 수 있고, 그때는 순서를 모르는 답변으로 둔다.
- 보낸 뒤 순서를 고쳐 `수정본 다시 보내기`를 하면 `revision`이 커진 세션 정보 전체가 다시 간다. 최신 `revision`의 값으로 바꾼다.

서버 팀이 정할 것:

- [ ] `scope`를 답변에도 둘지. 정의는 명장의 발화를 기준으로 하지만 앱은 질문을 만들 때 고른다. 즉 지금 값은 그 질문으로 듣고자 하는 범위이고, 실제 답변에 담긴 범위와 다를 수 있다. 답변마다 필요하면 확인 화면에서 고르게 하고 `tacit_annotations[].scope`로 보낸다

## 4. 서버가 스스로 해야 할 일

- **무결성 검사**: `uploads[]`의 크기, CRC32를 받은 파일과 비교한다. 다르면 그 파일만 `CORRUPT`로 표시한다.
- **세션 완료**: 세션 정보와 거기 적힌 파일이 모두 도착해 검사를 통과하면 `COMPLETE`로 바꾼다. `origin`이 `TKMS_SERVER`인 원본은 올라오지 않으므로 기다리지 않는다(10.4). 앱은 완료를 따로 요청하지 않는다.
- **순서 무관**: 답변이 세션 정보보다 먼저 와도 받아 둔다. 세션 정보가 여러 개면 `revision`이 가장 높은 것을 쓴다.
- **STT**: 답변이 도착하면 바로 시작한다. 영상 답변의 음성 분리도 서버가 한다. 세션 정보가 오면 키워드, 작업을 용어 힌트로 써서 한 번 더 처리한다.
- **보관 만료**: 끝나지 않은 업로드는 마지막으로 받은 뒤 14일(제안값) 보관하고, 지나면 `410`을 돌려준다.
- **동시 요청**: 업로드 하나에 `PATCH`는 하나만 받는다. 끊긴 연결의 잠금은 30초(제안값) 안에 푼다.

## 5. 초안에서 보완할 점

1. **업로드 토큰 API가 없다.** 명세는 로그인 토큰과 분리하라고 하지만 `.proto` 초안에 빠져 있다.
2. **서버 파일 목록은 `ListFiles` 대신 에셋 목록으로 바꾼다.** 앱은 `서버에서 고르기`에서 에셋을 이름으로 찾아 고른다(2026-12-28). 그래서 `query`(이름 검색)와 형식(`media_type`)이 필요하고, 최근 수정 순으로 준다. 에셋 ID는 인터뷰의 `file_id`가 되고 받기(7, 14)에도 그대로 쓴다. 주제, 작업, 답변자는 앱이 인터뷰를 준비할 때 채우므로 에셋 목록에는 없어도 된다. 계약은 10장에 있고, `docs/design.md`의 `ListFiles` 초안은 10.2로 대신한다.
3. **`GetSessionStatus`가 빠진 답변을 가리키지 못한다.** `missing_file_ids`는 원본만 구분한다. `upload_id` 목록으로 바꾸는 것을 제안한다.
4. **세션 정보의 형식이 다르다.** 명세는 Protobuf지만 앱은 JSON을 올린다. 하나로 정한다.
5. **`media_type`의 값이 통일되지 않았다.** 업로드 메타데이터는 확장자(`mp4`), 세션 정보는 형식 이름(`VIDEO`)이다.

## 6. 앱에서 바꿀 곳

화면은 그대로 두고 데이터 계층을 주로 바꾼다. 경로는 `lib/src/` 기준이다.

| API | 바꿀 곳 |
|---|---|
| 1~3 | `data/repositories/auth_repository_impl.dart`. 접근 토큰을 메모리에 두는 처리도 필요하다 |
| 4, 8, 11~13 | `data/repositories/transfer_repository_impl.dart` |
| 5 | `data/repositories/network_repository_impl.dart` |
| 6 | `data/repositories/asset_repository_impl.dart`. 지금은 `data/datasources/local/sample_data.dart`의 샘플 에셋을 돌려주는 Mock이다 |
| 7, 14 | `data/repositories/media_repository_impl.dart` |
| 9 | `domain/use_cases/transfer_use_cases.dart`의 완료 판단 |
| 15~18 | 12.4. 다른 API와 달리 유스케이스와 첫 화면도 바뀐다 |
| 10 | `data/repositories/transcription_repository_impl.dart`. 지금은 자막을 한 덩어리로 받아 문장별 시각을 담지 못한다 |

## 7. 권장 순서

| 단계 | API | 끝나면 되는 것 |
|---|---|---|
| ① 로그인과 전송 | 1, 2, 4, 5, 11~13 | 답변이 실제 서버에 쌓인다 |
| ② 인터뷰 목록 | 15~18 (12장) | 첫 화면이 서버 조회로 바뀌고, 앱을 다시 설치해도 인터뷰가 보인다 |
| ③ 완료 확인 | 8, 9와 무결성 검사(4장) | 손상되거나 거부된 전송을 앱이 알고 다시 보낸다 |
| ④ 자막 | 10과 STT(4장) | 확인·전송 화면에 실제 자막이 보인다 |
| ⑤ 서버 파일 | 6, 7, 14 (10장) | 서버의 파일로 인터뷰를 준비한다 |
| ⑥ 마무리 | 3 | 로그아웃하면 서버의 갱신 토큰도 무효가 된다 |

## 8. 서버 팀과 정할 것

각 장에 흩어진 것을 단계별로 모았다. 괄호는 자세한 내용이 있는 곳이다.

**먼저: 답에 따라 목록의 형태가 바뀐다**

- [ ] 로그인 방식: 회사 통합 로그인을 쓰는가
- [ ] 통신 방식: Connect RPC를 쓰는가, REST를 쓰는가

**① 로그인과 전송**

- [ ] 업로드 토큰을 주는 API (5장 1번)
- [ ] 접근 토큰, 갱신 토큰, 업로드 토큰의 수명. 로그아웃 뒤에도 업로드 토큰을 살려 둘지 (11.4)
- [ ] 업로드 한 건의 최대 크기와 받는 형식 (앱의 원본: mp4, mov, jpg, jpeg, png, pdf, txt)
- [ ] 끝나지 않은 업로드와 끝난 업로드의 보관 기간 (4장, 11.4)
- [ ] 인터뷰 하나에 넣을 수 있는 파일 수
- [ ] 세션 정보의 형식과 `media_type`의 값 (5장 4, 5번)
- [ ] 답변자를 이름으로만 구분할지, 서버가 답변자 ID를 줄지. `metadata.interviewee`를 남길지 (9.4)
- [ ] CARO 인과 범위를 답변에도 둘지 (3.2)

**② 인터뷰 목록** (12.5)

- [ ] 다른 사람의 인터뷰도 보일지, 다른 기기의 임시저장을 고칠 수 있게 할지
- [ ] 보낸 인터뷰를 삭제하면 목록에서만 숨길지
- [ ] 임시저장의 보관 기간

**③ 완료 확인**

- [ ] `GetSessionStatus`가 빠진 답변을 알려 주는 방법 (5장 3번)

**④ 자막**

- [ ] STT 결과의 시간 단위와 답변 연결 방식

**⑤ 서버 파일**

- [ ] 에셋 저장소, 권한, 검색 범위, 내용이 바뀐 에셋과 지운 에셋의 처리 (10.7)

## 9. 답변자가 여러 명인 인터뷰의 전송

한 인터뷰에 답변자가 여러 명일 때 앱이 보내는 세션 정보의 구조와, 서버가 그것을 받는 방법을 정리한다. 확인·전송 화면의 `{ }`(전송 데이터)에 보이는 JSON이 그대로 서버로 간다. 만드는 코드는 `lib/src/data/models/session_manifest_model.dart`다.

### 9.1 답변자가 들어가는 곳

| 위치 | 값 | 뜻 |
|---|---|---|
| `metadata.interviewees[]` | 이름 목록 | 이 인터뷰의 답변자 전부. 고른 순서대로다 |
| `metadata.interviewee` | 이름 하나 | 첫 번째 답변자. 초안과 맞추려고 둔 값이다 |
| `tacit_annotations[].interviewee` | 이름 하나 | 그 답변을 녹화한 사람 |

- 답변자는 **이름 문자열로만** 구분한다. 답변자 ID는 없다.
- 업로드 메타데이터(`Upload-Metadata`)에는 답변자가 없다. 답변 파일의 답변자는 `annotation_id`로 세션 정보의 `tacit_annotations[]`를 찾아 알아낸다.
- `expected_questions[]`는 원본별 목록이고 답변자별이 아니다. 답변자 모두가 같은 질문 목록을 함께 쓴다.
- **배열의 순서가 묻는 순서다.** 사용자가 질문을 끌어 순서를 바꾸면 배열의 순서만 바뀐다. 순서 번호 필드나 순서 변경 API는 없다. 서버는 정렬하지 않고 받은 순서대로 저장하고 돌려준다.

### 9.2 답변 하나의 단위

`tacit_annotations[]`의 항목 하나는 **원본 하나 × 질문 하나 × 답변자 한 명 × 녹화 파일 하나**다.

- 같은 질문에 3명이 답하면 답변 3건, 답변 파일 3개, `kind=answer` 업로드 3건이 된다.
- 답변 ID는 인터뷰 안의 순번(`TAG_01`, `TAG_02` …)이고, 답변 파일은 `resp_{답변 ID}.mp4` 또는 `.wav`다.
- 녹화 한 번에 한 사람이다. 여러 명이 함께 말한 녹화를 한 답변으로 묶는 기능은 없다.

예: 질문 2개, 답변자 2명(김명장, 박명장). 첫 질문은 둘 다, 둘째 질문은 김명장만 답했다. 필요한 필드만 남겼다.

```json
{
  "session_id": "S_1766900000000",
  "revision": 1,
  "metadata": {
    "interviewer": "이엔지니어",
    "interviewee": "김명장",
    "interviewees": ["김명장", "박명장"]
  },
  "expected_questions": [
    { "file_id": "FILE_1", "question": "용융풀이 처질 때 무엇을 보나요?", "scope": "CAR", "is_default": false, "ref_ms": 12000 },
    { "file_id": "FILE_1", "question": "토치 각도는 언제 바꾸나요?", "scope": "", "is_default": false, "ref_ms": 48000 }
  ],
  "tacit_annotations": [
    {
      "annotation_id": "TAG_01", "file_id": "FILE_1",
      "question": "용융풀이 처질 때 무엇을 보나요?", "interviewee": "김명장",
      "timeline": { "start_ms": 10000, "end_ms": 18000 },
      "expert_response": { "record_type": "VIDEO_AUDIO", "media_file": "resp_TAG_01.mp4", "duration_ms": 41000 }
    },
    {
      "annotation_id": "TAG_02", "file_id": "FILE_1",
      "question": "용융풀이 처질 때 무엇을 보나요?", "interviewee": "박명장",
      "timeline": { "start_ms": 10000, "end_ms": 18000 },
      "expert_response": { "record_type": "AUDIO", "media_file": "resp_TAG_02.wav", "duration_ms": 27000 }
    },
    {
      "annotation_id": "TAG_03", "file_id": "FILE_1",
      "question": "토치 각도는 언제 바꾸나요?", "interviewee": "김명장",
      "timeline": { "start_ms": 45000, "end_ms": 52000 },
      "expert_response": { "record_type": "VIDEO_AUDIO", "media_file": "resp_TAG_03.mp4", "duration_ms": 35000 }
    }
  ],
  "uploads": [
    { "upload_id": "UP_engineer01_1766900100000", "kind": "answer", "file_id": "FILE_1", "annotation_id": "TAG_01", "size": 18234567, "crc32": "9a1b2c3d" },
    { "upload_id": "UP_engineer01_1766900200000", "kind": "answer", "file_id": "FILE_1", "annotation_id": "TAG_02", "size": 1296044, "crc32": "0f1e2d3c" },
    { "upload_id": "UP_engineer01_1766900300000", "kind": "answer", "file_id": "FILE_1", "annotation_id": "TAG_03", "size": 15022311, "crc32": "77aa88bb" }
  ]
}
```

같은 질문이라도 답변자마다 구간(`timeline`), 부위(`screen_roi`), 녹화 방식(`record_type`)이 다를 수 있다.

### 9.3 앱이 지키는 규칙

서버는 아래를 전제로 받아도 된다. 다만 앱 버전이 섞일 수 있으므로 9.4의 검사는 서버도 한다.

| 규칙 | 코드 |
|---|---|
| `tacit_annotations[].interviewee`는 항상 `metadata.interviewees[]`에 있다. 답변이 있는 답변자는 목록에서 뺄 수 없다 | `InterviewUseCases.toggleInterviewee` |
| 같은 원본·같은 질문·같은 답변자의 답변은 하나다. 다시 녹화하면 `annotation_id`는 그대로이고 답변 파일을 새로 저장해 새 `upload_id`로 올린다. 이전 파일이 기기에 남아 있으면 이름에 `_r2`처럼 번호가 붙는다 | `InterviewUseCases.saveAnswer`, `SourceFile.findAnswer` |
| 답변이 하나도 없는 답변자도 `interviewees[]`에 남을 수 있다 | `InterviewInfo` |
| 질문은 한 사람이라도 답하면 "답한 질문"으로 센다. 보내기 전 경고도 이 기준이고, 답변자별로 빠진 답은 막지 않는다 | `SourceFile.isAnswered`, `SendDialog` |
| 답변자는 녹화 화면에서도 더할 수 있다. 보낸 뒤 더하면 `수정본 다시 보내기`로 `revision`이 커진 세션 정보 전체가 다시 간다 | `StudioViewModel`, `TransferUseCases.send` |

### 9.4 서버 구현 가이드

**저장 구조**

- 세션 하나에 답변자 여러 명(`session_id`, 이름, 순서)을 둔다.
- 답변은 `(session_id, annotation_id)`로 구분하고, 답변자는 `(session_id, 이름)`으로 연결한다.
- 답변 파일은 `annotation_id`와 `upload_id`로 연결한다. 같은 `annotation_id`에 업로드가 여러 개면 가장 높은 `revision`의 `uploads[]`에 적힌 것만 쓴다.

**받을 때 검사**

- `tacit_annotations[].interviewee`가 `interviewees[]`에 없으면 `REJECTED`로 돌려주고 `reason`에 그 이름을 적는다.
- 같은 `(file_id, question, interviewee)`가 두 번 나오면 `REJECTED`로 돌려준다.
- 답변자 목록은 합치지 않는다. 최신 `revision`의 `interviewees[]`로 바꾼다. 빠진 답변도 최신 `revision`에 없으면 지운 것으로 본다.

**완료와 자막**

- 세션 완료는 답변자 수와 관계없다. 세션 정보에 적힌 파일이 모두 도착하면 완료다. 답변자별로 모든 질문에 답했는지는 검사하지 않는다.
- 녹화 한 번이 한 사람이므로 STT에서 화자를 나눌 필요가 없다. `GetTranscription`의 `Utterance.annotation_id`로 답변자를 알 수 있다. 다만 녹화에 다른 사람 목소리가 섞일 수 있다.

**서버 에셋 목록 (`ListAssets`)**

- 에셋에는 답변자가 없다. 에셋으로 만든 인터뷰의 답변자는 앱이 인터뷰 준비에서 정하고 세션 정보로 올린다.
- 앱의 인터뷰 목록은 검색과 답변자 필터에 모든 답변자를 쓴다(`domain/use_cases/browse_use_cases.dart`, 12장).

**정할 것**

1. **답변자 ID가 없다.** 동명이인, 이름 오타, 개명을 구분하지 못한다. 서버에 사람 목록 API가 있으면 `interviewees[]`를 `{id, name}`으로, `tacit_annotations[].interviewee`를 `interviewee_id`로 바꾸는 것을 제안한다.
2. **`metadata.interviewee`가 겹친다.** `interviewees[0]`와 같은 값이다. 서버가 `interviewees[]`만 쓰면 빼는 것을 제안한다.

### 9.5 앱에서 바꿀 곳 (답변자 ID를 도입하면)

| 바꿀 일 | 위치 (`lib/src/` 기준) |
|---|---|
| 답변자 목록과 답변의 답변자를 ID로 | `domain/entities/interview.dart`의 `InterviewInfo.interviewees`, `domain/entities/annotation.dart`의 `interviewee` |
| 기기 저장과 이전 데이터 읽기 | `data/models/interview_model.dart` |
| 세션 정보 | `data/models/session_manifest_model.dart` |
| 최근 답변자 | `data/repositories/settings_repository_impl.dart` |
| 필터와 검색 | `domain/use_cases/browse_use_cases.dart` |

## 10. 서버에서 고르기 (AssetService)

앱의 `파일 추가` → `서버에서 고르기`가 쓰는 서버 에셋 목록의 계약이다. 앱은 지금 Mock(`data/repositories/asset_repository_impl.dart`)으로 동작한다. 서버가 이 절대로 준비하면 앱은 데이터 계층만 바꿔 연결한다. AssetService라는 이름과 메시지는 앱 쪽 제안이다.

### 10.1 앱의 흐름과 서버 호출

| 순서 | 사용자 동작 | 앱이 하는 일 | 부르는 API |
|---|---|---|---|
| 1 | `서버에서 고르기`를 누른다 | 시트를 열고 첫 쪽을 부른다 | 6 (`query` 빈 값) |
| 2 | 검색칸에 입력한다 | 글자가 바뀔 때마다 첫 쪽부터 다시 부른다. 늦게 온 앞 응답은 버린다 | 6 (`query`) |
| 3 | `더 보기`를 누른다 | 받은 목록 뒤에 다음 쪽을 붙인다 | 6 (`page_token`) |
| 4 | 에셋을 고른다 | 고른 순서를 기억한다. 이미 기기의 다른 인터뷰에 든 에셋은 `목록에 있음`으로 막는다 | 없음 |
| 5 | `N개로 인터뷰 준비` 또는 `인터뷰에 N개 추가`를 누른다 | 고른 순서대로 원본을 만든다. `file_id`는 `asset_id`, `origin`은 서버다 | 없음 |
| 6 | `파일 준비 중`이 보인다 | 원본을 하나씩 받는다. 다 받으면 인터뷰 준비로 간다. 하나라도 실패하면 안내하고 파일 선택으로 간다 | 7, 14 |
| 7 | 질문·녹화 뒤 `TKMS로 보내기` | 서버 원본은 다시 올리지 않고 세션 정보에 `asset_id`로 적는다 | 11~13 (답변, 세션 정보) |

- 2번 때문에 검색 요청이 짧은 간격으로 이어질 수 있다. 서버는 응답 순서를 맞출 필요가 없다.
- 4번의 `목록에 있음`은 기기 안에서만 판단한다. 다른 기기나 다른 사용자가 같은 에셋을 쓰는 것은 막지 않는다.

### 10.2 메시지 초안

```proto
service AssetService {
  rpc ListAssets(ListAssetsRequest) returns (ListAssetsResponse);
}

message ListAssetsRequest {
  string query = 1;       // 이름에 이 글자가 든 에셋. 빈 값이면 전부. 앞뒤 공백은 앱이 지운다
  string page_token = 2;  // 빈 값이면 첫 쪽
}
message ListAssetsResponse {
  repeated Asset assets = 1;
  string next_page_token = 2;  // 빈 값이면 마지막 쪽
}
message Asset {
  string asset_id = 1;       // 인터뷰의 file_id가 되고 GetDownloadUrl에 그대로 쓴다
  string name = 2;           // 확장자를 포함한 파일 이름
  MediaType media_type = 3;
  int64 size = 4;            // 바이트. 받을 파일의 크기와 같아야 한다
  int64 updated_at_ms = 5;   // 마지막으로 고친 시각 (Unix ms)
}
enum MediaType { MEDIA_TYPE_UNSPECIFIED = 0; VIDEO = 1; PDF = 2; IMAGE = 3; TEXT = 4; }
```

`MediaType`은 세션 정보의 `media_type`(`VIDEO`, `PDF`, `IMAGE`, `TEXT`)과 같은 값을 쓴다. 5장 5번(업로드 메타데이터는 확장자)을 정할 때 함께 맞춘다.

Connect의 JSON으로 부르면 이름은 lowerCamelCase이고 `int64`는 문자열이다.

```json
// 요청
{ "query": "루트패스" }

// 응답
{
  "assets": [
    {
      "assetId": "AST_000812",
      "name": "EX006_루트패스_용융풀_03.mp4",
      "mediaType": "VIDEO",
      "size": "48200000",
      "updatedAtMs": "1766822400000"
    }
  ],
  "nextPageToken": "c2Vla18xNzY2ODIyNDAwMDAwX0FTVF8wMDA4MTI"
}
```

### 10.3 앱이 각 필드를 쓰는 곳

| 필드 | 시트에서 | 고른 뒤 |
|---|---|---|
| `asset_id` | 이미 목록에 있는지 판단, 고른 순서 | 원본의 `file_id`. 받기(7), 답변 업로드의 `file_id`, 세션 정보의 `source_files[].file_id` |
| `name` | 줄 제목 | 원본 이름. 확장자를 빼고 `_`를 띄어쓰기로 바꿔 인터뷰 제목 기본값을 만든다 |
| `media_type` | 형식 아이콘과 `동영상`·`PDF`·`이미지`·`텍스트` | 받은 뒤 여는 보기(재생기, 문서, 이미지)를 고른다 |
| `size` | `12.3MB`처럼 표시 (1MB = 1,048,576바이트) | 없음 |
| `updated_at_ms` | `12월 27일`처럼 표시 | 없음 |

### 10.4 서버가 지켜야 할 동작

**목록과 검색**

- 최근 수정 순(`updated_at_ms` 내림차순)으로 준다. 시각이 같으면 `asset_id`로 순서를 고정한다.
- `query`는 이름의 부분 일치로 찾고 영문 대소문자를 가리지 않는다. 앱은 이름만 검색한다고 안내한다.
- 한글 이름은 저장과 검색 모두 NFC로 맞춘다. macOS에서 올린 파일 이름은 자모가 나뉜 NFD일 수 있어, 맞추지 않으면 같은 글자를 쳐도 찾지 못한다.
- 한 쪽은 10개를 제안한다. 앱은 쪽 크기를 보내지 않는다.
- `page_token`은 앱이 해석하지 않는다. 받은 값을 그대로 다시 보낸다. 같은 `query`에서만 유효하다.
- 쪽 사이에 에셋이 더해지거나 지워져도 겹치거나 빠지지 않게 커서(마지막 항목의 `updated_at_ms`, `asset_id`)로 토큰을 만든다. 앱은 같은 `asset_id`가 두 번 와도 걸러내지 않는다.
- 로그인한 사용자가 볼 수 있는 에셋만 준다.
- 앱이 열 수 있는 형식(mp4, mov, jpg, jpeg, png, pdf, txt)만 준다. 그 밖의 형식은 서버가 거른다.

**에셋 ID와 받기**

- `asset_id`는 바뀌지 않는다. 이름을 바꿔도 같다.
- `asset_id`를 `GetDownloadUrl(file_id)`에 그대로 넣으면 받기 주소가 나와야 한다. 받기는 14(`Range`, `ETag`)를 따른다.
- 내용이 바뀌면 새 `asset_id`를 준다. 앱의 답변은 원본의 시각(`timeline`), 쪽, 부위 좌표를 가리키므로, 같은 ID의 내용이 바뀌면 이미 녹화한 답변이 어긋난다.
- 세션 정보에 쓰인 에셋은 지우지 않는다. 지워야 하면 받기는 `NOT_FOUND`로 돌려주고, 앱은 `서버 파일을 받지 못했습니다` 안내를 보인다.

**세션 정보를 받을 때**

에셋으로 만든 원본은 세션 정보에 이렇게 들어간다. 원본 업로드(`kind=source`)는 없다.

```json
"source_files": [
  { "origin": "TKMS_SERVER", "file_id": "AST_000812", "file_name": "EX006_루트패스_용융풀_03.mp4", "media_type": "VIDEO" }
]
```

- `origin`이 `TKMS_SERVER`인 `file_id`는 에셋으로 찾는다. 없거나 그 사용자가 볼 수 없으면 `REJECTED`로 돌려주고 `reason`에 `file_id`를 적는다.
- 세션 완료는 이 원본의 도착을 기다리지 않는다. 답변과 세션 정보만 보고 판단한다.
- 같은 에셋이 여러 세션(다른 사용자, 다른 기기)에 쓰일 수 있다. `file_id`를 세션 사이에서 유일하다고 가정하지 않는다. 원본은 `(session_id, file_id)`로 구분한다.
- 답변 업로드의 `Upload-Metadata`에서 `file_id`는 에셋 ID다.

**오류**

| 경우 | Connect 코드 | 앱의 처리 |
|---|---|---|
| 접근 토큰 만료 | `unauthenticated` | 토큰을 갱신하고 한 번 다시 부른다. 갱신이 거부되면 로그인으로 보낸다 (**앱에 아직 없음**) |
| 볼 권한 없음 | `permission_denied` | 연결 실패와 같은 안내를 보인다 |
| 잘못되거나 만료된 `page_token` | `invalid_argument` | 첫 쪽부터 다시 부른다 (**앱에 아직 없음**) |
| 서버가 바쁘거나 응답 없음 | `unavailable`, `deadline_exceeded` | `서버에 연결하지 못했습니다` 안내와 `다시 시도`를 보인다 |
| 검색 결과 없음 | 오류 아님. 빈 `assets` | 검색어가 있으면 `찾는 파일이 없습니다`, 없으면 `서버에 파일이 없습니다` |

응답 제한 시간은 Ping과 같은 10초를 제안한다. 지나면 앱은 연결 실패로 본다.

### 10.5 지금 Mock과 실제 연동의 차이

| 항목 | 지금 Mock | 실제 연동에서 앱이 할 일 |
|---|---|---|
| 연결 확인 | `MockServer.isReachable()`이 false면 실패 | 호출 실패를 `AssetException`으로 바꾼다 |
| 목록 | `sample_data.dart`의 샘플 에셋 13개 | `ListAssets` 응답을 `Asset`으로 바꾼다 |
| 검색, 정렬, 쪽 | 앱이 소문자 부분 일치, 최근 순, 10개씩 자른다 | 서버에 맡긴다 |
| `page_token` | 숫자(건너뛸 개수) | 서버 값을 그대로 보낸다 |
| 형식 | 이름의 확장자로 정한다 | `media_type`을 쓰고, `MEDIA_TYPE_UNSPECIFIED`면 목록에서 뺀다 |
| 받기 | ID가 `SAMPLE_`로 시작하면 앱에 든 샘플을 복사. 그 밖에는 `{baseUrl}/download/{id}`로 바로 받는다 | `GetDownloadUrl`로 주소를 받은 뒤 받는다 |

### 10.6 앱에서 바꿀 곳

경로는 `lib/src/` 기준이다. 화면(`presentation/features/add_files/`)과 유스케이스는 바꾸지 않는다.

| 바꿀 일 | 위치 |
|---|---|
| `ListAssets` 호출과 응답 변환, 오류를 `AssetException`으로 | `data/repositories/asset_repository_impl.dart` |
| Connect 클라이언트와 접근 토큰을 넘긴다 | `presentation/core/di/dependencies.dart` |
| 받기 주소를 `GetDownloadUrl`로 | `data/repositories/media_repository_impl.dart` |
| 토큰 만료와 잘못된 `page_token`의 재시도 | `data/repositories/asset_repository_impl.dart` |
| 샘플 에셋은 디버그 빌드에만 남긴다 | `data/datasources/local/sample_data.dart` |

`domain/entities/asset.dart`와 `domain/repositories/asset_repository.dart`는 이 계약과 같은 모양이라 그대로 쓴다. 서버가 필드를 더하면 그때 고친다.

### 10.7 서버 팀과 정할 것

- [ ] 에셋 저장소가 TKMS 안인지, 별도 시스템인지. `asset_id`의 형식
- [ ] 사용자마다 볼 수 있는 에셋의 범위
- [ ] 검색 범위: 이름만인지, 폴더도 찾는지 (앱은 이름만)
- [ ] 한 쪽의 개수 (제안 10)
- [ ] 내용이 바뀐 에셋에 새 ID를 줄지, 버전을 둘지
- [ ] 세션에 쓰인 에셋의 보관과 삭제
- [ ] 모바일 데이터로 받을 수 있는 에셋의 최대 크기
- [ ] 앱이 열 수 없는 형식을 서버가 거를지

## 11. 로그인·로그아웃과 앱 전환 때의 서버 호출

앱은 로그인한 사용자에 묶인 상태(인터뷰, 전송 기록, 촬영 목록, 통신 판정)를 `domain/use_cases/session_use_cases.dart` 한곳에서 열고 닫는다. 앱이 화면에서 가려지거나 다시 보일 때의 처리는 `presentation/app_view_model.dart`가 받는다. 서버는 아래 시점에 호출이 몰리거나, 로그인 상태와 상관없이 업로드가 이어진다는 것을 전제로 둔다.

### 11.1 호출 시점

| 때 | 앱이 하는 일 | 부르는 API |
|---|---|---|
| 로그인, 또는 저장된 로그인으로 앱 시작 | 그 사용자의 인터뷰와 전송 기록을 읽고, 끝나지 않은 업로드를 다시 맡긴다. 통신 확인을 시작하고 토큰을 갱신한다. 밀린 임시저장을 보내고 목록을 조회한다 | 11~13 (남은 업로드), 5, 2, 16, 15 |
| 앱이 백그라운드로 감 | 통신 확인(Ping)을 멈춘다. 운영체제에 맡긴 업로드는 계속 간다 | 12 (운영체제가) |
| 앱이 다시 보임 | 로그인 상태면 통신 확인을 다시 시작하고, 토큰을 갱신하고, 기다리던 업로드를 다시 맡긴다. 밀린 임시저장을 보내고 목록을 조회한다 | 5, 2, 11~13, 16, 15 |
| 로그아웃 | 기기의 갱신 토큰을 지우고 앱 메모리의 사용자 상태를 비운다. 운영체제에 맡긴 업로드는 취소하지 않는다 | 3 (연동 뒤), 12 (운영체제가) |
| 같은 사용자로 다시 로그인 | 남은 업로드를 같은 `upload_id`로 이어 간다 | 11 (같은 `upload_id`), 13, 12 |
| 다른 사용자로 로그인 | 그 사용자의 기록만 연다. 이전 사용자의 업로드는 운영체제가 계속 올린다 | 이전 사용자의 12 |

- Ping은 앱이 보이는 동안만 부른다. 시작할 때 한 번, 문제가 없으면 60초마다, 끊김·느림이 보이면 15초마다 부른다.
- 앱을 자주 전환하면 그때마다 Refresh와 Ping이 한 번씩 간다. 서버는 짧은 간격의 Refresh를 거부하지 않는다.

### 11.2 로그아웃 뒤에도 이어지는 업로드

- 업로드는 운영체제(Android WorkManager, iOS 백그라운드 전송)에 맡길 때 업로드 토큰을 헤더에 넣는다. 맡긴 뒤에는 토큰을 바꾸지 못하므로, 로그아웃 뒤에도 그 토큰으로 `PATCH`가 이어진다.
- 로그아웃하는 동안 끝난 업로드도 그 사용자의 기기 기록에 `완료`로 남긴다. 같은 사용자가 다시 로그인하면 끝난 파일은 다시 올리지 않는다.
- 업로드는 `Upload-Metadata`의 `upload_id`(`UP_{사용자 ID}_…`)와 업로드 토큰으로 사용자를 가린다. 지금 로그인한 사용자(접근 토큰)로 판단하지 않는다. 한 기기에서 다른 사용자가 로그인한 뒤에도 이전 사용자의 업로드가 올 수 있다.

### 11.3 서버가 지켜야 할 동작

- **로그아웃(3)은 갱신 토큰만 무효로 한다.** 이미 준 업로드 토큰은 만료 시각까지 살려 두는 것을 제안한다. 바로 무효로 하면 맡긴 업로드가 `401`로 멈추고, 같은 사용자가 다시 로그인한 뒤에야 이어진다.
- **같은 `upload_id`가 다시 오면 기존 업로드를 이어 준다(11).** 다시 로그인하거나 앱이 다시 보일 때 앱은 끝나지 않았다고 기록된 업로드를 같은 `upload_id`로 다시 만든다.
- **끝난 업로드도 `upload_id`로 찾을 수 있게 둔다.** 다른 사용자가 로그인해 있는 동안 끝난 업로드는 앱이 결과를 받지 못해 기록에 끝나지 않은 것으로 남는다. 원래 사용자가 다시 로그인하면 같은 `upload_id`로 `POST`가 오므로, 기존 주소를 돌려주고 `HEAD`의 `Upload-Offset`이 `Upload-Length`와 같으면 앱은 완료로 본다. 이때 `404`·`410`을 주면 앱은 같은 파일을 처음부터 다시 올린다.
- **토큰 갱신(2)의 거부는 갱신 토큰이 무효일 때만 쓴다(1장).** 앱이 보일 때마다 부르므로, 통신 오류를 거부로 돌려주면 사용자가 자주 로그인 화면으로 밀려난다.

### 11.4 서버 팀과 정할 것

- [ ] 로그아웃 때 이미 준 업로드 토큰을 살려 둘지, 바로 무효로 할지
- [ ] 끝난 업로드를 `upload_id`로 찾을 수 있게 두는 기간 (끝나지 않은 업로드의 보관 기간 14일과 같게 둘지)
- [ ] 업로드 토큰의 수명. 운영체제에 맡긴 큰 파일이 끝날 때까지 버티는지, 아니면 `401` 때 앱이 새 토큰으로 다시 맡겨야 하는지 (2장의 `401`, **앱에 아직 없음**)

### 11.5 앱에서 바꿀 곳

| 바꿀 일 | 위치 (`lib/src/` 기준) |
|---|---|
| 로그아웃 때 `AuthService.Logout` 호출 | `data/repositories/auth_repository_impl.dart`의 `logout` |
| 업로드 토큰을 받아 맡길 때 넣기, `401`이면 새 토큰으로 다시 맡기기 | `data/repositories/transfer_repository_impl.dart`의 `_enqueue`, `_handleFailure` |
| 다른 사용자가 로그인해 있는 동안 끝난 업로드의 결과를 원래 사용자 기록에 남기기 (지금은 놓친다) | `data/repositories/transfer_repository_impl.dart`의 `_handleStatus` |

로그인·로그아웃과 앱 전환의 흐름(`session_use_cases.dart`, `app_view_model.dart`)은 서버를 연동해도 바꾸지 않는다.

## 12. 인터뷰 목록과 임시저장

인터뷰 목록은 서버에서 조회한다. **보내지 않은 임시저장도 보낸 인터뷰와 함께 `ListInterviews` 하나로 받는다.** 메시지와 서버의 동작은 `docs/TKMS_Tagger_서버_API_요청서.md` 8장과 부록 A에 있고, 여기에는 앱이 할 일만 적는다. 아직 구현하지 않았다. 지금 앱은 기기의 목록만 거른다.

### 12.1 가능한 방법인지

| 방법 | 판단 |
|---|---|
| 서버가 기기에만 있는 인터뷰의 상태를 확인 | **안 된다.** 서버는 받은 적이 없는 인터뷰를 알 수 없고, 앱이 꺼져 있으면 물어볼 수도 없다 |
| 먼저 올라간 원본과 답변으로 서버가 추측 | 부족하다. 파일이 없거나 서버 에셋만 쓴 인터뷰는 업로드가 없고, 제목과 질문도 알 수 없다 |
| 서버 목록과 기기 목록을 앱이 늘 합침 | 필터, 쪽, 전체 개수가 맞지 않고 다른 기기의 임시저장은 보이지 않는다 |
| **앱이 임시저장을 서버에도 올리고, 서버가 상태를 계산해 한 번에 줌** | **이 방법을 쓴다** |

통신 없이 만든 인터뷰는 `SaveDraft`가 성공할 때까지 서버에 없다. 이때만 앱이 기기의 것을 함께 보인다(12.3).

### 12.2 상태와 화면 표시

기기의 상태가 서버보다 앞설 수 있다. 이 기기에서 전송 중이거나 임시저장이 밀린 인터뷰는 기기의 상태를 보인다.

| 화면 | 서버의 값 | 기기의 상태가 우선할 때 |
|---|---|---|
| 미설정 | `DRAFT`, 답변 0개, 파일이나 답변자가 없음 | 임시저장이 밀려 있음 |
| 준비됨 | `DRAFT`, 답변 0개, 파일과 답변자가 있음 | 임시저장이 밀려 있음 |
| 태깅 중 | `DRAFT`, 답변 1개 이상 | 임시저장이 밀려 있음 |
| 전송 대기 | `WAITING_FILES` | 보냈지만 세션 정보가 아직 서버에 없음 (서버는 `DRAFT`로 준다) |
| 전송 완료 | `COMPLETE` | 없음 |
| 전송 실패 | `REJECTED` | 업로드가 `400`·`413`·`415`로 거부됨 |

- 지금 앱은 `인터뷰 시작`을 눌러야 `준비됨`이 된다. 서버의 값으로는 누른 것을 알 수 없어 파일과 답변자가 있는지로 바꾼다.
- 지금 앱은 보낸 뒤 인터뷰 정보만 고치면 상태를 그대로 둔다. 서버는 임시저장이 오면 `DRAFT`로 준다. 연동할 때 앱도 `태깅 중`으로 맞춘다.

### 12.3 앱의 동작

**기기 저장은 그대로 둔다.** 통신이 없어도 만들고 녹화할 수 있어야 하므로 먼저 기기에 저장하고, 서버 저장은 뒤에서 한다.

| 때 | 앱이 하는 일 |
|---|---|
| 만들거나 고침 | 기기에 저장하고 `저장 밀림`으로 표시한다. 입력이 멈추고 몇 초 뒤 `SaveDraft`를 부르고, 성공하면 버전을 적고 표시를 지운다 |
| 화면을 떠나거나 앱이 가려짐 | 기다리지 않고 바로 부른다 |
| 다시 연결됨, 앱을 엶 | 밀린 `SaveDraft`를 모두 보낸 뒤 목록을 조회한다 |
| 목록, 검색, 필터 | `ListInterviews`. 글자를 입력할 때 늦게 온 앞 응답은 버린다. 스크롤 끝에서 다음 쪽을 부른다 |
| 통신이 끊김 | 마지막으로 받은 목록과 기기의 인터뷰를 합쳐 보이고, 필터는 지금처럼 기기에서 건다 |
| 연결됐지만 `SaveDraft`가 실패한 인터뷰가 있음 | 서버 목록 앞에 `기기에만 있음`으로 함께 보인다. 전체 개수에도 더한다 |
| 이 기기에 없는 인터뷰를 엶 | `GetInterview`로 내용을 받고 파일을 내려받는다 |
| 삭제 | 되돌리기 시간이 지난 뒤 `DeleteInterview`를 부른다. 끊겨 있으면 밀어 두었다가 부르고, 그동안 목록에서 숨긴다 |

- 자막(STT) 결과만 바뀐 것은 임시저장하지 않는다. 서버에서 온 값이고, 보낸 인터뷰가 `DRAFT`로 돌아가기 때문이다.
- `보내기` 직후에도 임시저장하지 않는다. 임시저장의 `revision`은 마지막으로 보낸 번호이므로, 보낸 뒤 고쳤다는 뜻이 된다.
- 임시저장 JSON은 `SessionManifestModel`과 같은 구조지만, 파일이 없을 수 있고 기본 질문을 넣지 않는다. 지금 코드는 파일이 없으면 오류가 난다(`interview.files.first`).

### 12.4 앱에서 바꿀 곳

| 바꿀 일 | 위치 (`lib/src/` 기준) |
|---|---|
| 15~18을 부르는 저장소 | 새 파일. `data/repositories/`에 둔다 |
| 임시저장 JSON 만들기와 읽기 | `data/models/session_manifest_model.dart`. 지금은 만들기만 있다 |
| 저장 밀림, 버전, 삭제 밀림을 기기에 기록 | `data/models/interview_model.dart`, `data/repositories/interview_repository_impl.dart` |
| 고친 뒤 임시저장, 다시 연결되면 밀린 것 보내기 | `domain/use_cases/interview_use_cases.dart`의 `_apply`, `domain/use_cases/session_use_cases.dart` |
| 목록을 서버에서 조회하고, 끊기면 기기에서 거르기 | `domain/use_cases/browse_use_cases.dart`, `presentation/features/home/home_view_model.dart`. 지금은 바로 돌려주는 값이라 불러오는 중, 실패, 다음 쪽이 없다 |
| 필터의 값 바꾸기 | `domain/entities/interview_filter.dart`. 형식, 날짜, CARO를 화면의 이름(`C 조건`)으로 담으므로 `MediaType`, `TimeRange`, 한 글자(`C`)로 바꾼다 |
| 필터에서 고를 값 | `optionsOf` 대신 응답의 `options`. 끊겼을 때만 `optionsOf`를 쓴다 |
| 기기에서 올린 파일 받기 | `data/repositories/media_repository_impl.dart`. 지금은 원본만 받고 답변은 받지 못한다 |

### 12.5 정할 것

- [ ] 다른 사람의 인터뷰도 보일지 (제안: 내 것만)
- [ ] 다른 기기의 임시저장을 이어서 고칠 수 있게 할지. 고칠 수 있게 하면 충돌(`aborted`) 때 어느 쪽을 남길지 고르는 화면이 필요하다. 처음에는 보기만 하는 것을 제안한다
- [ ] 보낸 인터뷰를 삭제하면 목록에서만 숨길지, 데이터도 지울지 (제안: 숨김)
- [ ] 임시저장의 보관 기간
- [ ] 고른 CARO 글자를 모두 담은 인터뷰만 찾는 것도 필요한지. 지금은 하나라도 담으면 찾는다
- [ ] **보내기를 누르기 전에도 제목, 질문, 답변자 이름이 서버에 저장된다.** 사용자에게 알리는 문구와 보안 담당자 확인이 필요한지
