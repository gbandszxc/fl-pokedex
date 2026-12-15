import 'package:flutter/material.dart';

import 'package:fl_pokedex/app/theme/tokens.dart';
import 'package:fl_pokedex/shared/widgets/widgets.dart';

import 'stat_inputs.dart';
import 'stat_math.dart';

/// 个体值反推：由已知努力值、实际能力值与其余输入，穷举 IV 0–31。
///
/// 解可能不唯一（低等级时区间可行），全部列出；无解明确提示。
class IvCalculatorPage extends StatefulWidget {
  const IvCalculatorPage({super.key});

  @override
  State<IvCalculatorPage> createState() => _IvCalculatorPageState();
}

class _IvCalculatorPageState extends State<IvCalculatorPage> {
  StatKind _kind = StatKind.other;

  final _base = TextEditingController(text: '100');
  final _level = TextEditingController(text: '50');
  final _ev = TextEditingController(text: '0');
  final _actual = TextEditingController();

  NatureModifier _nature = NatureModifier.neutral;

  @override
  void dispose() {
    _base.dispose();
    _level.dispose();
    _ev.dispose();
    _actual.dispose();
    super.dispose();
  }

  ({int? value, String? error}) _parse(
    TextEditingController controller,
    int min,
    int max,
  ) {
    final raw = controller.text.trim();
    if (raw.isEmpty) return (value: null, error: '请填写');
    final v = int.tryParse(raw);
    if (v == null || v < min || v > max) {
      return (value: null, error: '应在 $min–$max 之间');
    }
    return (value: v, error: null);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final pad = AppPagePadding.compact;

    final base = _parse(_base, 1, 255);
    final level = _parse(_level, 1, 100);
    final ev = _parse(_ev, 0, 252);
    final actual = _parse(_actual, 1, 999);

    final List<int>? solutions;
    if (base.value == null ||
        level.value == null ||
        ev.value == null ||
        actual.value == null) {
      solutions = null;
    } else {
      solutions = solveIvs(
        kind: _kind,
        base: base.value!,
        level: level.value!,
        ev: ev.value!,
        actualStat: actual.value!,
        nature: _nature,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('个体值反推')),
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
              current: level.value,
              onSelected: (v) => setState(() => _level.text = '$v'),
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
            IntValueField(
              controller: _actual,
              onChanged: (_) => setState(() {}),
              label: '实际能力值',
              min: 1,
              max: 999,
              errorText: actual.error,
              helperText: '游戏内面板显示的数值',
            ),
            const SizedBox(height: AppSpacing.m),
            SectionTitle(title: '反推结果'),
            const SizedBox(height: AppSpacing.s),
            if (solutions == null)
              Text(
                '请补全上方标红的输入',
                style: textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              )
            else if (solutions.isEmpty)
              Text(
                '无解：该组合下没有个体值能得出此实际值，请核对输入。',
                style: textTheme.bodyMedium?.copyWith(color: scheme.error),
              )
            else
              Text(
                solutions.length == 1
                    ? '个体值 IV = ${solutions.first}（唯一解）'
                    : '可能的个体值（${solutions.length} 个）：'
                        '${solutions.first}–${solutions.last}',
                style: AppTypography.tabularFigures(
                    textTheme.titleLarge ?? const TextStyle()),
              ),
            const SizedBox(height: AppSpacing.m),
            Text(
              '个体值为 0–31 的选定值；低等级时可能为区间多解，结果显示可行范围。'
              '公式为第三世代起等级制，不适用于传说 阿尔宙斯 / GO 等游戏。',
              style:
                  textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
