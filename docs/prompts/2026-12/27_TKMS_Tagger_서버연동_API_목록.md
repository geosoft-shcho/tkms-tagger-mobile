# TKMS Tagger 서버 연동 API 목록

작성일 2026-12-27. 앱 커밋 `570e919` 기준. 9장은 2026-12-28에 앱 커밋 `083e606` 기준으로 더했다. 같은 날 서버 파일 목록(6번)을 에셋 목록으로 바꾸고, 그 계약을 10장에 더했다. 11장은 앱 커밋 `6def716`(로그아웃 때 사용자 상태 비우기, 앱 전환 처리, 개발용 상황 바꾸기 제거) 기준으로 더했다. 12장(인터뷰 목록 조회)은 2026-12-29에 더했다.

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
| 2 | `AuthService.Refresh` | 갱신 토큰 | 새 접근 토큰, 새 갱신 토큰 | 로그인 유지, 만료 판단 | 연결되면 늘 성공 (거부는 아직 없음) |
| 3 | `AuthService.Logout` | 갱신 토큰 | 없음 | 계정 창 | 기기의 토큰을 지우고 사용자 상태를 비움. 업로드는 계속 (11장) |
| 4 | 업로드 토큰 발급 (**초안에 없음**) | 접근 토큰 | 업로드 전용 짧은 토큰, 만료 시각 | 모든 파일 올리기 | 고정된 가짜 토큰 |
| 5 | `HealthService.Ping` | 없음 | 서버 시각 | 통신 상황 안내 | 로컬 서버 `/health` |
| 6 | `AssetService.ListAssets` (미정, 10장) | `query`, `page_token` | 에셋 목록(ID, 이름, 형식, 크기, 수정 시각), 다음 페이지 | 파일 추가의 `서버에서 고르기` | 샘플 에셋 목록 |
| 7 | `MediaService.GetDownloadUrl` | `file_id` | 받기 주소 | 서버 파일 열기, 서버에서 고른 에셋 받기 | 앱에 든 샘플 복사 |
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
| `metadata` | 제목, 주제, 상황, 작업, 질문자, 답변자, 키워드, 태그 |
| `expected_questions[]` | 준비한 질문과 원본에서의 위치 |
| `tacit_annotations[]` | 답변마다 질문, 답변자, 구간 또는 쪽, 부위, 자막, 녹화 중 원본 조작 |
| `uploads[]` | 원본과 답변의 `upload_id`, 크기, CRC32(16진수 8자리) |

전체 예시는 앱의 확인·전송 화면에서 `{ }` 버튼을 누르면 볼 수 있다.

## 4. 서버가 스스로 해야 할 일

- **무결성 검사**: `uploads[]`의 크기, CRC32를 받은 파일과 비교한다. 다르면 그 파일만 `CORRUPT`로 표시한다.
- **세션 완료**: 세션 정보와 거기 적힌 파일이 모두 도착해 검사를 통과하면 `COMPLETE`로 바꾼다. `origin`이 `TKMS_SERVER`인 원본은 올라오지 않으므로 기다리지 않는다(10.4). 앱은 완료를 따로 요청하지 않는다.
- **순서 무관**: 답변이 세션 정보보다 먼저 와도 받아 둔다. 세션 정보가 여러 개면 `revision`이 가장 높은 것을 쓴다.
- **STT**: 답변이 도착하면 바로 시작한다. 영상 답변의 음성 분리도 서버가 한다. 세션 정보가 오면 키워드, 태그, 작업을 용어 힌트로 써서 한 번 더 처리한다.
- **보관 만료**: 끝나지 않은 업로드는 마지막으로 받은 뒤 14일(제안값) 보관하고, 지나면 `410`을 돌려준다.
- **동시 요청**: 업로드 하나에 `PATCH`는 하나만 받는다. 끊긴 연결의 잠금은 30초(제안값) 안에 푼다.

## 5. 초안에서 보완할 점

1. **업로드 토큰 API가 없다.** 명세는 로그인 토큰과 분리하라고 하지만 `.proto` 초안에 빠져 있다.
2. **서버 파일 목록은 `ListFiles` 대신 에셋 목록으로 바꾼다.** 앱은 `서버에서 고르기`에서 에셋을 이름으로 찾아 고른다(2026-12-28). 그래서 `query`(이름 검색)와 형식(`media_type`)이 필요하고, 최근 수정 순으로 준다. 에셋 ID는 인터뷰의 `file_id`가 되고 받기(7, 14)에도 그대로 쓴다. 주제, 작업, 답변자, 태그는 앱이 인터뷰를 준비할 때 채우므로 에셋 목록에는 없어도 된다. 계약은 10장에 있고, `docs/design.md`의 `ListFiles` 초안은 10.2로 대신한다.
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
4. **서버 파일**: 6, 7, 14 (10장)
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
- [ ] 에셋 저장소, 권한, 검색 범위, 내용이 바뀐 에셋과 지운 에셋의 처리 (10.7)
- [ ] 로그아웃 때 이미 준 업로드 토큰을 살려 둘지, 끝난 업로드를 `upload_id`로 얼마나 찾을 수 있게 둘지 (11.4)
- [ ] 인터뷰 목록을 서버에서도 조회할지 (12.4)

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
- [ ] 검색 범위: 이름만인지, 폴더·태그도 찾는지 (앱은 이름만)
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
| 로그인, 또는 저장된 로그인으로 앱 시작 | 그 사용자의 인터뷰와 전송 기록을 읽고, 끝나지 않은 업로드를 다시 맡긴다. 통신 확인을 시작하고 토큰을 갱신한다 | 11~13 (남은 업로드), 5, 2 |
| 앱이 백그라운드로 감 | 통신 확인(Ping)을 멈춘다. 운영체제에 맡긴 업로드는 계속 간다 | 12 (운영체제가) |
| 앱이 다시 보임 | 로그인 상태면 통신 확인을 다시 시작하고, 토큰을 갱신하고, 기다리던 업로드를 다시 맡긴다 | 5, 2, 11~13 |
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

## 12. 인터뷰 목록 조회 (필터)

지금 인터뷰 목록은 기기에 저장한 것이고 서버를 부르지 않는다. 그래서 1장의 표와 요약의 개수에는 넣지 않았다. 다른 기기의 인터뷰까지 보려고 서버 조회를 더한다면 아래 하나로 만든다. **형식별, 태그별, 인물별처럼 보기 방식마다 API를 나누지 않는다.**

### 12.1 메시지 초안

```proto
service SessionService {
  rpc ListInterviews(ListInterviewsRequest) returns (ListInterviewsResponse);
}

message ListInterviewsRequest {
  InterviewFilter filter = 1;  // 비우면 전부
  string page_token = 2;       // 빈 값이면 첫 쪽
}
message InterviewFilter {
  string query = 1;                  // 제목, 파일 이름, 태그, 주제, 답변자, 질문자의 부분 일치
  repeated MediaType media_types = 2;
  repeated string tags = 3;
  repeated string interviewees = 4;
  repeated string interviewers = 5;
  repeated TimeRange dates = 6;
  repeated string subjects = 7;
  repeated string jobs = 8;
}
message TimeRange {
  int64 from_ms = 1;  // 이 시각부터 (Unix ms)
  int64 to_ms = 2;    // 이 시각 전까지. 0이면 끝이 없다
}
message ListInterviewsResponse {
  repeated InterviewSummary interviews = 1;
  string next_page_token = 2;  // 빈 값이면 마지막 쪽
  int32 total_count = 3;       // 조건에 맞는 전체 개수. `인터뷰 N개`에 쓴다
}
message InterviewSummary {
  string session_id = 1;
  string title = 2;
  repeated SourceFile files = 3;  // 이름과 형식. 순서가 묻는 순서다
  string subject = 4;
  string job = 5;
  string interviewer = 6;
  repeated string interviewees = 7;
  repeated string tags = 8;
  int64 date_ms = 9;  // 인터뷰한 시각. 없으면 준비한 시각
}
```

```json
// 동영상이면서 답변자가 정명장이거나 박명장인 인터뷰
{ "filter": { "mediaTypes": ["VIDEO"], "interviewees": ["정명장", "박명장"] } }
```

### 12.2 서버가 지켜야 할 동작

- 한 필드 안의 값은 하나라도 맞으면 되고(또는), 다른 필드와 `query`는 모두 맞아야 한다(그리고). 빈 필드는 거르지 않는다.
- 글자 목록의 빈 문자열(`""`)은 값이 없는 인터뷰를 뜻한다. 앱에는 `미지정`으로 보인다.
- 파일이 여럿이면 하나라도 그 형식이면 맞는다. 답변자와 태그도 같다.
- `date_ms` 내림차순으로 준다. 시각이 같으면 `session_id`로 순서를 고정한다.
- `오늘`, `이번 주`, `2026년 11월`은 앱이 기기의 시간대로 `TimeRange`를 만들어 보낸다. 서버는 시간대를 판단하지 않는다.
- `page_token`은 같은 `filter`에서만 유효하다. 대소문자와 NFC는 10.4와 같다.

### 12.3 지금 앱

| 계약 | 앱 (`lib/src/` 기준) |
|---|---|
| `InterviewFilter` | `domain/entities/interview_filter.dart`. 형식과 날짜는 화면의 이름으로 담으므로 연동할 때 `MediaType`과 `TimeRange`로 바꾼다 |
| `ListInterviews` | `domain/use_cases/browse_use_cases.dart`의 `find`. 기기의 목록을 거른다 |
| 고를 수 있는 값 | 같은 파일의 `optionsOf`. 기기의 인터뷰에서 모은다 |

### 12.4 서버 팀과 정할 것

- [ ] 서버의 인터뷰를 목록에 보일지. 보인다면 다른 사람의 인터뷰도 포함하는지
- [ ] 필터에서 고를 수 있는 값(태그, 인물, 주제, 작업)을 서버가 주는 방법. 쪽을 나누면 앱이 목록에서 모을 수 없다
