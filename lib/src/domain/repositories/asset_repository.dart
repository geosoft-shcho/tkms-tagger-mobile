import '../entities/asset.dart';

class AssetException implements Exception {
  const AssetException();
}

/// 서버 에셋 목록. AssetService가 정해지기 전까지는 Mock이 채운다.
abstract class AssetRepository {
  /// 이름에 [query]가 든 에셋을 최근 수정 순으로 한 쪽 받는다. 서버에 닿지 않으면 [AssetException]
  Future<AssetPage> fetchAssets({String query = '', String? pageToken});
}
