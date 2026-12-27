import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_view_model.dart';
import 'core/di/dependencies.dart';
import 'core/themes/app_theme.dart';
import 'navigation/app_router.dart';

class TaggerApp extends StatefulWidget {
  const TaggerApp({super.key});

  @override
  State<TaggerApp> createState() => _TaggerAppState();
}

class _TaggerAppState extends State<TaggerApp> with WidgetsBindingObserver {
  final _router = createAppRouter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final viewModel = locator<AppViewModel>();
    if (state == AppLifecycleState.resumed) viewModel.didResume();
    if (state == AppLifecycleState.paused) viewModel.didPause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMotionReduced = MediaQuery.disableAnimationsOf(context);
    return ChangeNotifierProvider.value(
      value: locator<AppViewModel>(),
      child: FluentApp.router(
        title: 'TKMS Tagger',
        debugShowCheckedModeBanner: false,
        theme: createAppTheme(Brightness.light, isMotionReduced: isMotionReduced, scale: context.typeScale),
        darkTheme: createAppTheme(Brightness.dark, isMotionReduced: isMotionReduced, scale: context.typeScale),
        locale: const Locale('ko'),
        routerConfig: _router,
        builder: (context, child) => AnnotatedRegion(
          value: FluentTheme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
      ),
    );
  }
}
