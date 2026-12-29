# TKMS Tagger 서버 API 요청서

TKMS Tagger는 용접 명장을 인터뷰해 노하우를 기록하는 모바일 앱이다. 작업 영상이나 도면(원본)을 보며 질문하고, 명장의 답변을 녹화해 TKMS 서버로 보낸다. 이 문서는 그 앱이 서버에 요청하는 API와 데이터를 서버 개발자에게 전한다.

- 작성일: 2026-12-29
- **앱 팀의 제안이다.** 이름, 형식, 수치는 협의해 정한다. 정할 것은 10장에 모았다.
- 앱은 끊긴 전송을 이어 올리는 부분을 로컬 검증 서버로 확인했다. 실제 TKMS 서버에 연결한 적은 없다.

## 1. 필요한 API

| 단계 | # | API | 하는 일 | 앱이 부르는 때 |
|---|---|---|---|---|
| **① 로그인과 전송** | 1 | `AuthService.Login` | 로그인 | 로그인 버튼 |
| | 2 | `AuthService.Refresh` | 접근 토큰 갱신 | 앱을 열거나 다시 볼 때마다 |
| | 3 | `AuthService.IssueUploadToken` (가칭) | 업로드 전용 토큰 발급 | 파일을 올리기 전 |
| | 4 | `HealthService.Ping` | 통신 상태 확인 | 앱이 보이는 동안 15~60초마다 |
| | 5 | `POST /tus/files` | 업로드 만들기 | 원본을 더할 때, 답변을 저장할 때, 보낼 때 |
| | 6 | `PATCH {업로드 주소}` | 이어 올리기 | 5에 이어서 |
| | 7 | `HEAD {업로드 주소}` | 받은 위치 확인 | 끊겼다 이어 올릴 때 |
| **② 인터뷰 목록** | 15 | `SessionService.ListInterviews` | 임시저장과 보낸 인터뷰를 **한 번에** 조회 | 첫 화면, 검색, 필터 |
| | 16 | `SessionService.SaveDraft` | 보내기 전 인터뷰를 임시저장 | 만들거나 고칠 때 |
| | 17 | `SessionService.GetInterview` | 인터뷰 하나의 전체 내용 | 이 기기에 없는 인터뷰를 열 때 |
| | 18 | `SessionService.DeleteInterview` | 목록에서 삭제 | 삭제할 때 |
| **③ 완료 확인** | 8 | `MediaService.GetUploadStatus` | 파일 하나의 도착과 손상 확인 | 전송 재개, 전송 확인 |
| | 9 | `SessionService.GetSessionStatus` | 인터뷰 전체의 완료와 거부 확인 | 보낸 뒤 |
| **④ 자막** | 10 | `TranscriptionService.GetTranscription` | 답변의 STT 자막 | 답변 하나가 다 올라간 뒤 |
| **⑤ 서버 파일** | 11 | `AssetService.ListAssets` (가칭) | 서버의 원본 찾기 | 원본을 서버에서 고를 때 |
| | 12 | `MediaService.GetDownloadUrl` | 받기 주소 | 고른 원본을 받을 때 |
| | 13 | `GET {받기 주소}` | 원본 받기 | 12에 이어서 |
| **⑥ 마무리** | 14 | `AuthService.Logout` | 갱신 토큰 무효화 | 로그아웃 |

- 1~4, 8~12, 14~18은 Connect RPC(Protobuf), 5~7은 [TUS 1.0.0](https://tus.io/protocols/resumable-upload)(core, creation, expiration), 13은 HTTPS GET을 제안한다. 메시지 정의는 부록 A에 있다.
- **인터뷰를 보내는 RPC는 따로 없다.** 앱이 닫혀 있어도 전송이 끝나야 하므로 원본, 답변, 세션 정보(JSON)를 모두 5~7로 올린다. 16은 보내기 전의 임시저장이고 전송을 대신하지 않는다.
- 단계는 권장 개발 순서다. ①만 되어도 답변이 서버에 쌓이고, ②까지 되면 앱의 첫 화면이 서버 조회로 바뀐다.

## 2. 전체 흐름

| 순서 | 사용자 | 앱 → 서버 | 서버가 할 일 |
|---|---|---|---|
| 0 | 앱을 열어 목록을 봄 | 15 | 임시저장과 보낸 인터뷰를 상태와 함께 준다 |
| 0' | 인터뷰를 만들거나 고침 | 16 | 임시저장을 만들거나 바꾼다. 파일이 없어도 받는다 |
| 1 | 기기 파일을 원본으로 더함 | 3 → 5, 6 (`kind=source`) | 받아 둔다. 임시저장보다 먼저 올 수도 있다 |
| 1' | 서버 파일을 원본으로 고름 | 11 → 12, 13 | 파일을 준다. 이 원본은 다시 올라오지 않는다 |
| 2 | 답변을 녹화해 저장 | 3 → 5, 6 (`kind=answer`) | 받아 두고 STT를 시작한다 |
| 3 | (자동) | 10 | `PENDING`, 끝나면 자막 |
| 4 | `TKMS로 보내기` | 3 → 5, 6 (`kind=manifest`) | 세션 정보를 읽고 파일을 확인한다 |
| 5 | (자동) | 9 | `WAITING_FILES` → `COMPLETE` 또는 `REJECTED` |
| 6 | 고쳐서 다시 보내기 | 바뀐 답변과 `revision`이 1 커진 세션 정보 | 최신 `revision`으로 바꾼다 |

꼭 전제로 둘 점:

- **도착 순서는 정해져 있지 않다.** 답변이 세션 정보보다 며칠 먼저 올 수도, 세션 정보가 먼저 올 수도 있다. 모르는 `session_id`도 받아 둔다.
- **지금 로그인한 사용자와 상관없이 업로드가 온다.** 업로드는 운영체제가 맡으므로 로그아웃하거나 다른 사용자가 로그인한 뒤에도 이전 사용자의 업로드가 이어진다.
- 한 기기에서 동시에 최대 2개를 올린다.

## 3. 인증

| 토큰 | 쓰는 곳 | 서버가 지킬 것 |
|---|---|---|
| 접근 토큰 | Login, Refresh, Ping을 뺀 모든 RPC | 만료되면 `unauthenticated` |
| 갱신 토큰 | Refresh, Logout | 앱이 자주 부른다. 짧은 간격이라고 거부하지 않는다 |
| 업로드 토큰 | 5~7의 `Authorization: Bearer …` | 접근 토큰과 분리하고 업로드에만 쓸 수 있게 한다 |

- **로그인 실패**는 아이디·비밀번호 오류(`unauthenticated`)와 서버 오류(`unavailable` 등)를 구분한다. 앱의 안내가 다르다.
- **갱신 거부(`unauthenticated`)는 갱신 토큰이 무효일 때만 쓴다.** 앱은 거부를 받으면 로그인 화면으로 보낸다. 일시적인 오류는 `unavailable`로 준다.
- **로그아웃은 갱신 토큰만 무효로 한다.** 이미 준 업로드 토큰은 만료 시각까지 살려 두는 것을 제안한다. 앱은 운영체제에 맡긴 업로드의 토큰을 바꾸지 못하므로, 바로 무효로 하면 전송이 멈춘다.
- 업로드 토큰의 수명은 큰 파일이 느린 통신에서 끝날 때까지 버틸 만큼 길어야 한다.
- **Ping**은 로그인 없이 답한다. 앱은 10초 안에 답이 없으면 연결 실패로 본다.

## 4. 파일 올리기 (TUS)

### 4.1 요청과 응답

| 요청 | 보내는 헤더 | 응답 |
|---|---|---|
| `POST /tus/files` | `Tus-Resumable`, `Upload-Length`, `Upload-Metadata` | `201`, `Location`, `Upload-Expires` |
| `PATCH` | `Tus-Resumable`, `Upload-Offset`, `Content-Type: application/offset+octet-stream`, 본문 최대 2MiB | `204`, 새 `Upload-Offset` |
| `HEAD` | `Tus-Resumable` | `200`, `Upload-Offset`, `Upload-Length`, `Cache-Control: no-store` |

- `PATCH` 도중 연결이 끊겨도 받은 만큼 남긴다. 앱은 `HEAD`로 위치를 확인하고 이어 보낸다.
- 업로드 하나에 `PATCH`는 하나만 받는다. 끊긴 연결의 잠금은 30초(제안) 안에 푼다.
- **같은 `upload_id`로 `POST`가 다시 오면 새로 만들지 않고 기존 `Location`을 준다.** 이미 다 받은 업로드도 같다. 이때 `HEAD`의 `Upload-Offset`이 `Upload-Length`와 같으면 앱은 완료로 본다.
- 끝나지 않은 업로드는 마지막으로 받은 뒤 14일(제안) 보관한다. 지나면 `410`을 준다.

### 4.2 `Upload-Metadata`

TUS 규격대로 값은 Base64(UTF-8)다.

| 이름 | 값 | 붙는 경우 |
|---|---|---|
| `upload_id` | `UP_{사용자 ID}_{숫자}`. 처음부터 다시 올리면 새 값이다 | 항상 |
| `session_id` | 인터뷰 ID. 예: `S_1766900000000` | 항상 |
| `kind` | `source`(원본) / `answer`(답변) / `manifest`(세션 정보) | 항상 |
| `file_id` | 원본 ID. 답변이면 그 답변이 가리키는 원본 | 원본, 답변 |
| `annotation_id` | 답변 ID. 예: `TAG_01` | 답변 |
| `file_name` | 올리는 파일 이름. 예: `resp_TAG_01.mp4`, `manifest_r1.json` | 항상 |
| `media_type` | 확장자. 예: `mp4`, `wav`, `json` | 항상 |

### 4.3 파일 형식

| 종류 | 형식 |
|---|---|
| 원본 | mp4, mov, jpg, jpeg, png, pdf, txt |
| 답변 | 영상+음성은 mp4, 음성만은 wav(16kHz) |
| 세션 정보 | JSON (UTF-8) |

### 4.4 오류 코드에 따른 앱의 동작

| 응답 | 언제 쓰나 | 앱의 동작 |
|---|---|---|
| `409` | `Upload-Offset`이 다름 | 위치를 확인하고 이어 올린다 |
| `404`, `410` | 업로드가 없거나 보관 기간이 지남 | 새 `upload_id`로 **처음부터** 다시 올린다 |
| `423`, `429`, `5xx` | 사용 중이거나 서버가 바쁨 | 나중에 다시 시도한다 |
| `401`, `403` | 업로드 토큰 만료 | 새 토큰을 받아 다시 시도한다 (앱에 구현 예정) |
| `400`, `413`, `415` | 받을 수 없는 파일 | **전송 실패**로 표시한다. 자동으로 다시 보내지 않는다 |

일시적인 문제에 `400`, `413`, `415`를 쓰면 사용자가 직접 다시 보내야 하고, `404`, `410`을 쓰면 큰 파일을 처음부터 다시 올린다.

## 5. 세션 정보 (`kind=manifest`)

인터뷰 하나의 모든 정보를 담은 JSON 파일이다. 필드 이름은 snake_case다. 고쳐서 다시 보내면 `revision`이 1씩 커지고 **전체가 다시 온다.**

### 5.1 예시

동영상 1개, 질문 2개, 답변자 2명. 첫 질문은 둘 다, 둘째 질문은 김명장만 답했다.

```json
{
  "schema_version": "0.3-draft",
  "session_id": "S_1766900000000",
  "revision": 1,
  "created_by": "engineer01",
  "source_info": {
    "origin": "LOCAL", "file_id": "FILE_1766900000001",
    "file_name": "탱크용접_작업영상.mp4", "media_type": "VIDEO"
  },
  "source_files": [
    {
      "order": 1, "origin": "LOCAL", "file_id": "FILE_1766900000001",
      "file_name": "탱크용접_작업영상.mp4", "media_type": "VIDEO", "captured_in_app": false
    }
  ],
  "metadata": {
    "title": "탱크용접 작업영상",
    "subject": "초층 처짐 방지",
    "situation": "",
    "job": "TK205_01-LD",
    "interviewer": "이엔지니어",
    "interviewee": "김명장",
    "interviewees": ["김명장", "박명장"],
    "prepared_at": "2026-12-28T14:33:20+09:00",
    "interviewed_at": "2026-12-28T15:02:10+09:00",
    "tag_type": "MANUAL",
    "keywords": ["용융풀", "토치 각도"]
  },
  "expected_questions": [
    { "file_id": "FILE_1766900000001", "question": "용융풀이 처질 때 무엇을 보나요?", "scope": "CAR", "is_default": false, "ref_ms": 12000 },
    { "file_id": "FILE_1766900000001", "question": "토치 각도는 언제 바꾸나요?", "scope": "", "is_default": false, "ref_ms": null }
  ],
  "tacit_annotations": [
    {
      "annotation_id": "TAG_01",
      "file_id": "FILE_1766900000001",
      "question": "용융풀이 처질 때 무엇을 보나요?",
      "interviewee": "김명장",
      "timeline": { "start_ms": 10000, "end_ms": 18000 },
      "document_position": null,
      "screen_roi": [
        { "shape": "RECT", "normalized_bbox": [0.41, 0.52, 0.18, 0.12] },
        { "shape": "POINT", "points": [[0.5, 0.6]] }
      ],
      "expert_response": {
        "record_type": "VIDEO_AUDIO",
        "media_file": "resp_TAG_01.mp4",
        "duration_ms": 41000,
        "transcript_status": "DONE",
        "transcript": [{ "start_ms": 0, "end_ms": 41000, "text": "용융풀 앞쪽이 먼저 처지는지를 봅니다." }],
        "sync_events": [
          { "t_ms": 0, "type": "STATE", "payload": { "position_ms": 10000, "playing": true, "rate": 1.0, "roi_count": 2 } }
        ]
      }
    },
    {
      "annotation_id": "TAG_02",
      "file_id": "FILE_1766900000001",
      "question": "용융풀이 처질 때 무엇을 보나요?",
      "interviewee": "박명장",
      "timeline": { "start_ms": 10000, "end_ms": 18000 },
      "document_position": null,
      "screen_roi": [],
      "expert_response": {
        "record_type": "AUDIO", "media_file": "resp_TAG_02.wav", "duration_ms": 27000,
        "transcript_status": "PENDING", "transcript": [], "sync_events": []
      }
    },
    {
      "annotation_id": "TAG_03",
      "file_id": "FILE_1766900000001",
      "question": "토치 각도는 언제 바꾸나요?",
      "interviewee": "김명장",
      "timeline": { "start_ms": 45000, "end_ms": 52000 },
      "document_position": null,
      "screen_roi": [],
      "expert_response": {
        "record_type": "VIDEO_AUDIO", "media_file": "resp_TAG_03.mp4", "duration_ms": 35000,
        "transcript_status": "PENDING", "transcript": [], "sync_events": []
      }
    }
  ],
  "uploads": [
    { "upload_id": "UP_engineer01_1766900050000", "kind": "source", "file_id": "FILE_1766900000001", "size": 48200000, "crc32": "5c6d7e8f" },
    { "upload_id": "UP_engineer01_1766900100000", "kind": "answer", "file_id": "FILE_1766900000001", "annotation_id": "TAG_01", "size": 18234567, "crc32": "9a1b2c3d" },
    { "upload_id": "UP_engineer01_1766900200000", "kind": "answer", "file_id": "FILE_1766900000001", "annotation_id": "TAG_02", "size": 864044, "crc32": "0f1e2d3c" },
    { "upload_id": "UP_engineer01_1766900300000", "kind": "answer", "file_id": "FILE_1766900000001", "annotation_id": "TAG_03", "size": 15022311, "crc32": "77aa88bb" }
  ]
}
```

### 5.2 필드

| 필드 | 뜻 |
|---|---|
| `created_by` | 보낸 사용자의 ID |
| `source_info` | 첫 번째 원본. `source_files[0]`과 같은 파일이다 |
| `source_files[]` | 원본 전체. 항상 1개 이상이고 `order` 순으로 묻는다 |
| `source_files[].origin` | `LOCAL`(기기에서 올림) / `TKMS_SERVER`(서버에서 고름. 올라오지 않는다) |
| `source_files[].media_type` | `VIDEO`, `PDF`, `IMAGE`, `TEXT` |
| `source_files[].captured_in_app` | 앱에서 촬영한 파일이면 `true` |
| `metadata.interviewees[]` | 답변자 전부. `interviewee`는 그중 첫 번째다 |
| `metadata.prepared_at`, `interviewed_at` | 인터뷰를 만든 시각, 인터뷰한 시각. 시간대를 포함한 ISO 8601이고 `interviewed_at`은 `null`일 수 있다 |
| `metadata.tag_type` | 항상 `MANUAL` |
| `expected_questions[]` | 준비한 질문. **배열의 순서가 묻는 순서다** |
| `expected_questions[].scope` | CARO 인과 범위 코드 (5.3) |
| `expected_questions[].is_default` | 준비한 질문이 없어 앱이 넣은 기본 질문이면 `true` |
| `expected_questions[].ref_ms` / `ref_page` | 물을 위치. 동영상은 `ref_ms`, PDF와 텍스트는 `ref_page`(1부터), 이미지는 둘 다 없다. 위치를 정하지 않으면 `null`이다 |
| `tacit_annotations[]` | 답변. **원본 하나 × 질문 하나 × 답변자 한 명 × 녹화 파일 하나**다 |
| `….timeline` | 답변이 가리키는 원본의 구간. 동영상이 아니면 `null` |
| `….document_position` | PDF는 `{"page": 3}`, 텍스트는 `{"paragraph": 3}` (1부터). 그 밖에는 `null` |
| `….screen_roi[]` | 원본 위에 표시한 부위. 좌표는 원본의 왼쪽 위를 (0, 0), 오른쪽 아래를 (1, 1)로 본 비율이다. `RECT`는 `normalized_bbox` `[x, y, 너비, 높이]`, `FREEHAND`와 `POINT`는 `points` `[[x, y], …]` |
| `….expert_response.record_type` | `VIDEO_AUDIO` / `AUDIO` |
| `….expert_response.media_file` | 답변 파일 이름 |
| `….expert_response.transcript_status` | `PENDING`, `DONE`, `FAILED` |
| `….expert_response.transcript[]` | 보낼 때의 자막. **사용자가 고친 문장일 수 있다.** 지금은 답변 전체가 한 덩어리다 |
| `….expert_response.sync_events[]` | 녹화 중 원본을 재생·정지·이동한 기록. `t_ms`는 답변의 시각, `position_ms`는 원본의 위치다 |
| `uploads[]` | 이 세션에 필요한 원본과 답변의 업로드. 세션 정보 자신은 없다 |
| `uploads[].crc32` | CRC-32(IEEE, zlib과 같음). 16진수 소문자 8자리 |

### 5.3 CARO 인과 범위 코드 (`scope`)

질문이 어떤 논리 요소를 듣고자 하는지를 글자의 조합으로 나타낸다.

| 글자 | 뜻 |
|---|---|
| `C` (Context, 조건) | 배관 규격, 루트 갭, 단차, 계측 환경 등 초기·실시간 작업 조건 |
| `A` (Action, 조치) | 전류·전압 조정, 위빙 폭·속도 변경, 패스 분할 등 물리적 제어 행위 |
| `R` (Reasoning, 근거) | 왜 그렇게 판단하고 조치했는가에 대한 명장의 물리적·경험적 근거 |
| `O` (Outcome, 결과) | 비드 외관, 오목 비드 결함, 침투탐상(PT)·UT 합격 여부 등 품질 결과 |

- 0~4자의 대문자 문자열이다. 같은 글자는 한 번만 들어간다. 고르지 않으면 `""`다.
- **사용자가 고른 순서가 곧 값이다.** `"CAR"`와 `"RAC"`는 다르다. 정렬하지 않고 그대로 저장한다.

### 5.4 저장할 때 주의할 점

- **ID는 기기가 시각으로 만든다.** `session_id`와 `file_id`는 다른 사용자의 것과 겹칠 수 있다. 세션은 사용자와 `session_id`로, 원본은 거기에 `file_id`를 더해 구분한다. `annotation_id`는 세션 안에서만 유일하다.
- **파일은 `uploads[].upload_id`로 찾는다.** 사용자가 이미 올라간 원본을 다른 인터뷰로 옮기면 다시 올리지 않으므로, 업로드 메타데이터의 `session_id`가 세션 정보의 것과 다를 수 있다.
- **다시 녹화하면 `annotation_id`는 그대로이고 `upload_id`가 바뀐다.** 같은 답변의 업로드가 여러 개면 최신 `revision`의 `uploads[]`에 적힌 것만 쓴다.
- **최신 `revision`이 전부다.** 이전 것과 합치지 않는다. 최신 세션 정보에 없는 답변, 질문, 답변자는 지운 것이다.
- 질문이나 답변의 배열 순서를 바꾸지 않는다.
- 답변자는 이름 문자열로만 구분한다. 사람 ID는 없다.

## 6. 서버가 스스로 하는 일

### 6.1 완료 판단 (`GetSessionStatus`)

| 상태 | 조건 |
|---|---|
| `WAITING_FILES` | 세션 정보나 `uploads[]`의 파일이 아직 다 오지 않음 |
| `COMPLETE` | 세션 정보와 `uploads[]`의 파일이 모두 오고, 크기와 CRC32가 맞음 |
| `REJECTED` | 6.2의 검사에 걸림. `reason`에 이유를 적는다 |

- 앱은 완료를 따로 요청하지 않는다. 파일이 다 오면 서버가 판단한다.
- `origin`이 `TKMS_SERVER`인 원본은 올라오지 않으므로 기다리지 않는다.
- 크기나 CRC32가 다르면 그 파일만 `GetUploadStatus`에서 `CORRUPT`로 준다. 앱은 그 파일만 다시 올린다.
- 답변이 없는 질문이나 답변자가 있어도 완료다.

### 6.2 세션 정보 검사

**보낸 세션 정보**가 아래와 같으면 `REJECTED`다. 임시저장(16)에는 적용하지 않는다.

- `source_files[]`가 비어 있다.
- `tacit_annotations[].interviewee`가 `metadata.interviewees[]`에 없다.
- 같은 `(file_id, question, interviewee)`의 답변이 두 개다.
- `scope`에 `C`, `A`, `R`, `O`가 아닌 글자가 있거나 같은 글자가 두 번 나온다. 필드가 없으면 `""`로 읽는다.
- `origin`이 `TKMS_SERVER`인 `file_id`가 없거나 그 사용자가 볼 수 없는 에셋이다.

### 6.3 자막 (STT)

- 답변이 도착하면 바로 시작한다. 세션 정보를 기다리지 않는다. 영상 답변의 음성 분리도 서버가 한다.
- **앱은 `보내기` 전에도 자막을 요청한다.** 세션 정보가 없다고 오류를 주지 말고 `PENDING`으로 답한다.
- 다시 녹화한 답변은 새 파일의 자막을 준다.
- 세션 정보가 오면 `keywords`, `job`을 용어 힌트로 써서 한 번 더 처리하는 것을 제안한다.
- 녹화 하나에는 답변자 한 명만 있다. 화자를 나눌 필요가 없다.

앱은 열려 있는 동안 상태 조회(8~10)를 2초 간격으로 부를 계획이다.

## 7. 서버 파일 고르기

### 7.1 목록 (`ListAssets`)

Connect의 JSON으로 부르면 이름은 lowerCamelCase이고 `int64`는 문자열이다.

```json
// 요청
{ "query": "루트패스", "pageToken": "" }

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

- 최근 수정 순으로 주고, 시각이 같으면 `asset_id`로 순서를 고정한다. 한 쪽은 10개(제안)다.
- `query`는 이름의 부분 일치다. 영문 대소문자를 가리지 않는다. 빈 값이면 전부다.
- **한글은 저장과 검색 모두 NFC로 맞춘다.** macOS에서 올린 이름은 자모가 나뉜 NFD일 수 있어 맞추지 않으면 찾지 못한다.
- 검색칸의 글자가 바뀔 때마다 부르므로 요청이 짧은 간격으로 이어진다.
- 쪽 사이에 에셋이 늘거나 줄어도 겹치거나 빠지지 않게 커서로 `page_token`을 만든다.
- 로그인한 사용자가 볼 수 있고, 앱이 열 수 있는 형식(4.3의 원본)인 것만 준다.

### 7.2 받기 (`GetDownloadUrl`, `GET`)

- `asset_id`를 `file_id`에 그대로 넣어 부른다. 고른 에셋은 세션 정보에 `"origin": "TKMS_SERVER", "file_id": "AST_000812"`로 온다.
- `GET`은 `Content-Length`를 준다. 앱이 진행률을 보인다. `Range`와 `ETag`도 지원하는 것을 제안한다.
- **내용이 바뀌면 새 `asset_id`를 준다.** 답변이 원본의 시각, 쪽, 좌표를 가리키므로 같은 ID의 내용이 바뀌면 이미 녹화한 답변이 어긋난다. 이름만 바뀌면 ID는 그대로다.
- 세션에 쓰인 에셋은 지우지 않는다. 지웠다면 `not_found`를 준다.
- 같은 에셋을 여러 사용자와 세션이 쓸 수 있다.

## 8. 인터뷰 목록과 임시저장

앱의 첫 화면은 인터뷰 목록이다. **보낸 인터뷰와 아직 보내지 않은 인터뷰를 `ListInterviews` 하나로 조회한다.**

서버는 기기에만 있는 인터뷰를 알 수 없다. 그래서 앱이 인터뷰를 만들거나 고칠 때마다 `SaveDraft`로 서버에도 임시저장한다. 상태는 서버가 임시저장과 전송 기록을 보고 계산한다.

### 8.1 상태

| 상태 | 뜻 |
|---|---|
| `DRAFT` | 임시저장. 아직 보내지 않았거나, 보낸 뒤 다시 고쳤다 |
| `WAITING_FILES` | 세션 정보는 왔고 파일을 기다린다 |
| `COMPLETE` | 모두 도착했다 |
| `REJECTED` | 거부됐다. `reason`에 이유가 있다 |

뒤의 셋은 `GetSessionStatus`(6.1)와 같은 판단이다. proto의 값은 이름이 겹치지 않게 `INTERVIEW_STATUS_`를 앞에 붙인다.

**`DRAFT`인지는 `revision`으로 가른다.** 임시저장의 `revision`은 앱이 마지막으로 보낸 번호다. 한 번도 보내지 않았으면 0이다. 임시저장과 세션 정보는 도착 순서가 바뀔 수 있으므로 도착한 시각으로 판단하지 않는다.

| 서버에 있는 것 | 상태 |
|---|---|
| 임시저장만 있음 | `DRAFT` |
| 세션 정보만 있음 | 6.1의 판단 |
| 둘 다 있고, 임시저장의 `revision` < 받은 세션 정보의 최신 `revision` | 6.1의 판단. 임시저장은 보내기 전의 것이다 |
| 둘 다 있고, 임시저장의 `revision` ≥ 받은 세션 정보의 최신 `revision` | `DRAFT`. 보낸 뒤 고쳤거나, 세션 정보가 아직 오는 중이다 |

예: 1번을 보낸 뒤 고치면 `revision: 1`인 임시저장이 오고 `DRAFT`가 된다. 다시 보내 2번 세션 정보가 도착하면 6.1의 판단으로 바뀐다.

### 8.2 임시저장 (`SaveDraft`)

| 필드 | 뜻 |
|---|---|
| `session_json` | 5장의 세션 정보와 같은 구조의 JSON |
| `base_version` | 앱이 마지막으로 받은 임시저장의 버전. 처음이면 0 |
| `save_id` | 저장 한 번마다 새로 만드는 값 |

- 없으면 만들고, 있으면 통째로 바꾸고, 1 커진 `version`을 돌려준다.
- **미완성이어도 받는다.** 5장과 다른 점은 아래와 같다.
  - `source_files[]`가 비어 있을 수 있고, 이때 `source_info`는 `null`이다.
  - 파일이 없을 때 준비한 질문은 `expected_questions[].file_id`가 `""`다.
  - 앱이 넣는 기본 질문(`is_default: true`)은 넣지 않는다.
  - `tacit_annotations[]`, `uploads[]`, `interviewees[]`가 비어 있을 수 있다.
- **같은 `save_id`가 다시 오면 다시 저장하지 않고 앞의 결과를 준다.** 응답을 받지 못한 앱이 같은 요청을 다시 보낼 수 있다.
- `base_version`이 서버의 버전과 다르면 저장하지 않고 `aborted`를 준다. 다른 기기에서 먼저 고친 것이다.
- 삭제한 인터뷰면 `not_found`를 준다. 다시 만들지 않는다.
- 파일은 담지 않는다. 원본과 답변은 지금처럼 5~7로 올라오고 `uploads[]`의 `upload_id`로 이어진다. **임시저장이 가리키는 업로드는 보내기 전이라도 지우지 않는다.**
- 앱은 고칠 때마다가 아니라 입력이 멈춘 뒤 몇 초에 한 번 모아서 보낸다.

### 8.3 목록 조회 (`ListInterviews`)

```json
// 요청: 동영상이면서 답변자가 정명장이거나 박명장인 인터뷰의 첫 쪽
{ "filter": { "mediaTypes": ["VIDEO"], "interviewees": ["정명장", "박명장"] }, "pageToken": "", "timeZone": "Asia/Seoul" }

// 응답
{
  "interviews": [
    {
      "sessionId": "S_1766900000000", "title": "탱크용접 작업영상", "status": "INTERVIEW_STATUS_DRAFT",
      "files": [{ "fileId": "FILE_1766900000001", "fileName": "탱크용접_작업영상.mp4", "mediaType": "VIDEO", "origin": "LOCAL" }],
      "subject": "초층 처짐 방지", "job": "TK205_01-LD",
      "interviewer": "이엔지니어", "interviewees": ["정명장"],
      "dateMs": "1766900000000", "questionCount": 2, "answerCount": 0,
      "sentRevision": 0, "draftVersion": 3
    },
    {
      "sessionId": "S_1766800000000", "title": "곡가공 가열선", "status": "INTERVIEW_STATUS_COMPLETE",
      "files": [{ "fileId": "AST_000812", "fileName": "EX006_루트패스_용융풀_03.mp4", "mediaType": "VIDEO", "origin": "TKMS_SERVER" }],
      "subject": "가열선 간격", "job": "HF201_01-LH",
      "interviewer": "이엔지니어", "interviewees": ["박명장"],
      "dateMs": "1766800000000", "questionCount": 3, "answerCount": 3,
      "sentRevision": 1, "draftVersion": 5
    }
  ],
  "nextPageToken": "",
  "totalCount": 2,
  "options": {
    "mediaTypes": ["VIDEO", "PDF"], "interviewees": ["정명장", "박명장", "김명장"], "interviewers": ["이엔지니어"],
    "months": ["2026-12", "2026-11"], "subjects": ["초층 처짐 방지", "가열선 간격"], "jobs": ["TK205_01-LD", "HF201_01-LH", ""]
  }
}
```

**무엇을 주나**

- 로그인한 사용자가 만든 인터뷰 전부다. 임시저장과 보낸 것을 나누어 부르지 않는다. 삭제한 것은 뺀다.
- 인터뷰마다 한 줄이다. 임시저장과 세션 정보가 모두 있으면 8.1에서 상태를 정한 쪽의 내용을 준다.
- 세션 정보와 임시저장 없이 파일만 먼저 도착한 `session_id`는 넣지 않는다.
- `date_ms`(인터뷰한 시각, 없으면 만든 시각) 내림차순이고, 같으면 `session_id`로 순서를 고정한다. 한 쪽은 20개(제안)다.
- `questionCount`는 준비한 질문, `answerCount`는 답변의 수다. 앱은 이 값으로 임시저장을 `준비됨`, `태깅 중` 등으로 나누어 보인다.

**거르는 규칙**

- 한 필드 안의 값은 하나라도 맞으면 되고(또는), 서로 다른 필드와 `query`는 모두 맞아야 한다(그리고). 빈 필드는 거르지 않는다.
- `query`는 제목, 파일 이름, 주제, 답변자, 질문자의 부분 일치다. 대소문자와 NFC는 7.1과 같다.
- 빈 문자열(`""`)은 값이 없는 인터뷰를 찾는다. 형식의 `MEDIA_TYPE_UNSPECIFIED`는 파일이 없는 인터뷰다.
- `scopes`는 CARO 코드(5.3)를 한 글자씩 받는다. 질문 하나라도 그 글자가 있으면 맞는다. 순서는 따지지 않는다. `"R"`은 `"CAR"`와 `"RO"`에 모두 맞는다.
- 날짜 범위는 앱이 기기의 시간대로 계산해 보낸다.
- `page_token`은 같은 `filter`에서만 유효하다.

**필터에서 고를 값 (`options`)**

- 쪽을 나누면 앱이 목록에서 값을 모을 수 없으므로 같은 응답에 담는다. 첫 쪽(`page_token`이 빈 값)에만 준다.
- 지금 건 조건과 관계없이 사용자의 인터뷰 전체에서 모은다. 많이 쓴 순이고, 값이 없는 인터뷰가 있으면 `""`를 끝에 넣는다.
- `months`는 요청의 `time_zone`으로 나눈 달이고 최근 순이다.

### 8.4 열기 (`GetInterview`)

앱은 이 기기에 저장된 인터뷰면 부르지 않는다. 앱을 다시 설치했거나 다른 기기에서 만든 인터뷰를 열 때 부른다.

- 8.1에서 상태를 정한 쪽의 `session_json`과 `draft_version`, `sent_revision`, `status`를 준다.
- 원본과 답변 파일은 `GetDownloadUrl`로 받는다. 에셋은 `file_id`로, 기기에서 올린 파일은 `uploads[]`의 `upload_id`로 부른다. `file_id`는 인터뷰끼리 겹칠 수 있기 때문이다.
- 아직 다 올라오지 않은 파일은 받을 수 없다. `GetDownloadUrl`이 `failed_precondition`을 주면 앱은 다른 기기에서 전송 중이라고 안내한다.

### 8.5 삭제 (`DeleteInterview`)

- 보낸 적이 없으면 임시저장과, 다른 인터뷰가 쓰지 않는 업로드를 지운다.
- **보낸 적이 있으면 그 사용자의 목록에서만 숨기고 전송된 데이터는 지우지 않는다** (제안).
- 이미 없는 인터뷰여도 성공으로 답한다.
- 삭제한 뒤 늦게 도착한 임시저장이나 업로드로 되살리지 않는다.

### 8.6 통신이 끊겼을 때

현장에서는 통신 없이 인터뷰를 만들 수 있다. 이때 만든 인터뷰는 `SaveDraft`가 성공할 때까지 서버에 없다.

- 앱은 연결되면 밀린 `SaveDraft`를 먼저 보내고 `ListInterviews`를 부른다. 그래서 **연결된 상태에서는 목록이 API 하나로 완성된다.**
- 끊긴 동안에는 마지막으로 받은 목록과 기기의 인터뷰를 보인다. 서버가 할 일은 없다.
- 밀린 `SaveDraft`가 한꺼번에 여러 건 올 수 있다.

## 9. RPC 오류 코드

| Connect 코드 | 언제 | 앱의 동작 |
|---|---|---|
| `unauthenticated` | 토큰이 만료되거나 무효, 로그인 정보가 틀림 | 토큰을 갱신하고 한 번 다시 부른다. 갱신도 거부되면 로그인 화면으로 간다 |
| `permission_denied` | 볼 권한이 없음 | 실패를 안내한다 |
| `not_found` | 받을 파일이 없음, 삭제한 인터뷰 | 받지 못했다고 안내한다. 삭제한 인터뷰면 목록을 다시 부른다 |
| `failed_precondition` | 파일이 아직 다 올라오지 않음 | 전송 중이라고 안내한다 |
| `aborted` | 다른 기기에서 먼저 고친 임시저장 | 서버의 것을 받아 사용자에게 고르게 한다 |
| `invalid_argument` | `page_token` 등이 잘못됨 | 첫 쪽부터 다시 부른다 |
| `unavailable`, `deadline_exceeded` | 서버가 바쁘거나 늦음 | `다시 시도`를 보인다 |

검색 결과가 없는 것은 오류가 아니다. 빈 목록을 준다. 응답은 10초 안에 주는 것을 제안한다.

## 10. 함께 정할 것

**먼저: 답에 따라 문서 전체가 바뀐다**

- [ ] 회사 통합 로그인을 쓰는가
- [ ] Connect RPC를 쓰는가, REST를 쓰는가
- [ ] 세션 정보를 JSON으로 받는가(지금 앱), Protobuf로 받는가

**① 로그인과 전송**

- [ ] 업로드 토큰을 주는 API의 이름과 형태
- [ ] 접근, 갱신, 업로드 토큰의 수명. 로그아웃 뒤에도 업로드 토큰을 살려 둘지
- [ ] 업로드 한 건의 최대 크기, 인터뷰 하나의 최대 파일 수
- [ ] 끝나지 않은 업로드의 보관 기간(제안 14일)과, 끝난 업로드를 `upload_id`로 찾을 수 있는 기간
- [ ] `media_type`의 값. 업로드 메타데이터는 확장자(`mp4`), 세션 정보는 형식(`VIDEO`)이라 서로 다르다
- [ ] 답변자 ID. 이름만으로는 동명이인과 오타를 구분하지 못한다. 서버에 사람 목록이 있으면 ID로 바꾸는 것을 제안한다
- [ ] `metadata.interviewee`를 뺄지. `interviewees[0]`과 같은 값이다
- [ ] CARO 코드를 답변에도 둘지. 지금은 질문에만 있어 듣고자 하는 범위를 뜻하고, 실제 답변의 내용과 다를 수 있다

**② 인터뷰 목록**

- [ ] 다른 사람이 만든 인터뷰도 보일지 (제안: 내 것만)
- [ ] 다른 기기의 임시저장을 이어서 고칠 수 있게 할지, 보기만 할지. 고칠 수 있게 하면 `aborted`일 때 어느 쪽을 남길지 사용자가 골라야 한다
- [ ] 보낸 인터뷰를 삭제하면 목록에서만 숨길지, 데이터도 지울지
- [ ] 오래된 임시저장의 보관 기간
- [ ] `ListInterviews`의 한 쪽 개수 (제안 20)

**④ 자막**

- [ ] 자막의 상태를 답변마다 줄지. 답변은 하나씩 올라오므로 세션 전체의 상태 하나로는 어느 답변이 끝났는지 알 수 없다. 답변마다 주는 것을 제안하고 부록 A도 그렇게 적었다
- [ ] 자막의 시간 단위 (제안: 답변 시작부터의 밀리초)

**⑤ 서버 파일**

- [ ] 에셋 저장소가 TKMS 안인지 별도 시스템인지, `asset_id`의 형식
- [ ] 사용자마다 볼 수 있는 범위, 세션에 쓰인 에셋의 보관, 받을 수 있는 최대 크기


## 부록 A. 메시지 초안

```proto
syntax = "proto3";
package tkms.tagger.v1;

service AuthService {
  rpc Login(LoginRequest) returns (LoginResponse);
  rpc Refresh(RefreshRequest) returns (RefreshResponse);
  rpc Logout(LogoutRequest) returns (LogoutResponse);
  rpc IssueUploadToken(IssueUploadTokenRequest) returns (IssueUploadTokenResponse);  // 가칭
}
service HealthService { rpc Ping(PingRequest) returns (PingResponse); }
service MediaService {
  rpc GetUploadStatus(GetUploadStatusRequest) returns (GetUploadStatusResponse);
  rpc GetDownloadUrl(GetDownloadUrlRequest) returns (GetDownloadUrlResponse);
}
service SessionService {
  rpc GetSessionStatus(GetSessionStatusRequest) returns (GetSessionStatusResponse);
  rpc ListInterviews(ListInterviewsRequest) returns (ListInterviewsResponse);
  rpc SaveDraft(SaveDraftRequest) returns (SaveDraftResponse);
  rpc GetInterview(GetInterviewRequest) returns (GetInterviewResponse);
  rpc DeleteInterview(DeleteInterviewRequest) returns (DeleteInterviewResponse);
}
service TranscriptionService {
  rpc GetTranscription(GetTranscriptionRequest) returns (GetTranscriptionResponse);
}
service AssetService { rpc ListAssets(ListAssetsRequest) returns (ListAssetsResponse); }  // 가칭

// 인증
message LoginRequest { string login_id = 1; string password = 2; }
message LoginResponse { string access_token = 1; string refresh_token = 2; string user_id = 3; string user_name = 4; }
message RefreshRequest { string refresh_token = 1; }
message RefreshResponse { string access_token = 1; string refresh_token = 2; }
message LogoutRequest { string refresh_token = 1; }
message LogoutResponse {}
message IssueUploadTokenRequest {}
message IssueUploadTokenResponse { string upload_token = 1; int64 expires_at_ms = 2; }

message PingRequest {}
message PingResponse { int64 server_time_ms = 1; }

// 전송 확인
message GetUploadStatusRequest { string upload_id = 1; }
message GetUploadStatusResponse {
  enum Status { STATUS_UNSPECIFIED = 0; RECEIVING = 1; DONE = 2; CORRUPT = 3; EXPIRED = 4; }
  string upload_url = 1;
  int64 offset = 2;
  Status status = 3;
}
message GetSessionStatusRequest { string session_id = 1; }
message GetSessionStatusResponse {
  enum Status { STATUS_UNSPECIFIED = 0; WAITING_FILES = 1; COMPLETE = 2; REJECTED = 3; }
  Status status = 1;
  repeated string missing_upload_ids = 2;  // 아직 오지 않은 원본과 답변
  string reason = 3;                       // REJECTED의 이유
}

// 자막
enum TranscriptStatus { TRANSCRIPT_STATUS_UNSPECIFIED = 0; PENDING = 1; DONE = 2; FAILED = 3; }
message GetTranscriptionRequest { string session_id = 1; }
message GetTranscriptionResponse { repeated AnswerTranscript answers = 1; }
message AnswerTranscript {
  string annotation_id = 1;
  TranscriptStatus status = 2;
  repeated Utterance utterances = 3;
}
message Utterance { int64 start_ms = 1; int64 end_ms = 2; string text = 3; double confidence = 4; }

// 서버 파일
enum MediaType { MEDIA_TYPE_UNSPECIFIED = 0; VIDEO = 1; PDF = 2; IMAGE = 3; TEXT = 4; }
message ListAssetsRequest { string query = 1; string page_token = 2; }  // page_token이 비면 첫 쪽
message ListAssetsResponse { repeated Asset assets = 1; string next_page_token = 2; }  // 비면 마지막 쪽
message Asset {
  string asset_id = 1;
  string name = 2;          // 확장자를 포함한 이름
  MediaType media_type = 3;
  int64 size = 4;           // 바이트
  int64 updated_at_ms = 5;  // Unix ms
}
message GetDownloadUrlRequest {
  oneof target {
    string file_id = 1;    // 에셋
    string upload_id = 2;  // 기기에서 올린 원본과 답변
  }
}
message GetDownloadUrlResponse { string url = 1; }

// 인터뷰 목록과 임시저장
enum InterviewStatus {
  INTERVIEW_STATUS_UNSPECIFIED = 0;
  INTERVIEW_STATUS_DRAFT = 1;
  INTERVIEW_STATUS_WAITING_FILES = 2;
  INTERVIEW_STATUS_COMPLETE = 3;
  INTERVIEW_STATUS_REJECTED = 4;
}
message ListInterviewsRequest {
  InterviewFilter filter = 1;  // 비우면 전부
  string page_token = 2;       // 빈 값이면 첫 쪽
  string time_zone = 3;        // options.months를 나누는 시간대. 예: Asia/Seoul
}
message InterviewFilter {
  string query = 1;
  repeated MediaType media_types = 2;
  repeated string interviewees = 3;
  repeated string interviewers = 4;
  repeated TimeRange dates = 5;
  repeated string subjects = 6;
  repeated string jobs = 7;
  repeated string scopes = 8;  // "C", "A", "R", "O" 한 글자씩. ""는 고르지 않은 인터뷰
}
message TimeRange { int64 from_ms = 1; int64 to_ms = 2; }  // from 이상 to 미만. to가 0이면 끝이 없다
message ListInterviewsResponse {
  repeated InterviewSummary interviews = 1;
  string next_page_token = 2;  // 빈 값이면 마지막 쪽
  int32 total_count = 3;       // 조건에 맞는 전체 개수
  FilterOptions options = 4;   // 첫 쪽에만
}
message InterviewSummary {
  string session_id = 1;
  string title = 2;
  InterviewStatus status = 3;
  string reason = 4;                 // REJECTED의 이유
  repeated InterviewFile files = 5;  // 묻는 순서. 파일이 없으면 빈 목록
  string subject = 6;
  string job = 7;
  string interviewer = 8;
  repeated string interviewees = 9;
  int64 date_ms = 10;
  int32 question_count = 11;
  int32 answer_count = 12;
  int32 sent_revision = 13;          // 받은 세션 정보의 최신 revision. 없으면 0
  int32 draft_version = 14;          // 임시저장이 없으면 0
}
message InterviewFile { string file_id = 1; string file_name = 2; MediaType media_type = 3; string origin = 4; }
message FilterOptions {
  repeated MediaType media_types = 1;
  repeated string interviewees = 2;
  repeated string interviewers = 3;
  repeated string months = 4;        // "2026-12"
  repeated string subjects = 5;
  repeated string jobs = 6;
}
message SaveDraftRequest { string session_json = 1; int32 base_version = 2; string save_id = 3; }
message SaveDraftResponse { int32 version = 1; }
message GetInterviewRequest { string session_id = 1; }
message GetInterviewResponse {
  string session_json = 1;
  InterviewStatus status = 2;
  int32 sent_revision = 3;
  int32 draft_version = 4;
}
message DeleteInterviewRequest { string session_id = 1; }
message DeleteInterviewResponse {}
```
