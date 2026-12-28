import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:fl_pokedex/app/theme/theme.dart';
import 'package:fl_pokedex/features/pokemon_detail/spinda_artwork.dart';
import 'package:fl_pokedex/features/pokemon_detail/spinda_generator.dart';
import 'package:fl_pokedex/features/pokemon_detail/spinda_pattern.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const asset = 'assets/pokemon/full/327.webp';
  final code = find.byKey(const ValueKey('spinda-code'));

  Finder coordinate(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(TextField),
      );

  Future<void> openEditor(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: buildDarkTheme(),
        home: const Scaffold(
          body: SpindaGeneratorButton(asset: asset),
        ),
      ),
    ));
    await tester.tap(find.text('斑纹生成器'));
    await tester.pumpAndSettle();
    await tester.enterText(code, '0x88888888');
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!.text;

  test('斑纹值接受可选的十六进制前缀，显示时补齐八位', () {
    expect(SpindaPattern.parse(' 0XfFa ')!.value, 0xffa);
    expect(SpindaPattern.parse('00000000')!.value, 0);
    expect(SpindaPattern.parse('FFFFFFFF')!.value, 0xffffffff);
    expect(const SpindaPattern(0xffa).code, '0x00000FFA');
    for (final text in [
      '',
      '0x',
      '-1',
      'ff ff',
      '123456789',
      '0xG',
      '0,0 15,0 0,15 15,15',
    ]) {
      expect(SpindaPattern.parse(text), isNull, reason: text);
    }
  });

  test('按低字节优先取四个斑点，每个字节低位为 X、高位为 Y', () {
    const sample = SpindaPattern(0x65492bda);
    expect(SpindaSpot.values.map(sample.position), const [
      Point(10, 2),
      Point(11, 13),
      Point(9, 11),
      Point(5, 9),
    ]);
    expect(SpindaSpot.values.map(sample.offset), const [
      Offset(2, 5),
      Offset(3, -6),
      Offset(1, -4),
      Offset(-3, -2),
    ]);
    for (final spot in SpindaSpot.values) {
      expect(const SpindaPattern(0).offset(spot), const Offset(-8, -8));
      expect(const SpindaPattern(0x88888888).offset(spot), Offset.zero);
      expect(const SpindaPattern(0xffffffff).offset(spot), const Offset(7, 7));
    }
  });

  test('每个斑点的 16 × 16 个坐标和一个字节一一对应，不影响其他斑点', () {
    const original = SpindaPattern(0x88888888, shiny: true);
    expect(SpindaPattern.maxCoordinate, 15);
    for (final spot in SpindaSpot.values) {
      final codes = <String>{};
      for (var x = 0; x <= 15; x++) {
        for (var y = 0; y <= 15; y++) {
          final next = original.move(spot, Point(x, y));
          expect(next.shiny, isTrue);
          expect(next.code, matches(RegExp(r'^0x[0-9A-F]{8}$')));
          codes.add(next.code);
          final restored = SpindaPattern.parse(next.code)!;
          expect(restored.offset(spot), Offset(x - 8.0, 7.0 - y));
          for (final other in SpindaSpot.values) {
            final point = spot == other ? Point(x, y) : const Point(8, 7);
            expect(restored.position(other), point);
          }
        }
      }
      expect(codes, hasLength(256));
      for (final point in const [
        Point(-1, 0),
        Point(0, -1),
        Point(16, 0),
        Point(0, 16),
      ]) {
        expect(() => original.move(spot, point), throwsRangeError);
      }
    }
  });

  testWidgets('原画左脸斑点可移开、移回和变为异色', (tester) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();

    // 取原画左脸红斑内的一点。比较红绿通道，不依赖逐像素一致的金图。
    Future<int> redMinusGreen(SpindaPattern pattern) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: SpindaArtwork(asset: asset, pattern: pattern),
        ),
      ));
      await tester.runAsync(
        () => precacheImage(const AssetImage(asset), key.currentContext!),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final rgba = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        } finally {
          image.dispose();
        }
      });
      const pixel = (150 * 400 + 157) * 4;
      expect(rgba!.getUint8(pixel + 3), 255);
      return rgba.getUint8(pixel) - rgba.getUint8(pixel + 1);
    }

    expect(await redMinusGreen(const SpindaPattern(0x88008888)), lessThan(25));
    expect(
        await redMinusGreen(const SpindaPattern(0x88888888)), greaterThan(60));
    expect(await redMinusGreen(const SpindaPattern(0x88888888, shiny: true)),
        lessThan(-20));
  });

  testWidgets('宽屏八个数值框独立编辑，步进、方向键和粘贴双向同步', (tester) async {
    await openEditor(tester);
    for (final spot in SpindaSpot.values) {
      expect(textOf(tester, coordinate('${spot.name}-x')), '8');
      expect(textOf(tester, coordinate('${spot.name}-y')), '7');
    }
    await tester.enterText(coordinate('leftEar-x'), '4');
    await tester.pump();
    expect(textOf(tester, code), '0x88888884');
    await tester.enterText(coordinate('leftEar-y'), '10');
    await tester.pump();
    expect(textOf(tester, code), '0x88888854');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(textOf(tester, code), '0x88888844');
    await tester.tap(find.byTooltip('增大右耳 Y'));
    await tester.pump();
    expect(textOf(tester, code), '0x88887844');

    await tester.enterText(coordinate('rightCheek-x'), '16');
    await tester.pump();
    expect(textOf(tester, coordinate('rightCheek-x')), '15');
    expect(textOf(tester, code), '0x8F887844');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(textOf(tester, code), '0x8F887844');
    await tester.tap(find.byTooltip('减小右脸 X'));
    await tester.pump();
    expect(textOf(tester, code), '0x8E887844');
    await tester.enterText(code, '0x89B500FF');
    await tester.pump();
    expect(textOf(tester, coordinate('leftEar-y')), '0');
    expect(textOf(tester, coordinate('rightEar-y')), '15');
    expect(textOf(tester, coordinate('leftCheek-x')), '5');
    expect(textOf(tester, coordinate('rightCheek-x')), '9');
    await tester.enterText(coordinate('leftCheek-x'), '90');
    await tester.pump();
    expect(textOf(tester, coordinate('leftCheek-x')), '15');
    await tester.enterText(coordinate('rightCheek-y'), '');
    await tester.tap(find.byTooltip('增大右脸 X'));
    await tester.pumpAndSettle();
    expect(textOf(tester, coordinate('rightCheek-y')), '7');
    expect(textOf(tester, code), '0x8ABF00FF');
    expect(tester.takeException(), isNull);
  });

  testWidgets('到达边界时禁用对应的步进按钮，斑纹值始终显示八位十六进制', (tester) async {
    await openEditor(tester);
    bool enabled(String tooltip) =>
        tester
            .widget<IconButton>(find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == tooltip,
            ))
            .onPressed !=
        null;

    for (final (input, expected, x, y) in [
      ('0', '0x00000000', '0', '15'),
      ('ffffffff', '0xFFFFFFFF', '15', '0'),
    ]) {
      await tester.enterText(code, input);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(textOf(tester, code), expected);
      expect(find.text('斑纹值（十六进制）'), findsOneWidget);
      expect(find.textContaining('0–15'), findsOneWidget);
      for (final spot in SpindaSpot.values) {
        expect(textOf(tester, coordinate('${spot.name}-x')), x);
        expect(textOf(tester, coordinate('${spot.name}-y')), y);
        expect(enabled('减小${spot.label} X'), x != '0');
        expect(enabled('增大${spot.label} X'), x != '15');
        expect(enabled('减小${spot.label} Y'), y != '0');
        expect(enabled('增大${spot.label} Y'), y != '15');
      }
    }
  });

  testWidgets('窄屏拖动斑点切换坐标组，边界处继续拖动保持其余坐标', (tester) async {
    await openEditor(tester, size: const Size(320, 568));
    expect(coordinate('leftEar-x'), findsOneWidget);
    final handle = find.byKey(const ValueKey(SpindaSpot.rightCheek));
    await tester.drag(handle, const Offset(48, 10));
    await tester.pumpAndSettle();
    expect(textOf(tester, coordinate('rightCheek-x')), '15');
    expect(textOf(tester, code), '0x8F888888');
    await tester.drag(handle, const Offset(10, -48));
    await tester.pumpAndSettle();
    expect(textOf(tester, coordinate('rightCheek-y')), '15');
    expect(textOf(tester, code), '0x0F888888');
    await tester.drag(handle, const Offset(-10, 48));
    await tester.pumpAndSettle();
    expect(textOf(tester, coordinate('rightCheek-y')), '0');
    expect(textOf(tester, code), '0xFF888888');
    await tester.tap(find.text('左脸'));
    await tester.pumpAndSettle();
    await tester.enterText(coordinate('leftCheek-y'), '0');
    await tester.pump();
    expect(textOf(tester, code), '0xFFF88888');
    expect(find.text('斑纹值（十六进制）'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 262);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(coordinate('leftCheek-y').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('复制标准化数值，无效输入禁止应用，随机生成恢复有效预览', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openEditor(tester);
    SpindaPattern preview() =>
        tester.widget<SpindaArtwork>(find.byType(SpindaArtwork)).pattern;
    final copy = find.widgetWithIcon(IconButton, Icons.copy_outlined);
    await tester.enterText(code, 'a');
    await tester.pump();
    expect(preview().value, 10);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, '0x0000000A');
    expect(textOf(tester, code), copied);
    expect(find.text('已复制 0x0000000A'), findsOneWidget);

    await tester.enterText(coordinate('rightEar-y'), '0');
    await tester.pump();
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, '0x0000F00A');
    expect(SpindaPattern.parse(copied!)!.code, preview().code);
    await tester.enterText(code, 'a');
    await tester.pump();
    await tester.enterText(code, '0x123456789');
    await tester.pumpAndSettle();
    expect(preview().value, 10);
    expect(find.textContaining('请输入'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(tester.widget<IconButton>(copy).onPressed, isNull);

    await tester.tap(find.byType(FilterChip));
    await tester.tap(find.text('随机生成'));
    await tester.pumpAndSettle();
    expect(preview().shiny, isTrue);
    expect(find.textContaining('请输入'), findsNothing);
    expect(textOf(tester, code), preview().code);
    expect(preview().code, matches(RegExp(r'^0x[0-9A-F]{8}$')));
  });
}
