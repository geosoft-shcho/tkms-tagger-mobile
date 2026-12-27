/// 세션 정보에 적는 파일 검사값(CRC-32)
class Crc32 {
  static const int _POLYNOMIAL = 0xEDB88320;
  static const int _MASK = 0xFFFFFFFF;
  static final List<int> _table = List.generate(256, (index) {
    var value = index;
    for (var bit = 0; bit < 8; bit++) {
      value = value.isOdd ? (value >> 1) ^ _POLYNOMIAL : value >> 1;
    }
    return value;
  });

  int _state = _MASK;

  int get value => _state ^ _MASK;

  void add(List<int> bytes) {
    for (final byte in bytes) {
      _state = _table[(_state ^ byte) & 0xFF] ^ (_state >> 8);
    }
  }
}
