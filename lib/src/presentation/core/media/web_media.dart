import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';

const Map<String, String> _MIME_TYPES_BY_EXTENSION = {
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'wav': 'audio/wav',
};
final Map<String, Uri> _urlsByPath = {};

/// 웹의 재생기는 메모리에 둔 파일을 열 수 없어 브라우저가 읽는 주소(`blob:`)로 바꾼다.
Future<Uri> createWebMediaUrl(String path) async {
  final cached = _urlsByPath[path];
  if (cached != null) return cached;
  final bytes = await File(path).readAsBytes();
  final file = XFile.fromData(bytes, mimeType: _MIME_TYPES_BY_EXTENSION[path.split('.').last]);
  return _urlsByPath[path] = Uri.parse(file.path);
}

/// 웹의 녹화 결과(`blob:` 주소)를 메모리 파일로 옮겨 기기와 같은 방식으로 저장하게 한다.
Future<String> saveWebRecording(XFile recording, {required String extension, required Duration duration}) async {
  final bytes = await recording.readAsBytes();
  final file = File('/recordings/answer_${DateTime.now().millisecondsSinceEpoch}.$extension');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(extension == 'webm' ? addWebmDuration(bytes, duration) : bytes);
  return file.path;
}

/// 브라우저가 녹화한 WebM에는 길이가 없어 재생 막대가 움직이지 않는다. 파일 정보(Info)에 길이를 넣는다.
Uint8List addWebmDuration(Uint8List bytes, Duration duration) {
  const infoId = [0x15, 0x49, 0xA9, 0x66];
  const durationId = [0x44, 0x89];
  const searchLimit = 4096;
  final idIndex = _indexOf(bytes, infoId, 0, searchLimit);
  if (idIndex < 0) return bytes;
  final sizeIndex = idIndex + infoId.length;
  // 크기 칸의 길이는 첫 바이트에서 처음 나오는 1의 자리로 정해진다.
  final sizeLength = 9 - bytes[sizeIndex].bitLength;
  final contentIndex = sizeIndex + sizeLength;
  var size = bytes[sizeIndex] & (0xFF >> sizeLength);
  for (var i = sizeIndex + 1; i < contentIndex; i++) {
    size = size * 256 + bytes[i];
  }
  if (_indexOf(bytes, durationId, contentIndex, contentIndex + size) >= 0) return bytes;
  // 단위는 기본값인 밀리초
  final value = ByteData(8)..setFloat64(0, duration.inMilliseconds.toDouble());
  final element = [...durationId, 0x88, ...value.buffer.asUint8List()];
  final newSize = size + element.length;
  return (BytesBuilder()
        ..add(Uint8List.sublistView(bytes, 0, sizeIndex))
        ..add([0x10, newSize >> 16 & 0xFF, newSize >> 8 & 0xFF, newSize & 0xFF, ...element])
        ..add(Uint8List.sublistView(bytes, contentIndex)))
      .toBytes();
}

int _indexOf(Uint8List bytes, List<int> pattern, int start, int end) {
  for (var i = start; i + pattern.length <= end && i + pattern.length <= bytes.length; i++) {
    if (pattern.indexed.every((entry) => bytes[i + entry.$1] == entry.$2)) return i;
  }
  return -1;
}
