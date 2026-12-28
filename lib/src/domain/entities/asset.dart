import 'source_file.dart';

/// 서버 에셋 목록의 파일 하나. 고르면 받지 않은 서버 원본으로 인터뷰에 들어간다.
class Asset {
  final String id;
  final String name;
  final MediaType type;
  final int size;
  final DateTime updatedAt;

  const Asset({
    required this.id,
    required this.name,
    required this.type,
    required this.size,
    required this.updatedAt,
  });
}

/// 에셋 목록 한 쪽. [nextPageToken]이 null이면 마지막 쪽이다.
class AssetPage {
  final List<Asset> assets;
  final String? nextPageToken;

  const AssetPage({required this.assets, this.nextPageToken});
}
