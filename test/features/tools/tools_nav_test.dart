import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fl_pokedex/app/router.dart';
import 'package:fl_pokedex/app/theme/theme.dart';

import '../pokedex/fakes.dart';

/// 工具导航与属性相克表集成测试：真实 router + Fake 仓储。
void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester, Size size) async {
    SharedPreferences.setMockInitialValues(const {});
    final pokedex = FakePokedexRepository();
    final favorites = FakeFavoritesRepository();
    final container = ProviderContainer(
      overrides:
          fakeRepositoryOverrides(pokedex: pokedex, favorites: favorites),
    );
    addTearDown(container.dispose);
    addTearDown(favorites.dispose);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: container.read(routerProvider),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 50));
    return container;
  }

  testWidgets('底部导航含「工具」且进入工具落地页与相克表', (tester) async {
    await pumpApp(tester, const Size(390, 844));

    expect(find.text('工具'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, '工具'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, '属性相克表'), findsOneWidget);
    expect(find.text('个体值反推'), findsOneWidget);

    // 落地页入口（含副标题的 Card ListTile）。
    await tester.tap(find.widgetWithText(ListTile, '属性相克表'));
    await tester.pumpAndSettle();
    expect(find.text('选择进攻属性'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('相克表：速查防守视角与全表切换在窄视口不溢出', (tester) async {
    await pumpApp(tester, const Size(320, 640));

    await tester.tap(find.widgetWithText(NavigationDestination, '工具'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '属性相克表'));
    await tester.pumpAndSettle();

    // 切防守视角：出现第一/第二属性选择。
    await tester.tap(find.text('防守'));
    await tester.pumpAndSettle();
    expect(find.text('第一属性'), findsOneWidget);
    expect(find.textContaining('承受攻击'), findsWidgets);

    // 切全表：表头与格子渲染，横向可滚动不溢出。
    await tester.tap(find.text('全表'));
    await tester.pumpAndSettle();
    expect(find.text('攻↘防'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 点按单元格弹出攻防双方 + 倍率。
    await tester.tap(find.text('1×').first);
    await tester.pumpAndSettle();
    expect(find.text('伤害倍率：1×'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏能力值输入更改后即时重算', (tester) async {
    await pumpApp(tester, const Size(360, 720));
    await tester.tap(find.widgetWithText(NavigationDestination, '工具'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('能力值计算器'));
    await tester.pumpAndSettle();

    final base = find.byType(TextField).first;
    await tester.enterText(base, '101');
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('121'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
