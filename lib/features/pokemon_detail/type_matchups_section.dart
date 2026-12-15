import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';
import '../../domain/models/type_matchups.dart';
import '../../shared/widgets/widgets.dart';

final _multiplierLabels = <double, String>{
  4: '4×',
  2: '2×',
  1: '1×',
  0.5: '½×',
  0.25: '¼×',
  0: '0×',
};

class TypeMatchupsSection extends StatelessWidget {
  const TypeMatchupsSection({
    super.key,
    required this.types,
    this.showTitle = false,
  });

  final List<String> types;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasTypes = types.isNotEmpty && types.every(hasStandardTypeMatchups);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle) ...[
          const SectionTitle(title: '属性克制'),
          const SizedBox(height: AppSpacing.m),
        ],
        if (!hasTypes)
          const Text('暂无可用的属性克制数据')
        else ...[
          Text('受到攻击', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          _MultiplierGroups(groups: incomingTypeMatchups(types)),
          const SizedBox(height: AppSpacing.xl),
          Text('使用本系属性攻击', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text('以单属性为目标，仅计算属性倍率，不含特性、招式例外或本系加成。', style: textTheme.bodySmall),
          for (final type in types) ...[
            const SizedBox(height: AppSpacing.m),
            TypeBadge(type: type),
            const SizedBox(height: AppSpacing.s),
            _MultiplierGroups(groups: outgoingTypeMatchups(type)),
          ],
        ],
      ],
    );
  }
}

class _MultiplierGroups extends StatelessWidget {
  const _MultiplierGroups({required this.groups});

  final Map<double, List<String>> groups;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in _multiplierLabels.entries)
          if (groups[entry.key] case final types?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.m),
                    child: Text(entry.value, style: textTheme.labelLarge),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final type in types)
                          TypeBadge(type: type, size: TypeBadgeSize.sm),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
