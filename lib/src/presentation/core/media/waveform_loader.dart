import 'dart:io';

import 'package:waveform_pro/waveform_pro.dart';

/// 저장한 음성 답변(WAV)의 파형. 읽지 못하면 빈 목록
Future<List<double>> loadWaveform(String path) async {
  const sampleCount = 80;
  try {
    return PeakExtractor.fromWavBytes(await File(path).readAsBytes(), targetSamples: sampleCount).samples;
  } on Exception {
    return const [];
  }
}
