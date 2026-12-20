part of 'launcher_plus.dart';

/// A real rail, fill, ticks and thumb. No settings IO in pointer previews.
class _PresetSlider extends StatefulWidget {
  const _PresetSlider({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
    required this.onPreview,
    required this.format,
    required this.majorLabels,
  });
  final String label;
  final Map<double, String> majorLabels;
  final double value;
  final List<double> values;
  final ValueChanged<double> onChanged;
  final ValueChanged<double?> onPreview;
  final String Function(double) format;
  @override
  State<_PresetSlider> createState() => _PresetSliderState();
}

class _PresetSliderState extends State<_PresetSlider> {
  int? _preview;
  bool _focus = false;
  bool _cancelled = false;
  final FocusNode _node = FocusNode();
  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  int? _origin;

  void _commit(int index) {
    final value = widget.values[index.clamp(0, widget.values.length - 1)];
    // widget.value already carries the live preview while dragging, so the
    // saved stop is the one captured when the drag began.
    final saved = _origin ?? nearestPreset(widget.values, widget.value);
    _origin = null;
    setState(() => _preview = null);
    // Same stop as the saved value (a drag back to its origin, Home at the
    // start): drop the preview and write nothing.
    if (saved == nearestPreset(widget.values, value)) {
      widget.onPreview(null);
      return;
    }
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final max = widget.values.length - 1;
    final index = _preview ?? nearestPreset(widget.values, widget.value);
    final value = _preview == null ? widget.value : widget.values[index];
    final color = controlAccent(context);
    final foreground = context.shellColors.textPrimary;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      slider: true,
      label: '${widget.label}. ${widget.majorLabels.values.join(', ')}',
      value: '${widget.format(value)}, ${index + 1} of ${max + 1}',
      increasedValue: widget.format(widget.values[(index + 1).clamp(0, max)]),
      decreasedValue: widget.format(widget.values[(index - 1).clamp(0, max)]),
      onIncrease: () => _commit(index + 1),
      onDecrease: () => _commit(index - 1),
      child: Focus(
        focusNode: _node,
        onFocusChange: (value) => setState(() => _focus = value),
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          final delta = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowRight => rtl ? -1 : 1,
            LogicalKeyboardKey.arrowLeft => rtl ? 1 : -1,
            LogicalKeyboardKey.arrowUp => 1,
            LogicalKeyboardKey.arrowDown => -1,
            LogicalKeyboardKey.pageUp => 5,
            LogicalKeyboardKey.pageDown => -5,
            _ => 0,
          };
          if (event.logicalKey == LogicalKeyboardKey.home) {
            _commit(0);
          } else if (event.logicalKey == LogicalKeyboardKey.end) {
            _commit(max);
          } else if (delta != 0) {
            _commit(index + delta);
          } else {
            return KeyEventResult.ignored;
          }
          return KeyEventResult.handled;
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              width: 2,
              color: color.withValues(alpha: _focus ? 1 : 0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.format(value),
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 13),
              ),
              LayoutBuilder(
                builder: (context, box) {
                  int at(double x) {
                    final t = ((x - 20) / math.max(1, box.maxWidth - 40)).clamp(
                      0,
                      1,
                    );
                    return ((rtl ? 1 - t : t) * max).round();
                  }

                  void preview(double x) {
                    final next = at(x);
                    _origin ??= nearestPreset(widget.values, widget.value);
                    _node.requestFocus();
                    setState(() => _preview = next);
                    widget.onPreview(widget.values[next]);
                  }

                  return Listener(
                    onPointerDown: (_) => _cancelled = false,
                    onPointerCancel: (_) {
                      _cancelled = true;
                      _origin = null;
                      setState(() => _preview = null);
                      widget.onPreview(null);
                    },
                    child: GestureDetector(
                      key: ValueKey('preset-${widget.label}'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (d) => preview(d.localPosition.dx),
                      onHorizontalDragUpdate: (d) =>
                          preview(d.localPosition.dx),
                      onHorizontalDragEnd: (_) {
                        if (!_cancelled) _commit(_preview ?? index);
                      },
                      onHorizontalDragCancel: () {
                        _origin = null;
                        setState(() => _preview = null);
                        widget.onPreview(null);
                      },
                      onTapUp: (d) {
                        _node.requestFocus();
                        _commit(at(d.localPosition.dx));
                      },
                      child: CustomPaint(
                        painter: _SliderRail(
                          fraction: (rtl ? max - index : index) / max,
                          count: max + 1,
                          active: color,
                          track: foreground,
                        ),
                        child: const SizedBox(
                          height: 40,
                          width: double.infinity,
                        ),
                      ),
                    ),
                  );
                },
              ),
              LayoutBuilder(
                builder: (context, box) {
                  final entries = widget.majorLabels.entries.toList();
                  final shown = box.maxWidth < entries.length * 90
                      ? [entries.first, entries.last]
                      : entries;
                  return SizedBox(
                    height: 40,
                    child: Stack(
                      children: [
                        for (final entry in shown)
                          Align(
                            alignment: Alignment(
                              (nearestPreset(widget.values, entry.key) /
                                          max *
                                          2 -
                                      1) *
                                  (rtl ? -1 : 1),
                              0,
                            ),
                            child: Text(
                              entry.value,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SliderRail extends CustomPainter {
  const _SliderRail({
    required this.fraction,
    required this.count,
    required this.active,
    required this.track,
  });
  final double fraction;
  final int count;
  final Color active, track;
  @override
  void paint(Canvas canvas, Size size) {
    final left = const Offset(20, 20), right = Offset(size.width - 20, 20);
    final thumb = Offset.lerp(left, right, fraction)!;
    canvas.drawLine(
      left,
      right,
      Paint()
        ..color = track
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      left,
      thumb,
      Paint()
        ..color = active
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < count; i++) {
      final x = 20 + (size.width - 40) * i / (count - 1);
      canvas.drawLine(
        Offset(x, 26),
        Offset(x, 30),
        Paint()
          ..color = track
          ..strokeWidth = 2,
      );
    }
    canvas.drawCircle(thumb, 9, Paint()..color = contextFreeSurface(track));
    canvas.drawCircle(thumb, 8, Paint()..color = active);
  }

  // Opaque token, no literal black/white.
  Color contextFreeSurface(Color token) => token;
  @override
  bool shouldRepaint(_SliderRail old) =>
      fraction != old.fraction ||
      count != old.count ||
      active != old.active ||
      track != old.track;
}

/// Use the chosen accent only when it is discernible against the surface.
Color controlAccent(BuildContext context) {
  final colors = context.shellColors;
  final accent = ShellTheme.of(context).accentPalette.primary;
  final surface = colors.surfaceContainer.withValues(alpha: 1);
  return contrastRatio(accent, surface) >= 3 ? accent : colors.textPrimary;
}

double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}
