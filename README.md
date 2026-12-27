# TKMS Tagger 모바일

숙련자(명장)에게 작업 영상·도면·사진을 보여 주며 질문하고, 답변을 녹화해 원본의 구간과 부위에 연결하는 Flutter 앱이다. 대상은 iOS와 Android의 폰·태블릿이다.

TKMS 서버는 아직 없다. 로그인, 서버 파일 목록, STT 자막은 샘플로 동작하고, 파일 전송은 로컬 TUS 서버로 확인한다.

## 실행

Flutter 3.47 이상이 필요하다.

```bash
cp .env.example .env                              # 로컬 서버 주소. 비밀값을 넣지 않는다
flutter pub get
python3 scripts/tus_server/server.py --port 1080  # 다른 터미널에서
flutter run
```

- 샘플 계정: `engineer01` / `tagger2026` (다른 사용자는 `engineer02`)
- Android 에뮬레이터에서 Mac의 서버는 `10.0.2.2`다. 실제 기기는 `.env`를 Mac의 IP로 바꾼다.
- 에뮬레이터가 녹화를 시작할 때 멈추면 소리 없이 켠다: `emulator -avd <이름> -no-audio`
- 저장 공간이 부족하면 APK를 줄인다: `flutter build apk --debug --target-platform android-arm64`

### 웹에서 실행 (개발용)

에뮬레이터 없이 Chrome에서 화면과 동작을 확인한다. 로컬 TUS 서버가 꺼져 있으면 함께 켠다.

```bash
./scripts/run_web.sh
```

- 창 위의 `폰`, `태블릿`, `회전`으로 기기 크기와 방향을 바꾼다. 앱이 방향을 고정한 화면에서는 `회전`이 꺼진다.
- 터미널에서 `r`은 수정한 코드 반영, `R`은 다시 시작, `q`는 종료다.
- 녹화하려면 브라우저가 묻는 카메라와 마이크 권한을 허용한다.
- 파일은 메모리에만 있다. 새로 고치거나 다시 시작하면 녹화한 답변과 추가한 파일이 사라지고 샘플로 돌아간다.
- 서버 주소는 `http://localhost:1080`이다. 바꾸려면 `.env`에 `TUS_BASE_URL_WEB`을 넣는다.
- 백그라운드 전송, 앱 권한 화면, 실제 카메라 앱 촬영, 기기 성능은 웹에서 확인할 수 없다. 배포 전에는 기기나 에뮬레이터에서 확인한다.

## 확인

```bash
./scripts/agent_check.sh test                     # 정적 검사와 테스트
python3 scripts/tus_server/test_server.py         # TUS 서버
```

디버그 빌드의 로그인 화면과 계정 메뉴에 있는 `상황 바꾸기`로 통신 끊김, 느린 통신, 권한 거부 등을 흉내 낼 수 있다. 실제 업로드 장애는 서버에서 켠다.

```bash
curl -X POST 'localhost:1080/control?mode=drop&count=2'   # none, drop, slow, lost, expired, reject, down
```

## 문서

- [설계](docs/design.md): 구조, 상태 전이, 저장, `.proto` 초안
- [결정 기록](docs/decisions.md): 명세와 다른 점, 한계, 확인 필요 항목
- 명세와 와이어프레임: `docs/temp/`
