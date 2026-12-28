import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import 'providers.dart';
import 'spinda_coordinates.dart';
import 'spinda_pattern.dart';

class SpindaGeneratorButton extends ConsumerWidget {
  const SpindaGeneratorButton({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(spindaPatternProvider);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s),
      child: Wrap(
        spacing: AppSpacing.s,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.bubble_chart_outlined),
            label: const Text('斑纹生成器'),
            onPressed: () async {
              final result = await showDialog<SpindaPattern>(
                context: context,
                builder: (context) => _SpindaDialog(
                  asset: asset,
                  initial: selected,
                ),
              );
              if (context.mounted && result != null) {
                ref.read(spindaPatternProvider.notifier).state = result;
              }
            },
          ),
          if (selected != null)
            TextButton(
              onPressed: () =>
                  ref.read(spindaPatternProvider.notifier).state = null,
              child: const Text('恢复原画'),
            ),
        ],
      ),
    );
  }
}

class _SpindaDialog extends StatefulWidget {
  const _SpindaDialog({required this.asset, this.initial});

  final String asset;
  final SpindaPattern? initial;

  @override
  State<_SpindaDialog> createState() => _SpindaDialogState();
}

class _SpindaDialogState extends State<_SpindaDialog> {
  late SpindaPattern _pattern =
      widget.initial ?? SpindaPattern(SpindaPattern.randomValue());
  late final _controller = TextEditingController(text: _pattern.code);
  late final _codeFocus = FocusNode()..addListener(_normalizeCode);
  bool _invalid = false;
  String? _copyMessage;

  @override
  void dispose() {
    _codeFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _normalizeCode() {
    if (!_codeFocus.hasFocus &&
        !_invalid &&
        _controller.text != _pattern.code) {
      _controller.text = _pattern.code;
    }
  }

  void _edit(String input) {
    final pattern = SpindaPattern.parse(input, shiny: _pattern.shiny);
    setState(() {
      _invalid = pattern == null;
      _copyMessage = null;
      // 编辑到一半时保留最近一次有效的预览。
      if (pattern != null) _pattern = pattern;
    });
  }

  void _randomize() {
    FocusScope.of(context).unfocus();
    _update(SpindaPattern(SpindaPattern.randomValue(), shiny: _pattern.shiny));
  }

  void _update(SpindaPattern pattern) {
    setState(() {
      _pattern = pattern;
      _controller.text = _pattern.code;
      _invalid = false;
      _copyMessage = null;
    });
  }

  Future<void> _copy() async {
    _codeFocus.unfocus();
    final code = _pattern.code;
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: code));
      message = '已复制 $code';
    } on PlatformException {
      message = '复制失败，请手动复制斑纹值';
    }
    if (mounted && !_invalid && _pattern.code == code) {
      setState(() => _copyMessage = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Dialog 会移除子树的键盘 inset，在外层计算剩余高度。
    final availableHeight = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    const actionPadding = EdgeInsets.symmetric(horizontal: AppSpacing.s);
    const actionSize = Size(0, kMinInteractiveDimension);
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.l),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('斑纹生成器', style: theme.textTheme.titleMedium)),
                  FilterChip(
                    showCheckmark: false,
                    avatar: Icon(
                      Icons.auto_awesome_outlined,
                      color: _pattern.shiny ? colors.onPrimary : colors.primary,
                      size: 18,
                    ),
                    label: Text(
                      '异色',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: _pattern.shiny
                            ? colors.onPrimary
                            : colors.onSurface,
                      ),
                    ),
                    selected: _pattern.shiny,
                    onSelected: (value) =>
                        setState(() => _pattern = _pattern.withShiny(value)),
                  ),
                  const SizedBox(width: AppSpacing.s),
                  const CloseButton(),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              SpindaCoordinates(
                asset: widget.asset,
                pattern: _pattern,
                availableHeight: availableHeight,
                onChanged: _update,
              ),
              const SizedBox(height: AppSpacing.l),
              TextField(
                key: const ValueKey('spinda-code'),
                controller: _controller,
                focusNode: _codeFocus,
                style: AppTypography.tabularFigures(
                  theme.textTheme.titleMedium!,
                ),
                autocorrect: false,
                enableSuggestions: false,
                selectAllOnFocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onChanged: _edit,
                onTapOutside: (_) => _codeFocus.unfocus(),
                decoration: InputDecoration(
                  labelText: '斑纹值（十六进制）',
                  errorText: _invalid ? '请输入 1 至 8 位十六进制数（0–9、A–F）' : null,
                  errorMaxLines: 2,
                  helperText: _copyMessage ?? '从右往左，每两位控制一个斑点',
                  helperMaxLines: 2,
                  suffixIcon: IconButton(
                    tooltip: '复制斑纹值',
                    onPressed: _invalid ? null : _copy,
                    icon: const Icon(Icons.copy_outlined),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.l),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: actionPadding,
                        minimumSize: actionSize,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                      ),
                      onPressed: _randomize,
                      icon: const Icon(Icons.casino_outlined),
                      label: const Text('随机生成'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: actionPadding,
                        minimumSize: actionSize,
                        disabledBackgroundColor: colors.outlineVariant,
                        disabledForegroundColor: colors.onSurfaceVariant,
                      ),
                      onPressed: _invalid
                          ? null
                          : () => Navigator.pop(context, _pattern),
                      child: const Text('应用斑纹'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
