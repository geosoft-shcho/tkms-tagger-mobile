import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// 음성 답변을 녹음할 수 있는 마이크. [id]는 다시 연결하면 바뀔 수 있다.
class Microphone {
  final String id;
  final String name;

  const Microphone({required this.id, required this.name});
}

typedef ListMicrophones = Future<List<Microphone>> Function();

/// 지금 기기에 연결된 마이크. 권한을 받은 뒤에 불러야 한다. 알아내지 못하면 빈 목록
Future<List<Microphone>> listMicrophones() async {
  final recorder = AudioRecorder();
  try {
    final devices = await recorder.listInputDevices();
    return defaultTargetPlatform == TargetPlatform.android && !kIsWeb
        ? microphonesOfAndroid(devices)
        : [for (final device in devices) Microphone(id: device.id, name: device.label)];
  } on Exception {
    return const [];
  } finally {
    await recorder.dispose();
  }
}

/// Android는 `Pixel 8 (built-in microphone, bottom)`처럼 영어로 준다.
/// 내장 마이크는 위치별로 여러 개가 나와 하나만 남기고, 라디오처럼 답변을 녹음할 수 없는 입력은 뺀다.
List<Microphone> microphonesOfAndroid(List<InputDevice> devices) {
  final pattern = RegExp(r'^(.*) \((built-in microphone|wired headset|USB headset|USB device|Bluetooth telephony SCO)[,)]');
  final microphones = <Microphone>[];
  var hasBuiltIn = false;
  for (final device in devices) {
    final match = pattern.firstMatch(device.label);
    if (match == null) continue;
    final product = match.group(1)!, kind = match.group(2)!;
    final isBuiltIn = kind == 'built-in microphone';
    if (isBuiltIn && hasBuiltIn) continue;
    hasBuiltIn = hasBuiltIn || isBuiltIn;
    microphones.add(Microphone(
      id: device.id,
      name: switch (kind) {
        'built-in microphone' => '기기 마이크',
        'wired headset' => '유선 이어폰',
        'Bluetooth telephony SCO' => '블루투스 $product',
        _ => 'USB $product',
      },
    ));
  }
  return microphones;
}
