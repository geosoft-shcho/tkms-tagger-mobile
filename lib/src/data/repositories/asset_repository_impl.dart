import 'dart:math';

import '../../domain/entities/asset.dart';
import '../../domain/entities/simulated_case.dart';
import '../../domain/repositories/asset_repository.dart';
import '../datasources/local/sample_data.dart';
import '../datasources/remote/mock_server.dart';

/// 서버 에셋 목록을 흉내 내는 Mock. AssetService가 정해지면 이 파일을 바꾼다.
class AssetRepositoryImpl implements AssetRepository {
  static const int PAGE_SIZE = 10;

  final MockServer _server;
  final DateTime Function() _now;

  AssetRepositoryImpl(this._server, {this._now = DateTime.now});

  @override
  Future<AssetPage> fetchAssets({String query = '', String? pageToken}) async {
    if (!await _server.isReachable()) throw const AssetException();
    await Future<void>.delayed(_server.latency);
    if (_server.simulation == SimulatedCase.noFiles) return const AssetPage(assets: []);
    final keyword = query.toLowerCase();
    final matched = [
      for (final asset in SampleData.assets(_now()))
        if (asset.name.toLowerCase().contains(keyword)) asset,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final start = int.tryParse(pageToken ?? '') ?? 0;
    final end = min(start + PAGE_SIZE, matched.length);
    return AssetPage(
      assets: matched.sublist(min(start, end), end),
      nextPageToken: end < matched.length ? '$end' : null,
    );
  }
}
