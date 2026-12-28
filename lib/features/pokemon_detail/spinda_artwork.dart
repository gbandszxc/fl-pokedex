import 'dart:math' show Point;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'spinda_pattern.dart';

/// 用图鉴自带的 400 × 400 立绘作底图。三个图层复用同一个 ImageCache 条目，
/// 只重新着色毛发，透明轮廓、眼睛和耳朵的黑色线稿都来自原画。
class SpindaArtwork extends StatelessWidget {
  const SpindaArtwork({
    super.key,
    required this.asset,
    required this.pattern,
    this.onMove,
  });

  final String asset;
  final SpindaPattern pattern;
  final void Function(SpindaSpot, Point<int>)? onMove;

  // 原画红斑和米色毛发在红通道上亮度相近。用红绿差补回斑点处的
  // 亮度。第一通道将浅色截到白色，第二通道保留少量原画明暗。
  static const _luminance = ColorFilter.matrix([
    1.55, -0.23, 0, 0, 0, // R 高光
    1.18, -0.18, 0, 0, 0, // G 明暗
    0, 0, 0, 0, 0, // B
    0, 0, 0, 1, 0, // A
  ]);

  static ColorFilter _fur(double r, double g, double b) => ColorFilter.matrix([
        0.80 * r, 0.21 * r, 0, 0, 0, // R
        0.80 * g, 0.21 * g, 0, 0, 0, // G
        0.80 * b, 0.21 * b, 0, 0, 0, // B
        0, 0, 0, 1, 0, // A
      ]);

  static final _cream = _fur(0.92, 0.88, 0.82);
  static final _red = _fur(0.85, 0.42, 0.42);
  static final _green = _fur(0.58, 0.73, 0.31);

  // 异色的手臂和腰带一并变绿，身体原有的中性色和阴影保留。
  static const _shinyBody = ColorFilter.matrix([
    0.42, 0.58, 0, 0, 0, // R
    0.75, 0.25, 0, 0, 0, // G
    -0.21, 0.21, 1, 0, 0, // B
    0, 0, 0, 1, 0, // A
  ]);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    final fur = ColorFiltered(colorFilter: _luminance, child: image);
    return Semantics(
      image: true,
      label: '${pattern.shiny ? '异色' : ''}晃晃斑，斑纹值 ${pattern.code}',
      child: FittedBox(
        child: SizedBox.square(
          dimension: 400,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (pattern.shiny)
                ColorFiltered(colorFilter: _shinyBody, child: image)
              else
                image,
              ClipPath(
                clipper: const _HeadClipper(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColorFiltered(colorFilter: _cream, child: fur),
                    ClipPath(
                      clipper: _SpotClipper(pattern),
                      child: ColorFiltered(
                        colorFilter: pattern.shiny ? _green : _red,
                        child: fur,
                      ),
                    ),
                  ],
                ),
              ),
              if (onMove case final move?)
                for (final spot in SpindaSpot.values)
                  Positioned.fromRect(
                    rect: _bounds(pattern, spot),
                    child: _SpotHandle(
                      key: ValueKey(spot),
                      position: pattern.position(spot),
                      onMove: (point) => move(spot, point),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 颈部沿脸颊下缘裁切，避免斑点越过下巴或覆盖手臂。
class _HeadClipper extends CustomClipper<Path> {
  const _HeadClipper();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, 268)
    ..lineTo(193, 268)
    ..quadraticBezierTo(131, 262, 98, 215)
    ..lineTo(0, 180)
    ..close();

  @override
  bool shouldReclip(_HeadClipper oldClipper) => false;
}

// 立绘顺时针倾斜约 12°，X 轴每格沿 (4.8, 1) 移动。绘制与拖动
// 共用这组基向量，手势放在 FittedBox 内，坐标始终相对于 400 像素原画。
const _step = Offset(4.8, 1);

Rect _bounds(SpindaPattern pattern, SpindaSpot spot) {
  final (origin, radius) = switch (spot) {
    SpindaSpot.leftEar => (const Offset(121, 73), 35.0),
    SpindaSpot.rightEar => (const Offset(302, 111), 36.0),
    SpindaSpot.leftCheek => (const Offset(147, 175), 31.0),
    SpindaSpot.rightCheek => (const Offset(224, 191), 32.0),
  };
  final offset = pattern.offset(spot);
  final center =
      origin + _step * offset.dx + Offset(-_step.dy, _step.dx) * offset.dy;
  return Rect.fromCircle(center: center, radius: radius);
}

class _SpotClipper extends CustomClipper<Path> {
  const _SpotClipper(this.pattern);

  final SpindaPattern pattern;

  @override
  Path getClip(Size size) {
    final path = Path();
    for (final spot in SpindaSpot.values) {
      path.addOval(_bounds(pattern, spot));
    }
    return path;
  }

  @override
  bool shouldReclip(_SpotClipper oldClipper) => oldClipper.pattern != pattern;
}

class _SpotHandle extends StatefulWidget {
  const _SpotHandle({
    super.key,
    required this.position,
    required this.onMove,
  });

  final Point<int> position;
  final ValueChanged<Point<int>> onMove;

  @override
  State<_SpotHandle> createState() => _SpotHandleState();
}

class _SpotHandleState extends State<_SpotHandle> {
  late Point<int> _start;
  late Offset _delta;

  void _drag(DragUpdateDetails details) {
    // 累计整次手势的位移后再取整，缓慢拖动也能逐格移动。
    _delta += details.delta;
    final dx =
        (_delta.dx * _step.dx + _delta.dy * _step.dy) / _step.distanceSquared;
    final dy =
        (_delta.dx * _step.dy - _delta.dy * _step.dx) / _step.distanceSquared;
    final point = Point(
      (_start.x + dx.round()).clamp(0, SpindaPattern.maxCoordinate),
      (_start.y + dy.round()).clamp(0, SpindaPattern.maxCoordinate),
    );
    if (point != widget.position) widget.onMove(point);
  }

  @override
  Widget build(BuildContext context) {
    // 斑点的一格只有几像素。仅在斑点内优先识别精细拖动，
    // 避免外层滚动视图先接管竖向手势。
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        gestureSettings:
            const DeviceGestureSettings(touchSlop: kPrecisePointerHitSlop),
      ),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onTap: () => widget.onMove(widget.position),
          onPanStart: (_) {
            _start = widget.position;
            _delta = Offset.zero;
            widget.onMove(_start);
          },
          onPanUpdate: _drag,
        ),
      ),
    );
  }
}
