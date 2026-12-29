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

- 창 위의 `폰`, `태블릿`, `회전`으로 기기 크기와 방향을 바꾼다. 녹화 중이나 폰의 동영상 전체 화면처럼 방향을 고정한 때에는 `회전`이 꺼진다.
- 터미널에서 `r`은 수정한 코드 반영, `R`은 다시 시작, `q`는 종료다.
- 녹화하려면 브라우저가 묻는 카메라와 마이크 권한을 허용한다.
- 파일은 메모리에만 있다. 새로 고치거나 다시 시작하면 녹화한 답변과 추가한 파일이 사라지고 샘플로 돌아간다.
- 서버 주소는 `http://localhost:1080`이다. 바꾸려면 `.env`에 `TUS_BASE_URL_WEB`을 넣는다.
- 백그라운드 전송, 앱 권한 화면, 실제 카메라 앱 촬영, 기기 성능은 웹에서 확인할 수 없다. 배포 전에는 기기나 에뮬레이터에서 확인한다.

## 모바일 빌드

### 준비물

| 대상 | 필요한 것 |
| --- | --- |
| 공통 | Flutter 3.47 이상(Dart 3.13 이상), `.env` |
| Android | Android Studio와 Android SDK, JDK 17 이상. 기기는 Android 7.0(API 24) 이상 |
| iOS | macOS와 Xcode, Apple 개발자 계정. 기기는 iOS 15 이상 |

`flutter doctor`로 빠진 도구를 확인한다.

### 공통 순서

```bash
cp .env.example .env      # 처음 한 번. 빌드에 함께 들어가므로 비밀값을 넣지 않는다
flutter pub get
flutter devices           # 연결된 기기 확인
```

- `.env`는 앱 자산으로 묶인다. 없으면 빌드가 실패한다. 주소를 바꾸면 다시 빌드한다.
- `TUS_BASE_URL`은 기기에서 서버로 가는 주소다. 에뮬레이터는 `http://10.0.2.2:1080`, 실제 기기는 같은 Wi‑Fi에 있는 Mac의 IP(`http://192.168.x.x:1080`)로 쓴다.
- 버전은 `pubspec.yaml`의 `version`(`0.1.0+1` = 표시 버전 + 빌드 번호)을 따른다. 한 번만 바꿀 때는 `--build-name 0.1.1 --build-number 2`를 붙인다.

### Android

```bash
flutter run -d <기기 ID>                                    # 기기에 설치하고 실행
flutter build apk --debug                                   # 테스트 배포용 APK
flutter build apk --release --split-per-abi                 # 용량을 줄인 릴리스 APK
flutter build appbundle --release                           # Play 스토어용 AAB
```

- 결과물은 `build/app/outputs/flutter-apk/`(APK), `build/app/outputs/bundle/release/`(AAB)에 생긴다.
- 기기에 직접 설치: `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
- 실제 기기는 개발자 옵션의 `USB 디버깅`을 켜고 연결한다.
- 로컬 TUS 서버에 HTTP로 접속하는 설정(`usesCleartextTraffic`)은 디버그 빌드에만 있다. 릴리스 빌드로 로컬 서버를 쓰면 전송이 막힌다. 로컬 서버로 확인할 때는 디버그 빌드를 쓴다.

### iOS

```bash
open ios/Runner.xcworkspace    # 처음 한 번 서명 설정
flutter run -d <기기 ID>        # 기기에 설치하고 실행
flutter build ios --release    # 기기용 앱 빌드
flutter build ipa              # 배포용 IPA (build/ios/ipa/)
```

- 처음 한 번 Xcode에서 `Runner` 타깃 → `Signing & Capabilities` → `Team`을 고른다. 서명은 자동(`Automatic`)이다. 번들 ID가 이미 쓰인다는 오류가 나면 번들 ID를 바꾼다.
- 플러그인은 CocoaPods 없이 Swift Package Manager로 받는다. `Podfile`이 없어도 정상이다.
- 실제 기기에서 처음 실행하면 `설정` → `일반` → `VPN 및 기기 관리`에서 개발자를 신뢰해야 열린다. iOS 16 이상은 `설정` → `개인정보 보호 및 보안` → `개발자 모드`도 켠다.
- 처음 실행할 때 로컬 네트워크 접근 권한을 허용해야 Mac의 TUS 서버에 접속된다.
- 녹화한 답변 음성은 `파일` 앱의 `나의 iPhone` → `TKMS Tagger`에서 볼 수 있다.

### 아이콘·스플래시·아이콘 글꼴을 바꿀 때

```bash
dart run flutter_launcher_icons            # 앱 아이콘 (assets/logo/app_icon*.png)
dart run flutter_native_splash:create      # 시작 화면 (assets/logo/splash_mark*.png)
```

화면 안 아이콘 글꼴(`assets/fonts/AppIcons.ttf`)은 fontTools로 만든다. 가상환경은 작업 트리 밖에 둔다.

```bash
python3 -m venv /tmp/appicons-venv
/tmp/appicons-venv/bin/pip install fonttools
/tmp/appicons-venv/bin/python scripts/build_app_icons.py
```

글꼴과 자산을 바꾼 뒤에는 `r`로는 반영되지 않는다. 앱을 끄고 다시 실행한다.

### 배포 전에 남은 일

지금 설정은 개발용이다. 스토어나 사내 배포 전에 다음을 정한다.

- 앱 ID: Android `com.example.tkms_tagger_mobile`, iOS `com.example.tkmsTaggerMobile`을 회사 도메인으로 바꾼다.
- Android 서명: 릴리스 빌드가 디버그 키로 서명된다(`android/app/build.gradle.kts`). 배포용 키스토어를 만들고 서명 설정을 넣는다. 키스토어와 비밀번호는 커밋하지 않는다.
- 서버 주소: 릴리스 빌드는 HTTPS 서버 주소를 `.env`에 넣어 빌드한다.

## 확인

```bash
./scripts/agent_check.sh test                     # 정적 검사와 테스트
python3 scripts/tus_server/test_server.py         # TUS 서버
```

통신 끊김, 느린 통신, 업로드 거부·만료 같은 장애는 로컬 TUS 서버에서 켠다. 앱에는 상황을 흉내 내는 분기를 두지 않는다.

```bash
curl -X POST 'localhost:1080/control?mode=drop&count=2'   # none, drop, slow, lost, expired, reject, down
```

## 문서

- [설계](docs/design.md): 구조, 상태 전이, 저장, `.proto` 초안
- [결정 기록](docs/decisions.md): 명세와 다른 점, 한계, 확인 필요 항목
- 명세와 와이어프레임: `docs/temp/`
