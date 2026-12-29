import 'package:fluent_ui/fluent_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../domain/use_cases/auth_use_cases.dart';
import '../core/di/dependencies.dart';
import '../features/account/account_view.dart';
import '../features/add_files/add_files_view_model.dart';
import '../features/auth/login_view.dart';
import '../features/auth/login_view_model.dart';
import '../features/home/home_view.dart';
import '../features/home/home_view_model.dart';
import '../features/interview_edit/interview_edit_view_model.dart';
import '../features/metadata/metadata_view.dart';
import '../features/metadata/metadata_view_model.dart';
import '../features/replay/replay_view.dart';
import '../features/replay/replay_view_model.dart';
import '../features/splash/splash_view.dart';
import '../features/studio/studio_view.dart';
import '../features/studio/studio_view_model.dart';
import '../features/transfer/transfer_view.dart';
import 'app_coordinator.dart';

/// 로그인 여부에 따라 첫 화면을 정하고, 업무 화면 4개와 전송, 내 정보는 상태를 유지한 채 오간다.
GoRouter createAppRouter() {
  final authUseCases = locator<AuthUseCases>();
  final coordinator = locator<AppCoordinator>();
  final router = GoRouter(
    initialLocation: AppCoordinator.SPLASH_PATH,
    // 웹에서 새로 고치면 열어 둔 인터뷰가 없으므로 주소에 남은 화면으로 돌아가지 않는다.
    overridePlatformDefaultLocation: true,
    refreshListenable: _AuthListenable(authUseCases),
    redirect: (context, state) => _redirect(authUseCases, coordinator, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppCoordinator.SPLASH_PATH,
        pageBuilder: (context, state) => const NoTransitionPage(child: SplashView()),
      ),
      GoRoute(
        path: AppCoordinator.LOGIN_PATH,
        pageBuilder: (context, state) => NoTransitionPage(
          child: ChangeNotifierProvider(
            create: (_) => LoginViewModel(locator(), locator()),
            child: const LoginView(),
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) => NoTransitionPage(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(
                create: (_) => AddFilesViewModel(locator(), locator(), locator(), locator(), locator()),
              ),
              ChangeNotifierProvider(create: (_) => InterviewEditViewModel(locator(), locator())),
            ],
            child: shell,
          ),
        ),
        branches: [
          _createBranch(
            AppStep.home,
            (_) => HomeViewModel(locator(), locator(), locator(), locator(), locator(), locator()),
            const HomeView(),
          ),
          _createBranch(
            AppStep.metadata,
            (_) => MetadataViewModel(locator(), locator(), locator(), locator()),
            const MetadataView(),
          ),
          _createBranch(
            AppStep.studio,
            (_) => StudioViewModel(
              locator(),
              locator(),
              locator(),
              locator(),
              locator(),
              locator(),
              locator(),
            ),
            const StudioView(),
          ),
          _createBranch(
            AppStep.replay,
            (_) => ReplayViewModel(locator(), locator(), locator(), locator(), locator(), locator()),
            const ReplayView(),
          ),
          _createMenuBranch(AppMenu.transfer, const TransferView()),
          _createMenuBranch(AppMenu.account, const AccountView()),
        ],
      ),
    ],
  );
  coordinator.navigate = router.go;
  router.routerDelegate.addListener(
    () => coordinator.handlePathChange(router.routerDelegate.currentConfiguration.uri.path),
  );
  return router;
}

StatefulShellBranch _createBranch<T extends ChangeNotifier>(AppStep step, Create<T> create, Widget view) =>
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: step.path,
          pageBuilder: (context, state) => NoTransitionPage(
            child: ChangeNotifierProvider<T>(create: create, child: view),
          ),
        ),
      ],
    );

/// 앱 전체 상태만 보여주는 화면. 따로 둘 ViewModel이 없다.
StatefulShellBranch _createMenuBranch(AppMenu menu, Widget view) => StatefulShellBranch(
      routes: [GoRoute(path: menu.path, pageBuilder: (context, state) => NoTransitionPage(child: view))],
    );

String? _redirect(AuthUseCases authUseCases, AppCoordinator coordinator, String path) {
  if (!authUseCases.isRestored) return path == AppCoordinator.SPLASH_PATH ? null : AppCoordinator.SPLASH_PATH;
  if (authUseCases.user == null) return path == AppCoordinator.LOGIN_PATH ? null : AppCoordinator.LOGIN_PATH;
  if (path == AppCoordinator.LOGIN_PATH) return authUseCases.isExpired ? null : coordinator.pathAfterLogin;
  return path == AppCoordinator.SPLASH_PATH ? AppStep.home.path : null;
}

class _AuthListenable extends ChangeNotifier {
  _AuthListenable(AuthUseCases authUseCases) {
    authUseCases.changes.listen((_) => notifyListeners());
  }
}
