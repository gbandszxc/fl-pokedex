// Tristate 只从 dart:ui 暴露（SemanticsNode.flagsCollection 用三态而非 bool）。
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fl_pokedex/app/theme/theme.dart';
import 'package:fl_pokedex/features/pokemon_detail/detail_section_rail.dart';

import '../../shared/test_utils.dart';

/// 试验台每段区块高：远高于视口，滚过一段必然把下一段顶过判定线。
const double _kBlockHeight = 400;

/// 默认挂载段数（与 [kDetailSectionAnchors] 等长；首条用例断言两者同步）。
const int _kSectionCount = 6;

/// 受控试验台：pinned SliverAppBar + [sectionCount] 段 [blockHeight] 高区块
/// + 右侧锚点轨，接线方式与 pokemon_detail_page 的 `_ExpandedDetailBody`
/// 一致（同一 [DetailSectionAnchorScroll]，滚动同经 NotificationListener
/// 驱动——钉定逻辑依赖通知的 dragDetails / 活动边界，controller listener
/// 驱动测不到）。
///
/// [sectionCount] < 6 用来复现「目标分区尚未挂载」——轨道仍在，但
/// 对应的 GlobalKey 没有挂载点。较小的 [blockHeight] 用来复现「目标之后
/// 内容不足一屏」（跳转落点被 maxScrollExtent 截断到底部）。
class _RailHarness extends StatefulWidget {
  const _RailHarness({
    this.sectionCount = _kSectionCount,
    this.blockHeight = _kBlockHeight,
  });

  final int sectionCount;

  final double blockHeight;

  @override
  State<_RailHarness> createState() => _RailHarnessState();
}

class _RailHarnessState extends State<_RailHarness> {
  final ScrollController controller = ScrollController();
  final DetailSectionAnchorScroll anchors = DetailSectionAnchorScroll();
  var activeIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 与页面侧接线一致：pinned header 高度按 MediaQuery 顶部 inset 刷新。
    anchors.pinnedHeaderHeight = pinnedDetailHeaderHeight(context);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void setActive(int index) {
    if (mounted && index != activeIndex) {
      setState(() => activeIndex = index);
    }
  }

  bool handleScrollNotification(ScrollNotification notification) =>
      anchors.handleScrollNotification(notification, controller, setActive);

  @override
  Widget build(BuildContext context) {
    return wrapTheme(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: handleScrollNotification,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  const SliverAppBar(
                    pinned: true,
                    automaticallyImplyLeading: false,
                  ),
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        for (var index = 0;
                            index < widget.sectionCount;
                            index++)
                          KeyedSubtree(
                            key: anchors.sectionKeys[index],
                            child: SizedBox(
                              height: widget.blockHeight,
                              // 区块文案避开锚点短名，保证 find.text 无二义。
                              child: Text('第 $index 段'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          DetailSectionRail(
            activeIndex: activeIndex,
            onSelected: (index) =>
                anchors.jumpTo(context, controller, index, setActive),
          ),
        ],
      ),
    );
  }
}

void main() {
  Future<_RailHarnessState> pumpHarness(
    WidgetTester tester, {
    int sectionCount = _kSectionCount,
    double blockHeight = _kBlockHeight,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _RailHarness(sectionCount: sectionCount, blockHeight: blockHeight),
    );
    await tester.pumpAndSettle();
    return tester.state<_RailHarnessState>(find.byType(_RailHarness));
  }

  DetailSectionRail rail(WidgetTester tester) =>
      tester.widget<DetailSectionRail>(find.byType(DetailSectionRail));

  testWidgets('六段锚点：短名与完整名 Tooltip 齐备，轨道固定宽 56', (tester) async {
    await pumpHarness(tester);

    // 试验台默认段数与锚点表同步（否则挂载点错位，后续用例失真）。
    expect(kDetailSectionAnchors.length, _kSectionCount);
    for (final anchor in kDetailSectionAnchors) {
      // 短名两字（轨道仅 56 宽，放不下完整名）。
      expect(anchor.shortLabel.length, 2);
      expect(find.text(anchor.shortLabel), findsOneWidget);
      // 完整名走 Tooltip（hover / 长按）与无障碍标签。
      expect(find.byTooltip(anchor.label), findsOneWidget);
    }
    expect(
      tester.getSize(find.byType(DetailSectionRail)).width,
      56,
      reason: '锚点轨固定宽 56（一次性布局常量）',
    );
  });

  testWidgets('内容列在轨内水平居中：图标与短名中心对齐轨中心，指示条贴轨左缘', (tester) async {
    await pumpHarness(tester);

    final railRect = tester.getRect(find.byType(DetailSectionRail));
    expect(railRect.width, 56);

    // 回归（实机红框「内容贴左没居中」）：Stack 被父 Column stretch 成整轨
    // 宽后，非定位的内容列曾按 topLeft 贴左缘。逐项断言图标中心 x 与轨中心
    // x 相差 ≤1px——短名与图标同列居中，验图标即验整列。
    for (final anchor in kDetailSectionAnchors) {
      final iconCenterDx = tester.getRect(find.byIcon(anchor.icon)).center.dx;
      expect(
        (iconCenterDx - railRect.center.dx).abs(),
        lessThanOrEqualTo(1),
        reason: '${anchor.label} 的图标未在锚点轨内水平居中',
      );
    }

    // 激活指示条不参与 Stack 居中：仍贴轨左缘、宽 2px（DESIGN.md §7 细线
    // accent）。试验台初始激活第 0 项，轨内唯一的 ColoredBox 即其指示条。
    final indicatorRect = tester.getRect(
      find.descendant(
        of: find.byType(DetailSectionRail),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(indicatorRect.width, 2, reason: '激活指示条为 2px 细线');
    expect(
      (indicatorRect.left - railRect.left).abs(),
      lessThanOrEqualTo(0.5),
      reason: '激活指示条必须贴轨左缘',
    );
  });

  testWidgets('Tooltip 向上弹出且悬停 300ms 才出现：不遮挡相邻项', (tester) async {
    await pumpHarness(tester);

    final tooltips = tester.widgetList<Tooltip>(find.byType(Tooltip)).toList();
    expect(tooltips.length, kDetailSectionAnchors.length);
    for (final tooltip in tooltips) {
      // 默认 preferBelow: true 向下弹会盖住正下方相邻项（实机圈注「存在
      // 遮挡」）；从 widget 树读属性，而非只看渲染结果。
      expect(tooltip.preferBelow, isFalse, reason: 'Tooltip 必须向上弹出');
      // 掠过不即弹：悬停满等待时长才出现。
      expect(tooltip.waitDuration, const Duration(milliseconds: 300));
    }
  });

  testWidgets('点击锚点：滚动到位且目标顶部落在 pinned AppBar 之下 8px', (tester) async {
    final state = await pumpHarness(tester);
    expect(state.controller.offset, 0);

    await tester.tap(find.text('招式')); // 第 4 段（下标 3）
    await tester.pumpAndSettle();

    expect(state.controller.offset, greaterThan(0));
    final viewportTop = tester.getRect(find.byType(CustomScrollView)).top;
    final blockTop =
        tester.getRect(find.byKey(state.anchors.sectionKeys[3])).top;
    // 目标顶 = 视口顶 + AppBar(kToolbarHeight) + 8px 余量：标题不被 pinned
    // AppBar 盖住，也不是 Scrollable.ensureVisible(alignment: 0) 的顶端对齐。
    expect(
      blockTop - viewportTop,
      moreOrLessEquals(kToolbarHeight + AppSpacing.s, epsilon: 1),
    );
    // 落点即激活项：点击后高亮不落后一段。
    expect(rail(tester).activeIndex, 3);
  });

  testWidgets('系统顶部 inset：跳转落点与高亮都让出状态栏高度', (tester) async {
    // Android 平板 / iPad：expanded 分支同样带状态栏 inset，pinned header
    // 实际高 = kToolbarHeight + inset，落点必须按它让位而不是只减 56。
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPadding);

    final state = await pumpHarness(tester);

    await tester.tap(find.text('招式')); // 第 4 段（下标 3）
    await tester.pumpAndSettle();

    final viewportTop = tester.getRect(find.byType(CustomScrollView)).top;
    final blockTop =
        tester.getRect(find.byKey(state.anchors.sectionKeys[3])).top;
    expect(
      blockTop - viewportTop,
      moreOrLessEquals(kToolbarHeight + 24 + AppSpacing.s, epsilon: 1),
    );
    // 判定线同步让位：落点仍是被点项，不错位。
    expect(rail(tester).activeIndex, 3);
  });

  testWidgets('滚动越段：激活项随滚动切换，到底兜底到末段', (tester) async {
    final state = await pumpHarness(tester);
    expect(rail(tester).activeIndex, 0);

    // 滚过第 2 段（下标 1）的判定线。
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(rail(tester).activeIndex, 1);
    expect(state.anchors.activeIndexFor(state.controller), 1);

    // 直到底部：末段之后没有足够内容把它顶到内容区顶部（maxScrollExtent
    // 先到），高亮兜底在末段。
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(
      state.controller.offset,
      moreOrLessEquals(state.controller.position.maxScrollExtent, epsilon: 1),
    );
    expect(rail(tester).activeIndex, kDetailSectionAnchors.length - 1);
  });

  testWidgets('目标分区未挂载：跳转静默忽略，不抛异常', (tester) async {
    // 只挂载前两段：下标 4（资料）没有挂载点。
    final state = await pumpHarness(tester, sectionCount: 2);

    state.anchors.jumpTo(
      tester.element(find.byType(DetailSectionRail)),
      state.controller,
      4,
      state.setActive,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(state.controller.offset, 0);

    // 轨道照常渲染，点击同一路径（jumpTo → key 无 currentContext）。
    await tester.tap(find.text('资料'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(state.controller.offset, 0);
    expect(state.anchors.activeIndexFor(state.controller), 0);
  });

  testWidgets('系统关闭动画：单帧内直接到位，不播 AppMotion.slow', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final state = await pumpHarness(tester);
    await tester.tap(find.text('招式'));
    // 一个泵帧：走动画的话此时才刚离开起点。
    await tester.pump();
    // 目标 = 第 4 段区块顶（56 + 3×400）− AppBar 56 − 8px 余量。
    expect(
      state.controller.offset,
      moreOrLessEquals(3 * _kBlockHeight - AppSpacing.s, epsilon: 1),
      reason: '关闭动画时应直接落到「招式」标题贴 AppBar 之下 8px 处',
    );
  });

  testWidgets('激活项以完整名暴露 button / selected 语义', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHarness(tester);

    // 节点 label 是「完整名 + 短名」（Tooltip 的 Semantics 与短名文本合并），
    // 故按完整名做前缀匹配。
    Finder anchor(String label) => find.bySemanticsLabel(RegExp('^$label'));

    final active = tester.getSemantics(anchor('图鉴说明'));
    expect(active.flagsCollection.isButton, isTrue);
    expect(active.flagsCollection.isSelected, Tristate.isTrue);
    // 非激活项显式标注为未选中（selected: false），不是「无此状态」。
    expect(
      tester.getSemantics(anchor('资料')).flagsCollection.isSelected,
      Tristate.isFalse,
    );

    // 激活态跟随跳转更新。
    await tester.tap(find.text('资料'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(anchor('资料')).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    // 语义句柄须在测试体末尾释放（校验先于 tearDown 执行）。
    semantics.dispose();
  });

  group('跳转后钉定（防「落底错亮末段」回归）', () {
    testWidgets('目标之后内容不足一屏：落点被截到底部，高亮钉在被点项', (tester) async {
      // 块高 170：点「招式」（下标 3）的目标偏移 = 3×170 − 8 = 502，超过
      // maxScrollExtent（56 + 6×170 − 600 = 476）——末段之后不足一屏。
      final state = await pumpHarness(tester, blockHeight: 170);

      // 前置条件确认：目标偏移确实超过滚动上限（截断必然发生）。
      final maxExtent = state.controller.position.maxScrollExtent;
      expect(maxExtent, lessThan(3 * 170 - AppSpacing.s));

      await tester.tap(find.text('招式'));
      await tester.pumpAndSettle();

      expect(
        state.controller.offset,
        moreOrLessEquals(maxExtent, epsilon: 1),
        reason: '落点被 maxScrollExtent 截断到页面底部',
      );
      // 滚动跟随口径下「到底即认末段」；钉定压过它，高亮仍是被点的「招式」。
      expect(
        state.anchors.activeIndexFor(state.controller), _kSectionCount - 1);
      expect(rail(tester).activeIndex, 3);
    });

    testWidgets('跳转完成后用户拖拽：钉定解除，高亮恢复滚动跟随', (tester) async {
      final state = await pumpHarness(tester);

      await tester.tap(find.text('招式'));
      await tester.pumpAndSettle();
      expect(rail(tester).activeIndex, 3); // 钉定生效

      // 向上拖到底（拖拽随时解除钉定）：高亮交还滚动跟随，按「到底认末段」
      // 亮「资料」——与钉定中的「招式」形成对照。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(
          state.controller.offset, state.controller.position.maxScrollExtent);
      expect(rail(tester).activeIndex, kDetailSectionAnchors.length - 1);

      // 反向拖回顶部：跟随照常工作，不被残留钉定卡住。
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(state.controller.offset, 0);
      expect(rail(tester).activeIndex, 0);
    });

    testWidgets('跳转完成后滚轮滚动：程序性活动已结束，新滚动解除钉定', (tester) async {
      final state = await pumpHarness(tester);

      await tester.tap(find.text('招式'));
      await tester.pumpAndSettle();
      expect(rail(tester).activeIndex, 3);

      // 滚轮（pointer scroll，dragDetails 为 null）：走「programmatic 计数
      // 已归零后的新滚动活动」路径解除钉定。向回滚 200：落点 1192 − 200 =
      // 992，「招式」顶退回判定线之下，按几何「进化」段激活。
      final testPointer = TestPointer(
        tester.nextPointer,
        PointerDeviceKind.mouse,
      );
      // scroll 事件必须带光标位置：先 hover 落到滚动视口内再派发滚轮。
      await tester.sendEventToBinding(
        testPointer.hover(tester.getCenter(find.byType(CustomScrollView))),
      );
      await tester.sendEventToBinding(
        testPointer.scroll(const Offset(0, -200)),
      );
      await tester.pumpAndSettle();

      expect(
        state.controller.offset,
        moreOrLessEquals(3 * _kBlockHeight - AppSpacing.s - 200, epsilon: 1),
      );
      expect(rail(tester).activeIndex, 2);
    });

    testWidgets('连点不同锚点：高亮与落点以最后一次为准', (tester) async {
      final state = await pumpHarness(tester);

      await tester.tap(find.text('招式'));
      // 第一次跳转动画进行中（只泵一帧）立即点「种族」：新 animateTo 打断
      // 旧动画，被打断动画的 ScrollEnd 不得把钉定交给高亮判定（计数归还）。
      await tester.pump();
      await tester.tap(find.text('种族'));
      await tester.pumpAndSettle();

      // 落点在「种族」顶（456 − 56 − 8 = 392），不截断。
      expect(
        state.controller.offset,
        moreOrLessEquals(_kBlockHeight - AppSpacing.s, epsilon: 1),
      );
      // 高亮钉在最后一次被点的「种族」；若钉定未随连点更新，会残留「招式」。
      expect(rail(tester).activeIndex, 1);
    });
  });
}
