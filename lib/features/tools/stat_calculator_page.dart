import 'package:flutter/material.dart';

import 'package:fl_pokedex/app/theme/tokens.dart';
import 'package:fl_pokedex/shared/widgets/widgets.dart';
import 'stat_inputs.dart';
import 'stat_math.dart';

/// 能力值计算器：单项能力值（第三世代起等级制公式）。
///
/// 明确不适用于传说 阿尔宙斯 / GO 等非等级制游戏；结果只来自合法输入，
/// 不做静默钳制。
class StatCalculatorPage extends StatefulWidget {
  const StatCalculatorPage({super.key});

  @override
  State<StatCalculatorPage> createState() => _StatCalculatorPageState();
}

class _StatCalculatorPageState extends State<StatCalculatorPage> {
  StatKind _kind = StatKind.other;

  final _base = TextEditingController(text: '100');
  final _level = TextEditingController(text: '50');
  final _iv = TextEditingController(text: '31');
  final _ev = TextEditingController(text: '0');

  NatureModifier _nature = NatureModifier.neutral;

  @override
  void dispose() {
    _base.dispose();
    _level.dispose();
    _iv.dispose();
    _ev.dispose();
    super.dispose();
  }

  /// 解析 + 范围校验；null 表示该输入当前不合法（携带原因）。
  ({int? value, String? error}) _parse(
    TextEditingController controller,
    int min,
    int max,
  ) {
    final raw = controller.text.trim();
    if (raw.isEmpty) {
      return (value: null, error: '请填写');
    }
    final v = int.tryParse(raw);
    if (v == null || v < min || v > max) {
      return (value: null, error: '应在 $min–$max 之间');
    }
    return (value: v, error: null);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pad = AppPagePadding.compact;

    final base = _parse(_base, 1, 255);
    final level = _parse(_level, 1, 100);
    final iv = _parse(_iv, 0, 31);
    final ev = _parse(_ev, 0, 252);

    final int? result;
    if (base.value == null ||
        level.value == null ||
        iv.value == null ||
        ev.value == null) {
      result = null;
    } else {
      result = computeStat(
        kind: _kind,
        base: base.value!,
        level: level.value!,
        iv: iv.value!,
        ev: ev.value!,
        nature: _nature,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('能力值计算器')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, AppSpacing.m, pad, AppSpacing.xl),
          children: [
            SegmentedButton<StatKind>(
              segments: const [
                ButtonSegment(value: StatKind.hp, label: Text('HP')),
                ButtonSegment(value: StatKind.other, label: Text('其它能力')),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: AppSpacing.m),
            IntValueField(
              controller: _base,
              onChanged: (_) => setState(() {}),
              label: '种族值',
              min: 1,
              max: 255,
              errorText: base.error,
              helperText: '范围 1–255',
            ),
            const SizedBox(height: AppSpacing.m),
            IntValueField(
              controller: _level,
              onChanged: (_) => setState(() {}),
              label: '等级',
              min: 1,
              max: 100,
              errorText: level.error,
              helperText: '范围 1–100',
            ),
            const SizedBox(height: AppSpacing.s),
            QuickValueChips(
              values: const [50, 100],
              current: int.tryParse(_level.text),
              onSelected: (v) => setState(
                () => _level.text = '$v',
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            IntValueField(
              controller: _iv,
              onChanged: (_) => setState(() {}),
              label: '个体值（IV）',
              min: 0,
              max: 31,
              errorText: iv.error,
              helperText: '范围 0–31',
            ),
            const SizedBox(height: AppSpacing.s),
            QuickValueChips(
              values: const [0, 31],
              current: int.tryParse(_iv.text),
              onSelected: (v) => setState(() => _iv.text = '$v'),
            ),
            const SizedBox(height: AppSpacing.m),
            IntValueField(
              controller: _ev,
              onChanged: (_) => setState(() {}),
              label: '努力值（EV）',
              min: 0,
              max: 252,
              errorText: ev.error,
              helperText: '范围 0–252',
            ),
            const SizedBox(height: AppSpacing.s),
            QuickValueChips(
              values: const [0, 4, 252],
              current: int.tryParse(_ev.text),
              onSelected: (v) => setState(() => _ev.text = '$v'),
            ),
            const SizedBox(height: AppSpacing.m),
            if (_kind == StatKind.other) ...[
              Text('性格修正（HP 不适用）', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.s),
              SegmentedButton<NatureModifier>(
                segments: [
                  for (final n in NatureModifier.values)
                    ButtonSegment(value: n, label: Text(n.labelZh)),
                ],
                selected: {_nature},
                onSelectionChanged: (s) => setState(() => _nature = s.first),
              ),
              const SizedBox(height: AppSpacing.m),
            ],
            // 结果：仅全部输入合法时给出，非法只显示原因。
            SectionTitle(title: '计算结果'),
            const SizedBox(height: AppSpacing.s),
            if (result != null)
              Text(
                '$result',
                style: AppTypography.tabularFigures(
                  textTheme.displaySmall ??
                      textTheme.headlineMedium ??
                      const TextStyle(),
                ),
              )
            else
              Text(
                '请补全上方标红的输入',
                style: textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: AppSpacing.m),
            Text(
              '公式：第三世代起等级制（整数逐级取整）；种族 HP 为 1 时恒为 1。'
              '不适用于传说 阿尔宙斯 / GO 等游戏。',
              style: textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
