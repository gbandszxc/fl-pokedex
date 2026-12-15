import 'package:flutter/material.dart';

import 'package:fl_pokedex/app/theme/tokens.dart';

/// 计算器共用的整型输入框：无符号整数校验，越界/非法不写入。
///
/// 输入为「选定值」语义：空串表示未填，结果仅在全部输入合法时给出。
class IntValueField extends StatelessWidget {
  const IntValueField({
    super.key,
    required this.controller,
    required this.label,
    required this.min,
    required this.max,
    this.helperText,
    this.errorText,
    this.onChanged,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final int min;
  final int max;

  final String? helperText;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return TextField(
      controller: controller,
      enabled: enabled,
      onChanged: onChanged,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText ?? '范围 $min–$max',
        errorText: errorText,
        border: const OutlineInputBorder(),
      ),
      style: AppTypography.tabularFigures(
          textTheme.bodyLarge ?? const TextStyle()),
    );
  }
}

/// 快捷取值 chip 行（如 Lv50 / Lv100、EV 0 / 252 / 4）。
class QuickValueChips extends StatelessWidget {
  const QuickValueChips({
    super.key,
    required this.values,
    required this.current,
    required this.onSelected,
  });

  final List<int> values;
  final int? current;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s,
      runSpacing: AppSpacing.s,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text('$v'),
            selected: v == current,
            onSelected: (_) => onSelected(v),
          ),
      ],
    );
  }
}
