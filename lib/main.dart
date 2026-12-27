import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'src/data/datasources/local/web_storage.dart';
import 'src/presentation/app_view_model.dart';
import 'src/presentation/core/di/dependencies.dart';
import 'src/presentation/core/preview/device_preview.dart';
import 'src/presentation/tagger_app.dart';

/// 브라우저는 이 Mac에서 실행되므로 에뮬레이터용 주소(10.0.2.2)를 쓰지 않는다.
const String _DEFAULT_WEB_TUS_BASE_URL = 'http://localhost:1080';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  try {
    await dotenv.load();
    pdfrxFlutterInitialize();
    registerRepositories(
      root: kIsWeb ? installWebStorage() : await getApplicationSupportDirectory(),
      baseUrl: kIsWeb
          ? dotenv.get('TUS_BASE_URL_WEB', fallback: _DEFAULT_WEB_TUS_BASE_URL)
          : dotenv.get('TUS_BASE_URL'),
    );
    registerUseCases();
    runApp(kIsWeb ? const DevicePreview(child: TaggerApp()) : const TaggerApp());
    await locator<AppViewModel>().start();
  } finally {
    FlutterNativeSplash.remove();
  }
}
