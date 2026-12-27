import 'dart:convert';
import 'dart:io';

/// 임시 파일에 쓰고 이름을 바꿔, 저장 중 앱이 꺼져도 깨지지 않게 한다.
Future<void> writeJsonFile(File file, Object json) async {
  await file.parent.create(recursive: true);
  final temporary = File('${file.path}.tmp');
  await temporary.writeAsString(jsonEncode(json), flush: true);
  await temporary.rename(file.path);
}

/// 파일이 없거나 읽을 수 없으면 null
Future<Object?> readJsonFile(File file) async {
  try {
    return jsonDecode(await file.readAsString());
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}
