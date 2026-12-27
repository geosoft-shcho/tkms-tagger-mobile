import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:background_downloader/tus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tkms_tagger/src/data/datasources/local/web_storage.dart';
import 'package:tkms_tagger/src/data/datasources/remote/upload_client.dart';
import 'package:tkms_tagger/src/data/repositories/interview_repository_impl.dart';
import 'package:tkms_tagger/src/presentation/core/media/web_media.dart';

/// 테스트의 기본 에셋 읽기는 `dart:io`를 써서 메모리 저장소에서는 동작하지 않는다.
class _FakeAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData(8);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => IOOverrides.global = null);

  test('메모리 저장소에서도 샘플 인터뷰를 만들고 다시 연다', () async {
    final root = installWebStorage();
    final created = await InterviewRepositoryImpl(root, assets: _FakeAssets()).open('engineer01');
    final reopened = await InterviewRepositoryImpl(root, assets: _FakeAssets()).open('engineer01');
    expect(created, isNotEmpty);
    expect([for (final i in reopened) i.id], [for (final i in created) i.id]);
    final file = created.first.files.first;
    expect(File(InterviewRepositoryImpl(root, assets: _FakeAssets()).sourcePath(created.first.id, file)).runtimeType, isNot(File));
  });

  group('웹 전송', () {
    late Directory root;
    late List<TaskStatusUpdate> statuses;
    late Completer<void> finished;
    final content = Uint8List(WebUploadClient.CHUNK_SIZE + 100);

    setUp(() {
      root = installWebStorage();
      File('${root.path}/a/답변.wav')
        ..createSync(recursive: true)
        ..writeAsBytesSync(content);
      statuses = [];
      finished = Completer();
    });

    Future<void> upload(Future<http.Response> Function(http.Request request) handle) async {
      final client = WebUploadClient(root, client: MockClient(handle), retryDelay: Duration.zero);
      await client.start(
        onStatus: (update) {
          statuses.add(update);
          if (update.status != TaskStatus.running) finished.complete();
        },
        onProgress: (_) {},
      );
      await client.enqueue(TusUploadTask.create(
        url: 'http://localhost:1080/tus/files',
        taskId: 'UP_1',
        filename: '답변.wav',
        directory: 'a',
        uploadMetadata: const {'upload_id': 'UP_1'},
      ));
      await finished.future;
      expect(await client.fetchActiveIds(), isEmpty);
    }

    test('끊기면 서버가 받은 곳부터 이어서 올린다', () async {
      var offset = 0, patchCount = 0;
      await upload((request) async {
        switch (request.method) {
          case 'POST':
            expect(request.headers['Upload-Metadata'], 'upload_id VVBfMQ==');
            return http.Response('', 201, headers: {'location': '/tus/files/x'});
          case 'HEAD':
            return http.Response('', 200, headers: {'upload-offset': '$offset'});
          default:
            expect(request.url.path, '/tus/files/x');
            expect(request.headers['Upload-Offset'], '$offset');
            if (++patchCount == 1) {
              offset = 50;
              throw http.ClientException('끊김');
            }
            offset += request.bodyBytes.length;
            return http.Response('', 204, headers: {'upload-offset': '$offset'});
        }
      });
      expect(offset, content.length);
      expect(statuses.last.status, TaskStatus.complete);
    });

    test('서버가 거부하면 다시 보내지 않고 응답 코드를 알린다', () async {
      var count = 0;
      await upload((_) async {
        count++;
        return http.Response('', 415);
      });
      expect(count, 1);
      expect((statuses.last.exception! as TaskHttpException).httpResponseCode, 415);
    });
  });

  test('WebM 정보에 녹화 길이를 넣는다', () {
    // Info(크기 7) 안에 TimecodeScale만 있는 파일과 그 뒤의 데이터
    final source = Uint8List.fromList(
      [0x1A, 0x15, 0x49, 0xA9, 0x66, 0x87, 0x2A, 0xD7, 0xB1, 0x83, 0x0F, 0x42, 0x40, 0x99],
    );
    final result = addWebmDuration(source, const Duration(seconds: 3));
    expect(result.sublist(0, 9), [0x1A, 0x15, 0x49, 0xA9, 0x66, 0x10, 0, 0, 18]);
    expect(result.sublist(9, 12), [0x44, 0x89, 0x88]);
    expect(ByteData.sublistView(result, 12, 20).getFloat64(0), 3000);
    expect(result.sublist(20), source.sublist(6));
    expect(addWebmDuration(result, const Duration(seconds: 9)), result, reason: '이미 있으면 그대로 둔다');
  });
}
