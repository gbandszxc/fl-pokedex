import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/tokens.dart';
import '../../shared/responsive/breakpoints.dart';
import 'spinda_artwork.dart';
import 'spinda_pattern.dart';

/// 宽屏在立绘四角编辑，窄屏共用一对数值框，拖动时跟随选中的斑点。
class SpindaCoordinates extends StatefulWidget {
  const SpindaCoordinates({
    super.key,
    required this.asset,
    required this.pattern,
    required this.availableHeight,
    required this.onChanged,
  });

  final String asset;
  final SpindaPattern pattern;
  final double availableHeight;
  final ValueChanged<SpindaPattern> onChanged;

  @override
  State<SpindaCoordinates> createState() => _SpindaCoordinatesState();
}

class _SpindaCoordinatesState extends State<SpindaCoordinates> {
  SpindaSpot _selected = SpindaSpot.leftEar;

  void _move(SpindaSpot spot, math.Point<int> point) {
    if (_selected != spot) setState(() => _selected = spot);
    if (point != widget.pattern.position(spot)) {
      widget.onChanged(widget.pattern.move(spot, point));
    }
  }

  Widget _controls(SpindaSpot spot, {bool horizontal = false}) {
    final point = widget.pattern.position(spot);
    final x = _CoordinateField(
      key: ValueKey('${spot.name}-x'),
      label: spot.label,
      axis: 'X',
      value: point.x,
      onChanged: (value) => _move(spot, math.Point(value, point.y)),
    );
    final y = _CoordinateField(
      key: ValueKey('${spot.name}-y'),
      label: spot.label,
      axis: 'Y',
      value: point.y,
      onChanged: (value) => _move(spot, math.Point(point.x, value)),
    );
    if (horizontal) {
      return Row(children: [
        Expanded(child: x),
        const SizedBox(width: AppSpacing.s),
        Expanded(child: y),
      ]);
    }
    return Column(
      children: [
        Text(spot.label, style: Theme.of(context).textTheme.titleSmall),
        x,
        y,
      ],
    );
  }

  Widget _side(SpindaSpot ear, SpindaSpot cheek) {
    return SizedBox(
      width: 152,
      child: Column(
        children: [
          _controls(ear),
          const SizedBox(height: AppSpacing.xl),
          _controls(cheek),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final compact = windowSizeFor(constraints.maxWidth) == WindowSize.compact;
      final preview = DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: SizedBox(
          height: compact ? math.min(248, widget.availableHeight * 0.30) : 304,
          child: SpindaArtwork(
            asset: widget.asset,
            pattern: widget.pattern,
            onMove: _move,
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact) ...[
            preview,
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<SpindaSpot>(
              expandedInsets: EdgeInsets.zero,
              showSelectedIcon: false,
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              segments: [
                for (final spot in SpindaSpot.values)
                  ButtonSegment(value: spot, label: Text(spot.label)),
              ],
              selected: {_selected},
              onSelectionChanged: (selection) =>
                  setState(() => _selected = selection.single),
            ),
            _controls(_selected, horizontal: true),
          ] else
            Row(
              children: [
                _side(SpindaSpot.leftEar, SpindaSpot.leftCheek),
                const SizedBox(width: AppSpacing.l),
                Expanded(child: preview),
                const SizedBox(width: AppSpacing.l),
                _side(SpindaSpot.rightEar, SpindaSpot.rightCheek),
              ],
            ),
          const SizedBox(height: AppSpacing.s),
          Text(
            '可拖动斑点 · X 向右，Y 向上（0–${SpindaPattern.maxCoordinate}）',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    });
  }
}

class _CoordinateField extends StatefulWidget {
  const _CoordinateField({
    super.key,
    required this.label,
    required this.axis,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String axis;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_CoordinateField> createState() => _CoordinateFieldState();
}

class _CoordinateFieldState extends State<_CoordinateField> {
  late final _controller = TextEditingController(text: widget.value.toString());

  void _syncText() {
    final text = widget.value.toString();
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void didUpdateWidget(_CoordinateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _syncText();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _edit(String text) {
    if (text.isEmpty) return;
    final value = (int.tryParse(text) ?? SpindaPattern.maxCoordinate)
        .clamp(0, SpindaPattern.maxCoordinate);
    if (text != value.toString()) _controller.text = value.toString();
    widget.onChanged(value);
  }

  void _step(int delta) {
    final next = widget.value + delta;
    if (next >= 0 && next <= SpindaPattern.maxCoordinate) {
      widget.onChanged(next);
    }
  }

  Widget _stepButton(int delta) {
    final increase = delta > 0;
    final limit = increase ? SpindaPattern.maxCoordinate : 0;
    final action = increase ? '增大' : '减小';
    return Expanded(
      child: IconButton(
        tooltip: '$action${widget.label} ${widget.axis}',
        padding: EdgeInsets.zero,
        icon: Icon(increase ? Icons.add : Icons.remove, size: 18),
        onPressed: widget.value == limit ? null : () => _step(delta),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = '${widget.label} ${widget.axis}';
    return Row(
      children: [
        Text(widget.axis, style: theme.textTheme.labelLarge),
        const SizedBox(width: AppSpacing.xs),
        _stepButton(-1),
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _step(-1),
            },
            child: Focus(
              canRequestFocus: false,
              onFocusChange: (focused) {
                if (!focused) _syncText();
              },
              child: Semantics(
                label: label,
                child: TextField(
                  controller: _controller,
                  selectAllOnFocus: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style:
                      AppTypography.tabularFigures(theme.textTheme.titleSmall!),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(vertical: AppSpacing.s),
                  ),
                  onChanged: _edit,
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                ),
              ),
            ),
          ),
        ),
        _stepButton(1),
      ],
    );
  }
}
