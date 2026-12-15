import 'package:flutter/material.dart';

import 'package:fl_pokedex/app/theme/tokens.dart';
import 'package:fl_pokedex/domain/models/type_matchups.dart';
import 'package:fl_pokedex/shared/widgets/type_badge.dart';

/// 属性相克表页（现代主系列 18 基础属性，第六世代起）。
///
/// 数据唯一来源 `lib/domain/models/type_matchups.dart`；仅计算属性倍率，
/// 不含特性 / 招式例外 / 道具。
class TypeChartPage extends StatefulWidget {
  const TypeChartPage({super.key});

  @override
  State<TypeChartPage> createState() => _TypeChartPageState();
}

class _TypeChartPageState extends State<TypeChartPage> {
  /// 表内属性顺序（单一来源 [baseTypeChartIds]）。
  late final List<String> _typeIds = baseTypeChartIds();

  /// 速查 / 全表。
  bool _fullTable = false;

  /// 进攻 / 防守视角。
  bool _attacking = true;

  /// 进攻属性。
  String _attackType = 'normal';

  /// 防守属性（第二个可为空 = 单属性）。
  String _defendPrimary = 'normal';
  String? _defendSecondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pad = AppPagePadding.compact;
    return Scaffold(
      appBar: AppBar(title: const Text('属性相克表')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, AppSpacing.m, pad, AppSpacing.xl),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('速查')),
                ButtonSegment(value: true, label: Text('全表')),
              ],
              selected: {_fullTable},
              onSelectionChanged: (s) => setState(() => _fullTable = s.first),
            ),
            const SizedBox(height: AppSpacing.m),
            if (!_fullTable) ...[
              _ModeToggle(
                attacking: _attacking,
                onChanged: (v) => setState(() => _attacking = v),
              ),
              const SizedBox(height: AppSpacing.m),
              _attacking
                  ? _AttackQuickView(
                      attackType: _attackType,
                      onSelect: (t) => setState(() => _attackType = t),
                      typeIds: _typeIds,
                    )
                  : _DefendQuickView(
                      primary: _defendPrimary,
                      secondary: _defendSecondary,
                      onSelectPrimary: (t) => setState(() {
                        _defendPrimary = t;
                        if (_defendSecondary == t) _defendSecondary = null;
                      }),
                      onSelectSecondary: (t) => setState(() {
                        _defendSecondary = t;
                      }),
                      typeIds: _typeIds,
                    ),
            ] else
              Text(
                '横向滑动看全表：行是进攻，列是防守。',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            const SizedBox(height: AppSpacing.m),
            if (_fullTable)
              _FullChartTable(
                typeIds: _typeIds,
                onCellTap: (attack, defend, multiplier) =>
                    _showCellDetail(attack, defend, multiplier),
              ),
          ],
        ),
      ),
    );
  }

  void _showCellDetail(String attack, String defend, double multiplier) {
    final attackZh = kTypeNamesZh[attack] ?? attack;
    final defendZh = kTypeNamesZh[defend] ?? defend;
    showDialog<void>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('$attackZh → $defendZh'),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Text('伤害倍率：${multiplierLabel(multiplier)}'),
          ),
        ],
      ),
    );
  }
}

/// 速查/全表共用的倍率文案（0×/¼×/½×/1×/2×/4×）。
String multiplierLabel(double m) => switch (m) {
      0 => '0×',
      0.25 => '¼×',
      0.5 => '½×',
      1 => '1×',
      2 => '2×',
      4 => '4×',
      _ => '$m×',
    };

/// 进攻 / 防守视角切换。
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.attacking, required this.onChanged});

  final bool attacking;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: true, label: Text('进攻')),
        ButtonSegment(value: false, label: Text('防守')),
      ],
      selected: {attacking},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// 速查・进攻视角：选进攻属性，展示对 18 单属性目标的倍率分组（含 1×）。
class _AttackQuickView extends StatelessWidget {
  const _AttackQuickView({
    required this.attackType,
    required this.onSelect,
    required this.typeIds,
  });

  final String attackType;
  final ValueChanged<String> onSelect;
  final List<String> typeIds;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final groups = <double, List<String>>{};
    for (final defender in typeIds) {
      final m = typeEffectiveness(attackType, [defender]);
      groups.putIfAbsent(m, () => []).add(defender);
    }
    const order = [4.0, 2.0, 1.0, 0.5, 0.25, 0.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('选择进攻属性', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.s),
        _TypeSelector(
          typeIds: typeIds,
          selected: attackType,
          onSelect: (type) => onSelect(type!),
        ),
        const SizedBox(height: AppSpacing.m),
        for (final m in order.where(groups.containsKey)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              '${multiplierLabel(m)}（被攻击目标）',
              style: textTheme.labelLarge,
            ),
          ),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              for (final t in groups[m]!)
                TypeBadge(type: t, size: TypeBadgeSize.sm),
            ],
          ),
        ],
      ],
    );
  }
}

/// 速查・防守视角：选 1–2 个不同防守属性，展示承受 18 属性攻击的倍率分组。
class _DefendQuickView extends StatelessWidget {
  const _DefendQuickView({
    required this.primary,
    required this.secondary,
    required this.onSelectPrimary,
    required this.onSelectSecondary,
    required this.typeIds,
  });

  final String primary;
  final String? secondary;
  final ValueChanged<String> onSelectPrimary;
  final ValueChanged<String?> onSelectSecondary;
  final List<String> typeIds;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final defenderTypes = secondary == null ? [primary] : [primary, secondary!];
    final groups = incomingTypeMatchups(defenderTypes);
    const order = [4.0, 2.0, 1.0, 0.5, 0.25, 0.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('第一属性', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.s),
        _TypeSelector(
          typeIds: typeIds,
          selected: primary,
          onSelect: (type) => onSelectPrimary(type!),
        ),
        const SizedBox(height: AppSpacing.m),
        Text('第二属性（可留空）', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.s),
        _TypeSelector(
          typeIds: typeIds,
          selected: secondary,
          allowNone: true,
          excluded: primary,
          onSelect: onSelectSecondary,
        ),
        const SizedBox(height: AppSpacing.m),
        for (final m in order.where(groups.containsKey)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              '${multiplierLabel(m)}（承受攻击）',
              style: textTheme.labelLarge,
            ),
          ),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              for (final t in groups[m]!)
                TypeBadge(type: t, size: TypeBadgeSize.sm),
            ],
          ),
        ],
      ],
    );
  }
}

/// 窄屏使用单行选择器，让攻防结果不用越过两屏属性按钮。
class _TypeSelector extends StatelessWidget {
  const _TypeSelector({
    required this.typeIds,
    required this.selected,
    required this.onSelect,
    this.allowNone = false,
    this.excluded,
  });

  static const _none = '';
  final List<String> typeIds;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final bool allowNone;
  final String? excluded;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(border: OutlineInputBorder()),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected ?? _none,
          isExpanded: true,
          isDense: true,
          items: [
            if (allowNone)
              const DropdownMenuItem(value: _none, child: Text('无第二属性')),
            for (final type in typeIds)
              if (type != excluded)
                DropdownMenuItem(
                  value: type,
                  child: Text(kTypeNamesZh[type] ?? type),
                ),
          ],
          onChanged: (type) => onSelect(type == _none ? null : type),
        ),
      ),
    );
  }
}

/// 全表：左侧固定进攻属性标签列 + 横向滚动的防守属性网格。
///
/// 每格直接显示倍率文案（无 color-only 语义），点按弹出攻防双方与数值。
class _FullChartTable extends StatelessWidget {
  const _FullChartTable({required this.typeIds, required this.onCellTap});

  final List<String> typeIds;
  final void Function(String attack, String defend, double multiplier)
      onCellTap;

  static const _cellExtent = kMinInteractiveDimension;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 左侧固定标签列：表头占位 + 18 行进攻属性名。
        SizedBox(
          width: _cellExtent + AppSpacing.s,
          child: Column(
            children: [
              SizedBox(
                height: _cellExtent,
                child: Center(
                  child: Text('攻↘防', style: textTheme.labelSmall),
                ),
              ),
              for (final attack in typeIds)
                SizedBox(
                  height: _cellExtent,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      kTypeNamesZh[attack] ?? attack,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 防守属性表头。
                Row(
                  children: [
                    for (final defend in typeIds)
                      SizedBox(
                        width: _cellExtent,
                        height: _cellExtent,
                        child: Center(
                          child: Text(
                            kTypeNamesZh[defend] ?? defend,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
                for (final attack in typeIds)
                  Row(
                    children: [
                      for (final defend in typeIds)
                        _ChartCell(
                          attack: attack,
                          defend: defend,
                          multiplier: typeEffectiveness(attack, [defend]),
                          onTap: onCellTap,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 全表单元格：倍率文案 + 无障碍标签 + 点按回调。
class _ChartCell extends StatelessWidget {
  const _ChartCell({
    required this.attack,
    required this.defend,
    required this.multiplier,
    required this.onTap,
  });

  final String attack;
  final String defend;
  final double multiplier;
  final void Function(String, String, double) onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = multiplierLabel(multiplier);
    return Semantics(
      button: true,
      label:
          '${kTypeNamesZh[attack] ?? attack}攻击${kTypeNamesZh[defend] ?? defend}：$label',
      child: Tooltip(
        message:
            '${kTypeNamesZh[attack] ?? attack} → ${kTypeNamesZh[defend] ?? defend}：$label',
        child: InkWell(
          onTap: () => onTap(attack, defend, multiplier),
          child: Container(
            width: _FullChartTable._cellExtent,
            height: _FullChartTable._cellExtent,
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).dividerColor,
                width: 0.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: textTheme.labelSmall,
            ),
          ),
        ),
      ),
    );
  }
}
