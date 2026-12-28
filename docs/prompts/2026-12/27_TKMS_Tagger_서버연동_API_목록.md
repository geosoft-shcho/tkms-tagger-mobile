# TKMS Tagger 서버 연동 API 목록

작성일 2026-12-27. 앱 커밋 `570e919` 기준.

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
| 6 | `MediaService.ListFiles` | `page_token` | 서버 파일 목록, 다음 페이지 | 파일 선택 | 샘플 목록 |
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
2. **`ListFiles`의 항목이 부족하다.** 초안은 ID, 이름, 크기, 수정 시각뿐이다. 파일 선택 화면은 서버 파일도 주제, 작업, 답변자, 태그로 묶고 검색하므로 이 항목과 인터뷰 상태가 필요하다.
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
| 6 | 담당 코드가 없다. 지금은 `data/datasources/local/sample_data.dart`가 목록을 채운다 |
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
