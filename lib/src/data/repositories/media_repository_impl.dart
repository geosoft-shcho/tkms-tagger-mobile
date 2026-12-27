import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/entities/source_file.dart';
import '../../domain/repositories/interview_repository.dart';
import '../../domain/repositories/media_repository.dart';
import '../datasources/local/sample_data.dart';
import '../datasources/remote/mock_server.dart';

/// 서버 원본 받기. 샘플은 앱에 든 파일로 흉내 내고, 올린 파일은 로컬 검증 서버에서 다시 받는다.
class MediaRepositoryImpl implements MediaRepository {
  static const int SAMPLE_STEP_COUNT = 10;

  final MockServer _server;
  final InterviewRepository _interviewRepository;
  final String _baseUrl;

  MediaRepositoryImpl(this._server, this._interviewRepository, this._baseUrl);

  @override
  Stream<double> download({required String sessionId, required SourceFile file}) async* {
    final target = File(_interviewRepository.sourcePath(sessionId, file));
    await target.parent.create(recursive: true);
    final temporary = File('${target.path}.part');
    if (SampleData.isSample(file)) {
      for (var step = 1; step < SAMPLE_STEP_COUNT; step++) {
        await Future<void>.delayed(_server.latency ~/ 4);
        yield step / SAMPLE_STEP_COUNT;
      }
      final data = await rootBundle.load(SampleData.assetOf(file));
      await temporary.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    } else {
      yield* _fetch('$_baseUrl/download/${file.id}', temporary);
    }
    await temporary.rename(target.path);
    yield 1;
  }

  Stream<double> _fetch(String url, File target) async* {
    final client = HttpClient();
    final sink = target.openWrite();
    try {
      final response = await (await client.getUrl(Uri.parse(url))).close();
      if (response.statusCode != HttpStatus.ok) throw HttpException('받기 실패 ${response.statusCode}');
      var received = 0;
      await for (final bytes in response) {
        sink.add(bytes);
        received += bytes.length;
        if (response.contentLength > 0) yield received / response.contentLength;
      }
      await sink.flush();
    } finally {
      await sink.close();
      client.close();
    }
  }
}
