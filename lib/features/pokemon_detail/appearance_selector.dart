import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../domain/models/form_summary.dart';
import 'providers.dart';

/// 少量外观直接切换，长列表收为单个入口，保留立绘的展示空间。
class AppearanceSelector extends ConsumerWidget {
  const AppearanceSelector({super.key, required this.form});

  final FormSummary form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = selectedAppearanceProvider(form);
    final selected = ref.watch(provider);
    if (selected == null) return const SizedBox.shrink();
    final choices = form.appearances;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (choices.length <= 3)
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: [
                for (final choice in choices)
                  FormChoiceChip(
                    label: choice.nameZh,
                    artworkAsset: choice.artworkAsset,
                    selected: choice == selected,
                    onTap: () => ref.read(provider.notifier).state = choice,
                  ),
              ],
            )
          else
            FormChoiceChip(
              label: selected.nameZh,
              artworkAsset: selected.artworkAsset,
              count: choices.length,
              onTap: () async {
                final result = await showModalBottomSheet<FormAppearance>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  builder: (context) => _AppearanceSheet(
                    choices: choices,
                    selected: selected,
                  ),
                );
                if (context.mounted && result != null) {
                  ref.read(provider.notifier).state = result;
                }
              },
            ),
          if (selected.noteZh case final note?) ...[
            const SizedBox(height: AppSpacing.s),
            Semantics(
              liveRegion: true,
              child: Text(note, style: theme.textTheme.bodySmall),
            ),
          ],
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.asset, this.size);

  final String? asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = asset;
    final placeholder = Icon(
      Icons.image_not_supported_outlined,
      size: size,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    if (path == null || path.isEmpty) return placeholder;
    return Image.asset(
      path,
      width: size,
      height: size,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// 形态与外观共用的图文按钮。网格入口显示数量，直接选择的按钮显示选中态。
class FormChoiceChip extends StatelessWidget {
  const FormChoiceChip({
    super.key,
    required this.label,
    required this.artworkAsset,
    required this.onTap,
    this.selected,
    this.count,
  }) : assert((selected == null) != (count == null));

  final String label;
  final String? artworkAsset;
  final VoidCallback onTap;
  final bool? selected;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = selected == true;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: active ? colors.primaryContainer : colors.surface,
        shape: StadiumBorder(
          side: BorderSide(
              color: active ? colors.primary : colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints:
                const BoxConstraints(minHeight: kMinInteractiveDimension),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m, vertical: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Thumbnail(artworkAsset, AppSpacing.xxl),
                const SizedBox(width: AppSpacing.s),
                Flexible(
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color:
                          active ? colors.onPrimaryContainer : colors.onSurface,
                    ),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: AppSpacing.s),
                  Text('$count 种外观', style: theme.textTheme.bodySmall),
                  const Icon(Icons.expand_more),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearanceSheet extends StatefulWidget {
  const _AppearanceSheet({required this.choices, required this.selected});

  final List<FormAppearance> choices;
  final FormAppearance selected;

  @override
  State<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends State<_AppearanceSheet> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selectedKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 未知图腾等单字符用紧凑网格，普通名称留足中文标签宽度。
    final compact = widget.choices.every((a) => a.nameZh.length == 1);
    final spacing = compact ? AppSpacing.xs : AppSpacing.s;
    final size = compact ? AppSpacing.xxl : AppSpacing.xxl * 2;
    final minWidth =
        compact ? kMinInteractiveDimension : kMinInteractiveDimension * 2;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('选择外观', style: theme.textTheme.titleMedium),
                  const SizedBox(width: AppSpacing.s),
                  Text('${widget.choices.length} 种',
                      style: theme.textTheme.bodySmall),
                  const Spacer(),
                  const CloseButton(),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              Flexible(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth + spacing;
                    final columns = (width / (minWidth + spacing))
                        .floor()
                        .clamp(1, compact ? 7 : 5);
                    return SingleChildScrollView(
                      child: Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final item in widget.choices)
                            SizedBox(
                              key:
                                  item == widget.selected ? _selectedKey : null,
                              width: width / columns - spacing,
                              child: _tile(item, size, theme),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(FormAppearance item, double size, ThemeData theme) {
    final selected = item == widget.selected;
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primaryContainer : colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: selected ? BorderSide(color: colors.primary) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, item),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Thumbnail(item.artworkAsset, size),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.nameZh.replaceAll(' · ', '\n'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color:
                        selected ? colors.onPrimaryContainer : colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
