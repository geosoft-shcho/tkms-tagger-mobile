import 'dart:io';

import 'package:file/memory.dart';

/// 브라우저에는 파일 시스템이 없다. `dart:io`의 파일을 메모리에 두어 저장 코드를 그대로 쓴다.
/// 새로 고치면 녹화한 답변까지 모두 처음 상태로 돌아간다.
Directory installWebStorage() {
  IOOverrides.global = _MemoryStorage(MemoryFileSystem());
  return Directory('/app')..createSync();
}

final class _MemoryStorage extends IOOverrides {
  final MemoryFileSystem _files;

  _MemoryStorage(this._files);

  @override
  File createFile(String path) => _files.file(path);

  @override
  Directory createDirectory(String path) => _files.directory(path);
}
