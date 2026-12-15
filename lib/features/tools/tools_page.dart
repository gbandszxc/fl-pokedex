import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:fl_pokedex/app/theme/tokens.dart';

/// 工具落地页：离线小工具入口（相克表 / 能力值计算器 / 个体值反推）。
class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    const entries = [
      (
        path: '/tools/type-chart',
        icon: Icons.grid_on_outlined,
        title: '属性相克表',
        subtitle: '18 属性攻防倍率速查与全表',
      ),
      (
        path: '/tools/stat-calculator',
        icon: Icons.calculate_outlined,
        title: '能力值计算器',
        subtitle: '按种族值 / 等级 / 个体值 / 努力值 / 性格算单项能力',
      ),
      (
        path: '/tools/iv-calculator',
        icon: Icons.search_outlined,
        title: '个体值反推',
        subtitle: '由实际能力值穷举可行个体值范围',
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('工具')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppPagePadding.compact,
            AppSpacing.m,
            AppPagePadding.compact,
            AppSpacing.xl,
          ),
          children: [
            for (final (i, entry) in entries.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.m),
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(entry.icon, size: 28, color: scheme.primary),
                  title: Text(entry.title, style: textTheme.titleMedium),
                  subtitle: Text(
                    entry.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  // 触达目标 ≥ 56。
                  isThreeLine: true,
                  onTap: () => context.push(entry.path),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
