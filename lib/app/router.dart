import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/models/filters.dart';
import '../features/favorites/favorites_page.dart';
import '../features/moves/move_detail_page.dart';
import '../features/pokedex/pokedex_home_page.dart';
import '../features/pokedex/providers.dart';
import '../features/pokemon_detail/pokemon_detail_page.dart';
import '../features/settings/settings_page.dart';
import '../features/tools/iv_calculator_page.dart';
import '../features/tools/stat_calculator_page.dart';
import '../features/tools/tools_page.dart';
import '../features/tools/type_chart_page.dart';
import 'shell/adaptive_scaffold.dart';
import 'theme/theme.dart';
import 'update_startup_check.dart';

/// 路由表（architecture.md §9，路径锁死）：
/// ```
/// /                     图鉴（StatefulShellRoute branch 0）
/// /favorites            收藏（branch 1）
/// /tools                工具（branch 2）
/// /tools/type-chart     属性相克表
/// /tools/stat-calculator 能力值计算器
/// /tools/iv-calculator  个体值反推
/// /settings             设置（branch 3）
/// /pokemon/:speciesId   详情
/// /move/:moveId         招式详情
/// /search               详情标签的筛选结果
/// ```
final routerProvider = Provider<GoRouter>((ref) {
  late final GoRouter router;
  router = GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => UpdateStartupCheck(
          child: AdaptiveScaffold(navigationShell: navigationShell),
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const PokedexHomePage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/favorites',
              builder: (context, state) => const FavoritesPage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/tools',
              builder: (context, state) => const ToolsPage(),
              routes: [
                GoRoute(
                  path: 'type-chart',
                  builder: (context, state) => const TypeChartPage(),
                ),
                GoRoute(
                  path: 'stat-calculator',
                  builder: (context, state) => const StatCalculatorPage(),
                ),
                GoRoute(
                  path: 'iv-calculator',
                  builder: (context, state) => const IvCalculatorPage(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage(),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '/pokemon/:speciesId',
        pageBuilder: (context, state) {
          final speciesId =
              int.tryParse(state.pathParameters['speciesId'] ?? '');
          final initialFormId =
              int.tryParse(state.uri.queryParameters['formId'] ?? '');
          final child = speciesId == null
              ? const PokemonDetailPage.notFound()
              : PokemonDetailPage(
                  speciesId: speciesId,
                  initialFormId: initialFormId,
                  onApplyFilter: (filter) =>
                      router.push<void>('/search', extra: filter),
                );
          // extra 携带切换方向时（滑动 / ←/→ 键切上一只下一只）播放
          // 方向性滑入：next 自右、prev 自左，旧页按自身进入方向滑出，
          // 合成翻页观感；列表点入 / deep link 无 extra，走平台默认过渡。
          final direction = state.extra;
          if (direction is! SpeciesSwitchDirection) {
            return MaterialPage(key: state.pageKey, child: child);
          }
          final begin = direction == SpeciesSwitchDirection.next
              ? const Offset(1, 0)
              : const Offset(-1, 0);
          return CustomTransitionPage(
            key: state.pageKey,
            child: child,
            transitionDuration: AppMotion.normal,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: AppMotion.curve,
              );
              return SlideTransition(
                position: Tween(begin: begin, end: Offset.zero).animate(curved),
                child: child,
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/search',
        redirect: (context, state) => state.extra is FilterState ? null : '/',
        builder: (context, state) {
          final filter = state.extra as FilterState;
          // 每层结果页保有自己的筛选和分页，返回时直接露出原页面。
          return ProviderScope(
            overrides: [
              filterProvider
                  .overrideWith(() => FilterNotifier(initial: filter)),
            ],
            child: const PokedexHomePage(),
          );
        },
      ),
      GoRoute(
        path: '/move/:moveId',
        builder: (context, state) {
          final moveId = int.tryParse(state.pathParameters['moveId'] ?? '');
          return moveId == null
              ? const MoveDetailPage.notFound()
              : MoveDetailPage(moveId: moveId);
        },
      ),
    ],
  );
  return router;
});
