import 'dart:async';

/// 여러 화면이 함께 보는 상태를 가진 유스케이스가 변경을 알리는 방법
mixin Observable {
  final StreamController<void> _changes = StreamController<void>.broadcast(sync: true);

  Stream<void> get changes => _changes.stream;

  void notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
