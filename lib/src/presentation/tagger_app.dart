import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_view_model.dart';
import 'core/di/dependencies.dart';
import 'core/themes/app_theme.dart';
import 'navigation/app_coordinator.dart';
import 'navigation/app_router.dart';

class TaggerApp extends StatefulWidget {
  const TaggerApp({super.key});

  @override
  State<TaggerApp> createState() => _TaggerAppState();
}

class _TaggerAppState extends State<TaggerApp> {
  final _router = createAppRouter();
  final _currentStep = locator<AppCoordinator>().currentStep;

  @override
  void initState() {
    super.initState();
    _currentStep.addListener(_handleStep);
  }

  @override
  void dispose() {
    _currentStep.removeListener(_handleStep);
    _router.dispose();
    super.dispose();
  }

  /// 첫 화면이 아니면 뒤로 가기는 앞 단계로 간다.
  bool get _hasPreviousStep => _currentStep.value != null && _currentStep.value != AppStep.home;

  void _handleStep() => unawaited(SystemNavigator.setFrameworkHandlesBack(_hasPreviousStep));

  /// 대화상자를 닫으면 Flutter가 안쪽 화면을 보지 않고 뒤로 갈 곳이 없다고 알린다.
  /// 그대로 두면 Android가 뒤로 가기를 직접 처리해 앱이 화면 밖으로 나간다.
  bool _handleNavigation(NavigationNotification notification) {
    unawaited(SystemNavigator.setFrameworkHandlesBack(notification.canHandlePop || _hasPreviousStep));
    return true;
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
          child: NotificationListener<NavigationNotification>(onNotification: _handleNavigation, child: child!),
        ),
      ),
    );
  }
}
