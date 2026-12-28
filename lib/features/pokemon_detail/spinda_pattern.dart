import 'dart:math';
import 'dart:ui' show Offset;

/// 按画面位置命名，顺序与斑纹值的低字节到高字节一致。
enum SpindaSpot {
  leftEar('左耳'),
  rightEar('右耳'),
  leftCheek('左脸'),
  rightCheek('右脸');

  const SpindaSpot(this.label);
  final String label;
}

/// 四个斑点各占一个字节，低四位是 X，高四位是向下的 Y。
class SpindaPattern {
  const SpindaPattern(this.value, {this.shiny = false})
      : assert(value >= 0 && value <= 0xffffffff);

  static const speciesId = 327;
  static const maxCoordinate = 0xf;
  static final _hex = RegExp(r'^(?:0[xX])?([0-9a-fA-F]{1,8})$');

  final int value;
  final bool shiny;

  Point<int> _rawPosition(SpindaSpot spot) {
    final byte = (value >> (8 * spot.index)) & 0xff;
    return Point(byte & maxCoordinate, byte >> 4);
  }

  /// 编辑器的 Y 轴向上，读写时都用 15 - Y 翻转方向。
  Point<int> position(SpindaSpot spot) {
    final raw = _rawPosition(spot);
    return Point(raw.x, maxCoordinate - raw.y);
  }

  SpindaPattern move(SpindaSpot spot, Point<int> point) {
    RangeError.checkValueInInterval(point.x, 0, maxCoordinate, 'x');
    RangeError.checkValueInInterval(point.y, 0, maxCoordinate, 'y');
    final shift = 8 * spot.index;
    final byte = ((maxCoordinate - point.y) << 4) | point.x;
    final updated = (value & ~(0xff << shift)) | (byte << shift);
    return SpindaPattern(updated, shiny: shiny);
  }

  SpindaPattern withShiny(bool enabled) => SpindaPattern(value, shiny: enabled);

  String get code =>
      '0x${value.toRadixString(16).toUpperCase().padLeft(8, '0')}';

  static SpindaPattern? parse(String input, {bool shiny = false}) {
    final hex = _hex.firstMatch(input.trim());
    if (hex == null) return null;
    return SpindaPattern(int.parse(hex[1]!, radix: 16), shiny: shiny);
  }

  static int randomValue() => Random().nextInt(1 << 32);

  /// 立绘以原始坐标 (8, 8) 为基准，两个方向的偏移均为 -8 到 +7。
  Offset offset(SpindaSpot spot) {
    final raw = _rawPosition(spot);
    return Offset(raw.x - 8.0, raw.y - 8.0);
  }
}
