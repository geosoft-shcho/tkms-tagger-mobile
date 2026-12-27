import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'src/presentation/app_view_model.dart';
import 'src/presentation/core/di/dependencies.dart';
import 'src/presentation/tagger_app.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  try {
    await dotenv.load();
    pdfrxFlutterInitialize();
    registerRepositories(root: await getApplicationSupportDirectory(), baseUrl: dotenv.get('TUS_BASE_URL'));
    registerUseCases();
    runApp(const TaggerApp());
    await locator<AppViewModel>().start();
  } finally {
    FlutterNativeSplash.remove();
  }
}
