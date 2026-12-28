import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';

import '../../domain/use_cases/observable.dart';
import '../navigation/app_coordinator.dart';

/// 업무 화면의 공통 동작. 4개 화면이 함께 살아 있으므로 보일 때와 떠날 때를 알려 준다.
abstract class StepViewModel extends ChangeNotifier {
  final AppCoordinator coordinator;
  final AppStep step;
  final List<StreamSubscription<void>> _subscriptions = [];
  bool _isActive = false;
  bool _isDisposed = false;

  StepViewModel(this.coordinator, this.step, List<Observable> sources) {
    for (final source in sources) {
      _subscriptions.add(source.changes.listen((_) => notifyListeners()));
    }
    coordinator.currentStep.addListener(_handleStepChange);
    coordinator.isAppVisible.addListener(_handleVisibilityChange);
    scheduleMicrotask(_handleStepChange);
  }

  bool get isActive => _isActive;

  bool get isDisposed => _isDisposed;

  /// 화면이 보이게 됐을 때
  void didEnter() {}

  /// 다른 화면으로 옮겼을 때
  void didLeave() {}

  /// 보이는 화면에서 앱이 다시 보이게 됐을 때
  void didForeground() {}

  /// 보이는 화면에서 앱이 가려졌을 때
  void didBackground() {}

  void _handleVisibilityChange() {
    if (!_isActive) return;
    coordinator.isAppVisible.value ? didForeground() : didBackground();
  }

  void _handleStepChange() {
    final isActive = !_isDisposed && coordinator.currentStep.value == step;
    if (isActive == _isActive) return;
    _isActive = isActive;
    isActive ? didEnter() : didLeave();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    coordinator.currentStep.removeListener(_handleStepChange);
    coordinator.isAppVisible.removeListener(_handleVisibilityChange);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    if (_isActive) didLeave();
    _isDisposed = true;
    super.dispose();
  }
}
