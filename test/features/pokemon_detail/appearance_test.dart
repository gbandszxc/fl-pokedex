import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fl_pokedex/app/theme/theme.dart';
import 'package:fl_pokedex/core/di.dart';
import 'package:fl_pokedex/data/database/pokedex_database.dart';
import 'package:fl_pokedex/data/repository/pokedex_repository_impl.dart';
import 'package:fl_pokedex/features/pokemon_detail/appearance_selector.dart';
import 'package:fl_pokedex/features/pokemon_detail/detail_section_rail.dart';
import 'package:fl_pokedex/features/pokemon_detail/pokemon_detail_page.dart';
import 'package:fl_pokedex/features/pokemon_detail/spinda_artwork.dart';
import 'package:fl_pokedex/features/pokemon_detail/spinda_generator.dart';
import 'package:fl_pokedex/features/pokemon_detail/type_matchups_section.dart';
import 'package:fl_pokedex/shared/widgets/type_badge.dart';

import '../../helpers/sqlite_loader.dart';
import 'fake_repositories.dart';

void main() {
  loadSqliteForHostTests();

  Future<void> open(WidgetTester tester, int id, Size size) async {
    final db = PokedexDatabase(
      PokedexDatabase.readOnlyExecutor(File('assets/database/pokedex.db')),
    );
    addTearDown(db.close);
    final favorites = FakeFavoritesRepository();
    addTearDown(favorites.dispose);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pokedexRepositoryProvider.overrideWithValue(PokedexRepositoryImpl(
          db,
          loadManifestJson: () async => {},
        )),
        favoritesRepositoryProvider.overrideWithValue(favorites),
      ],
      child: MaterialApp(
        theme: buildLightTheme(),
        home: PokemonDetailPage(speciesId: id),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder artwork(String stem) =>
      find.byKey(ValueKey<String?>('assets/pokemon/full/$stem.webp'));

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('洛托姆六个形态的缩略图对应各自立绘，横滚后可切换', (tester) async {
    await open(tester, 479, const Size(360, 640));
    const forms = {
      '洛托姆': '479',
      '加热洛托姆': '10008',
      '清洗洛托姆': '10009',
      '结冰洛托姆': '10010',
      '旋转洛托姆': '10011',
      '切割洛托姆': '10012',
    };
    for (final entry in forms.entries) {
      final chip = find.widgetWithText(FormChoiceChip, entry.key);
      final image = tester.widget<Image>(
        find.descendant(of: chip, matching: find.byType(Image)),
      );
      final thumbnail = image.image as ResizeImage;
      expect((thumbnail.imageProvider as AssetImage).assetName,
          'assets/pokemon/full/${entry.value}.webp');
      expect(thumbnail.width, image.width!.round());
      expect(
          tester.widget<FormChoiceChip>(chip).selected, entry.value == '479');
    }
    // 点到第三个按钮露出的部分时，仅滚动形态行，不收起详情头部。
    final cleaning = find.widgetWithText(FormChoiceChip, '清洗洛托姆');
    final before = tester.getRect(cleaning);
    final titleY = tester.getTopLeft(find.text('#479')).dy;
    expect(before.right, greaterThan(360));
    await tester.tapAt(before.centerLeft + const Offset(10, 0));
    await tester.pumpAndSettle();
    expect(artwork('10009'), findsOneWidget);
    expect(tester.getRect(cleaning).right, lessThanOrEqualTo(360));
    expect(tester.getTopLeft(find.text('#479')).dy, titleY);
    await choose(tester, '切割洛托姆');
    expect(artwork('10012'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('detail_header_type_grass')), findsOneWidget);
    expect(
        tester
            .widget<FormChoiceChip>(
                find.widgetWithText(FormChoiceChip, '切割洛托姆'))
            .selected,
        isTrue);
  });

  testWidgets('窄屏樱花儿立绘和提示双向切换，不改变草属性', (tester) async {
    await open(tester, 421, const Size(320, 568));
    expect(artwork('421'), findsOneWidget);
    await choose(tester, '晴天形态');
    expect(artwork('421-sunshine'), findsOneWidget);
    expect(find.textContaining('花瓣展开'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('detail_header_type_grass')), findsOneWidget);
    await choose(tester, '阴天形态');
    expect(artwork('421'), findsOneWidget);
    expect(find.textContaining('花瓣合拢'), findsOneWidget);
  });

  testWidgets('宽屏哲尔尼亚斯默认放松，可切换活跃模式', (tester) async {
    await open(tester, 716, const Size(1440, 900));
    expect(artwork('716'), findsOneWidget);
    await choose(tester, '活跃模式');
    expect(artwork('716-active'), findsOneWidget);
  });

  testWidgets('未知图腾收在同一入口，符号可选，关闭面板保持选择', (tester) async {
    await open(tester, 201, const Size(360, 640));
    expect(find.text('F'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    await choose(tester, '28 种外观');
    expect(find.text('A'), findsOneWidget);
    expect(find.text('!'), findsOneWidget);
    expect(find.text('?').hitTestable(), findsOneWidget);
    await choose(tester, '?');
    expect(artwork('201-question'), findsOneWidget);
    await choose(tester, '28 种外观');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(artwork('201-question'), findsOneWidget);
  });

  testWidgets('霜奶仙能选择最后一个组合，超极巨化仍独立切换', (tester) async {
    await open(tester, 869, const Size(360, 720));
    await choose(tester, '63 种外观');
    await choose(tester, '三色综合\n蝴蝶结糖饰');
    expect(artwork('869-rainbow-swirl-ribbon-sweet'), findsOneWidget);
    await choose(tester, '63 种外观');
    expect(find.text('三色综合\n蝴蝶结糖饰').hitTestable(), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await choose(tester, '超极巨化');
    expect(artwork('10223'), findsOneWidget);
    expect(find.text('63 种外观'), findsNothing);
  });

  testWidgets('性别图切换不替换独立形态，切至超极巨化后隐藏性别入口', (tester) async {
    await open(tester, 25, const Size(320, 568));
    expect(find.byType(SpindaGeneratorButton), findsNothing);
    await choose(tester, '雌性');
    expect(artwork('25-female'), findsOneWidget);
    await choose(tester, '雄性');
    expect(artwork('25-male'), findsOneWidget);
    await choose(tester, '原画');
    expect(artwork('25'), findsOneWidget);
    await choose(tester, '超极巨化');
    expect(artwork('10199'), findsOneWidget);
    expect(find.text('雌性'), findsNothing);
  });

  for (final size in [const Size(320, 568), const Size(1440, 900)]) {
    testWidgets('晃晃斑 $size：应用异色斑纹，取消重选后保留，能恢复原画', (tester) async {
      await open(tester, 327, size);
      expect(artwork('327'), findsOneWidget);
      await choose(tester, '斑纹生成器');
      final field = find.byKey(const ValueKey('spinda-code'));
      await tester.enterText(field, '0x00abcdef');
      await tester.tap(find.widgetWithText(FilterChip, '异色'));
      await tester.pumpAndSettle();
      await choose(tester, '应用斑纹');
      final applied = tester.widget<SpindaArtwork>(find.byType(SpindaArtwork));
      expect(applied.pattern.code, '0x00ABCDEF');
      expect(applied.pattern.shiny, isTrue);

      await choose(tester, '斑纹生成器');
      expect(tester.widget<TextField>(field).controller!.text, '0x00ABCDEF');
      await tester.enterText(field, 'FFFFFFFF');
      await tester.tap(find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(CloseButton),
      ));
      await tester.pumpAndSettle();
      expect(tester.widget<SpindaArtwork>(find.byType(SpindaArtwork)).pattern,
          same(applied.pattern));
      await choose(tester, '恢复原画');
      expect(artwork('327'), findsOneWidget);
      expect(find.byType(SpindaArtwork), findsNothing);
    });
  }

  Finder multiplierRow(String multiplier) {
    final label = find.descendant(
      of: find.byType(TypeMatchupsSection),
      matching: find.text(multiplier),
    ).first;
    return find.ancestor(
      of: label,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Row &&
            widget.children.any((child) => child is Expanded && child.child is Wrap),
      ),
    );
  }

  Finder badgeInMultiplier(String type, String multiplier) => find.descendant(
    of: multiplierRow(multiplier),
    matching: find.byWidgetPredicate(
      (widget) => widget is TypeBadge && widget.type == type,
    ),
  );

  testWidgets('360 宽的克制页签随喷火龙形态更新', (tester) async {
    await open(tester, 6, const Size(360, 720));
    final tab = find.widgetWithText(Tab, '克制');
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(badgeInMultiplier('rock', '4×'), findsOneWidget);
    expect(badgeInMultiplier('ground', '0×'), findsOneWidget);

    // The tab is pinned; expand the outer header to reach the form switch.
    tester.state<NestedScrollViewState>(find.byType(NestedScrollView))
        .outerController.jumpTo(0);
    await tester.pumpAndSettle();
    final mega = find.widgetWithText(FormChoiceChip, '超级喷火龙Ｘ');
    await tester.ensureVisible(mega);
    await tester.pumpAndSettle();
    await tester.tap(mega);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TypeMatchupsSection>(find.byType(TypeMatchupsSection)).types,
      ['fire', 'dragon'],
    );
    expect(badgeInMultiplier('rock', '2×'), findsOneWidget);
    expect(find.text('4×'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('阿尔宙斯切换单属性，立绘、徽章和克制同步', (tester) async {
    await open(tester, 493, const Size(960, 800));
    expect(badgeInMultiplier('ghost', '0×'), findsOneWidget);
    await choose(tester, '18 种外观');
    await choose(tester, '火属性');
    expect(artwork('493-fire'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('detail_header_type_fire')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('detail_header_type_normal')), findsNothing);

    await tester.tap(find.descendant(
      of: find.byType(DetailSectionRail),
      matching: find.text('克制'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('属性克制').hitTestable(), findsOneWidget);
    expect(badgeInMultiplier('water', '2×'), findsOneWidget);
    expect(find.text('0×'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
