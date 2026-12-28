# TKMS Tagger 서버 연동 API 목록

작성일 2026-12-27. 앱 커밋 `570e919` 기준. 9장은 2026-12-28에 앱 커밋 `083e606` 기준으로 더했다. 같은 날 서버 파일 목록(6번)을 에셋 목록으로 바꿨다.

앱을 실제 TKMS 서버에 연결하려면 서버가 제공해야 하는 API를 정리한다. 앱 개발자와 서버 팀이 함께 본다. **모두 앱 쪽 제안이며 확정된 것이 없다.** 앱에서 서버를 연동하는 작업은 이 목록을 확정한 뒤 별도 작업 프롬프트로 진행한다.

- 메시지 정의: `docs/design.md`의 "`.proto` 초안"
- 전송 정책: `docs/temp/2026-12-24_TKMS_Tagger_Flutter_Prototype_Prompt.md`의 "서버 이어 올리기 정책"

## 요약

| 구분 | 개수 | 방식 |
|---|---|---|
| 조회와 요청 | 10 | Connect RPC (Protobuf) |
| 파일 올리기 | 3 | TUS 1.0.0 (core, creation, expiration) |
| 파일 받기 | 1 | HTTPS GET |

원본, 답변, 세션 정보는 모두 TUS로 올린다. 앱이 닫혀 있어도 전송이 끝나야 하기 때문이다. 그래서 세션 저장 API는 따로 없다.

## 1. 조회와 요청 (Connect RPC)

| # | API | 보내는 값 | 받는 값 | 쓰는 곳 | 지금 앱 |
|---|---|---|---|---|---|
| 1 | `AuthService.Login` | 아이디, 비밀번호 | 접근 토큰, 갱신 토큰, 사용자 ID와 이름 | 로그인 | 샘플 계정 |
| 2 | `AuthService.Refresh` | 갱신 토큰 | 새 접근 토큰, 새 갱신 토큰 | 로그인 유지, 만료 판단 | 흉내 |
| 3 | `AuthService.Logout` | 갱신 토큰 | 없음 | 계정 창 | 기기의 토큰만 지움 |
| 4 | 업로드 토큰 발급 (**초안에 없음**) | 접근 토큰 | 업로드 전용 짧은 토큰, 만료 시각 | 모든 파일 올리기 | 고정된 가짜 토큰 |
| 5 | `HealthService.Ping` | 없음 | 서버 시각 | 통신 상황 안내 | 로컬 서버 `/health` |
| 6 | `AssetService.ListAssets` (미정) | `query`, `page_token` | 에셋 목록(ID, 이름, 형식, 크기, 수정 시각), 다음 페이지 | 파일 추가의 `서버에서 고르기` | 샘플 에셋 목록 |
| 7 | `MediaService.GetDownloadUrl` | `file_id` | 받기 주소 | 서버 파일 열기 | 앱에 든 샘플 복사 |
| 8 | `MediaService.GetUploadStatus` | `upload_id` | 업로드 주소, 받은 위치, `RECEIVING`·`DONE`·`CORRUPT`·`EXPIRED` | 전송 재개, 손상된 파일 다시 올리기 | 없음 |
| 9 | `SessionService.GetSessionStatus` | `session_id` | `WAITING_FILES`·`COMPLETE`·`REJECTED`, 빠진 파일, 이유 | 전송 완료와 실패 표시 | 업로드 결과로만 판단 |
| 10 | `TranscriptionService.GetTranscription` | `session_id` | `PENDING`·`DONE`·`FAILED`, 답변별 시각이 붙은 문장 | 확인·전송의 STT 자막 | 고정 문구 |

**지켜야 할 동작**

- **로그인 실패**는 아이디·비밀번호 오류와 서버 오류를 구분해 돌려준다. 앱의 안내가 다르다.
- **토큰 갱신**에서 거부는 갱신 토큰이 무효일 때만 쓴다. 앱은 거부를 만료로 보고, 통신 오류는 로그인을 유지한다.
- **Ping**은 로그인 없이 응답한다. 앱은 10초 안에 응답이 없으면 실패로 본다.
- **상태 조회(8~10)** 는 앱이 열려 있을 때 2초 간격으로 부르는 것을 제안한다.

## 2. 파일 올리기와 받기

| # | API | 역할 | 지금 앱 |
|---|---|---|---|
| 11 | `POST /tus/files` | 업로드를 만들고 `201`, `Location`, `Upload-Expires`를 돌려준다. 같은 `upload_id`가 다시 오면 기존 주소를 돌려준다 | 로컬 서버로 동작 |
| 12 | `PATCH {업로드 주소}` | 2MB씩 이어 받고 새 `Upload-Offset`을 돌려준다. 도중에 끊겨도 받은 만큼 남긴다 | 로컬 서버로 동작 |
| 13 | `HEAD {업로드 주소}` | 받은 위치를 돌려준다. `Cache-Control: no-store` | 로컬 서버로 동작 |
| 14 | `GET {받기 주소}` | 원본을 받는다. `Range`와 `ETag`를 지원한다 | 로컬 서버로 일부 동작 (`Range` 없음) |

로컬 서버(`scripts/tus_server/server.py`)는 11~13의 참고 구현이다. 끊김, 느린 응답, 보관 만료, 거부를 켜서 앱의 반응을 볼 수 있다.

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
| `metadata` | 제목, 주제, 상황, 작업, 질문자, 답변자, 키워드, 태그 |
| `expected_questions[]` | 준비한 질문과 원본에서의 위치 |
| `tacit_annotations[]` | 답변마다 질문, 답변자, 구간 또는 쪽, 부위, 자막, 녹화 중 원본 조작 |
| `uploads[]` | 원본과 답변의 `upload_id`, 크기, CRC32(16진수 8자리) |

전체 예시는 앱의 확인·전송 화면에서 `{ }` 버튼을 누르면 볼 수 있다.

## 4. 서버가 스스로 해야 할 일

- **무결성 검사**: `uploads[]`의 크기, CRC32를 받은 파일과 비교한다. 다르면 그 파일만 `CORRUPT`로 표시한다.
- **세션 완료**: 세션 정보와 거기 적힌 파일이 모두 도착해 검사를 통과하면 `COMPLETE`로 바꾼다. 앱은 완료를 따로 요청하지 않는다.
- **순서 무관**: 답변이 세션 정보보다 먼저 와도 받아 둔다. 세션 정보가 여러 개면 `revision`이 가장 높은 것을 쓴다.
- **STT**: 답변이 도착하면 바로 시작한다. 영상 답변의 음성 분리도 서버가 한다. 세션 정보가 오면 키워드, 태그, 작업을 용어 힌트로 써서 한 번 더 처리한다.
- **보관 만료**: 끝나지 않은 업로드는 마지막으로 받은 뒤 14일(제안값) 보관하고, 지나면 `410`을 돌려준다.
- **동시 요청**: 업로드 하나에 `PATCH`는 하나만 받는다. 끊긴 연결의 잠금은 30초(제안값) 안에 푼다.

## 5. 초안에서 보완할 점

1. **업로드 토큰 API가 없다.** 명세는 로그인 토큰과 분리하라고 하지만 `.proto` 초안에 빠져 있다.
2. **서버 파일 목록은 `ListFiles` 대신 에셋 목록으로 바꾼다.** 앱은 `서버에서 고르기`에서 에셋을 이름으로 찾아 고른다(2026-12-28). 그래서 `query`(이름 검색)와 형식(`media_type`)이 필요하고, 최근 수정 순으로 준다. 에셋 ID는 인터뷰의 `file_id`가 되고 받기(7, 14)에도 그대로 쓴다. 주제, 작업, 답변자, 태그는 앱이 인터뷰를 준비할 때 채우므로 에셋 목록에는 없어도 된다.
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
| 10 | `data/repositories/transcription_repository_impl.dart`. 지금은 자막을 한 덩어리로 받아 문장별 시각을 담지 못한다 |

## 7. 권장 순서

1. **로그인과 전송**: 1, 2, 4, 5, 11~13. 답변이 실제 서버에 쌓인다
2. **완료 확인**: 8, 9와 무결성 검사
3. **자막**: 10과 STT
4. **서버 파일**: 6, 7, 14
5. **마무리**: 3

## 8. 서버 팀과 정할 것

먼저 정한다. 답에 따라 위 목록의 형태가 바뀐다.

- [ ] 로그인 방식: 회사 통합 로그인을 쓰는가
- [ ] 통신 방식: Connect RPC를 쓰는가, REST를 쓰는가

이어서 정한다.

- [ ] 접근 토큰, 갱신 토큰, 업로드 토큰의 수명
- [ ] 업로드 한 건의 최대 크기와 받는 형식 (앱의 원본: mp4, mov, jpg, jpeg, png, pdf, txt)
- [ ] 끝나지 않은 업로드의 보관 기간
- [ ] 인터뷰 하나에 넣을 수 있는 파일 수
- [ ] STT 결과의 시간 단위와 답변 연결 방식
- [ ] 5장의 보완할 점 5가지
- [ ] 답변자를 이름으로만 구분할지, 서버가 답변자 ID를 줄지 (9.4)
- [ ] `metadata.interviewee`(첫 번째 답변자)를 남길지 (9.4)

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
    { "file_id": "FILE_1", "question": "용융풀이 처질 때 무엇을 보나요?", "is_default": false, "ref_ms": 12000 },
    { "file_id": "FILE_1", "question": "토치 각도는 언제 바꾸나요?", "is_default": false, "ref_ms": 48000 }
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
- 앱의 파일 선택 화면은 이름 검색에 모든 답변자를 쓰지만, `답변자별` 묶기에는 첫 번째 답변자만 쓴다(`domain/use_cases/browse_use_cases.dart`). 여러 명을 모두 묶기에 넣을지는 앱에서 따로 정한다.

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
| 묶기와 검색 | `domain/use_cases/browse_use_cases.dart` |
