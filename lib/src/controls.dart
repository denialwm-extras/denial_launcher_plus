part of 'launcher_plus.dart';

final List<TextInputFormatter> _noControlCharacters =
    List<TextInputFormatter>.unmodifiable(<TextInputFormatter>[
      // Raw shortcuts and text input are separate channels. Deny control
      // characters in case an input method commits one.
      FilteringTextInputFormatter.deny(RegExp(r'[\u0000-\u001F\u007F]')),
    ]);

/// The search bar both layouts share. The grid shows a search icon and a
/// clear button; Rofi shows the prompt symbol and the match count.
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.rofi,
    required this.prompt,
    required this.count,
    required this.onClear,
    required this.onSubmit,
    required this.onGear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool rofi;
  final String prompt;
  final String? count;
  final VoidCallback onClear;
  final VoidCallback onSubmit;
  final VoidCallback onGear;

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final launcher = scope.launcher;
    final theme = ShellTheme.of(context);
    final colors = context.shellColors;
    final accent = theme.accentPalette;
    final hasQuery = controller.text.isNotEmpty;
    final count = this.count;
    return Semantics(
      textField: true,
      label: launcher.strings.searchApplications,
      child: Container(
        height: rofi ? 40 : 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: theme.cardColor(colors.surfaceContainerHigh),
          borderRadius: context.shellTheme.borderRadius(
            rofi ? 10 : ShellRadii.chip,
          ),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          children: [
            if (!rofi)
              Icon(Icons.search_rounded, size: 20, color: colors.textPrimary)
            else if (prompt.isNotEmpty)
              Text(
                prompt,
                style: TextStyle(
                  color: accent.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (!rofi || prompt.isNotEmpty) const SizedBox(width: 10),
            Expanded(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  if (!hasQuery)
                    IgnorePointer(
                      child: Text(
                        launcher.strings.searchApplications,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  KeyboardOnTap(
                    focusNode: focusNode,
                    child: EditableText(
                      key: LauncherPlusKeys.searchField,
                      controller: controller,
                      focusNode: focusNode,
                      mouseCursor: launcher.textCursor,
                      autofocus: true,
                      maxLines: 1,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.search,
                      onEditingComplete: () {},
                      onSubmitted: (_) => onSubmit(),
                      style: context.shellTheme.text.base,
                      cursorColor: accent.primary,
                      backgroundCursorColor: colors.textPrimary,
                      selectionColor: accent.selection,
                      inputFormatters: _noControlCharacters,
                    ),
                  ),
                ],
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Text(
                count,
                key: LauncherPlusKeys.matchCount,
                style: TextStyle(color: colors.textPrimary, fontSize: 12),
              ),
            ],
            if (hasQuery && !rofi) ...[
              const SizedBox(width: 4),
              _IconButton(
                icon: Icons.close_rounded,
                label: launcher.strings.clearSearch,
                onPressed: onClear,
                focusable: false,
              ),
            ],
            const SizedBox(width: 4),
            Opacity(
              opacity: 1,
              child: _IconButton(
                key: LauncherPlusKeys.gear,
                icon: Icons.settings_rounded,
                label: scope.strings.openSettings,
                onPressed: onGear,
                focusable: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rebuilds a hovered tile or row when a scroll starts or settles, so its
/// hover effect pauses during the scroll. Tiles that are not hovered do not
/// rebuild.
mixin _PausedWhileScrolling<T extends StatefulWidget> on State<T> {
  ValueListenable<bool>? _scrolling;

  /// Whether a scroll is in progress (or settled less than 150 ms ago).
  bool get scrolling => _scrolling?.value ?? false;

  /// Whether this widget shows something that the scroll pauses.
  bool get pausedByScroll;

  void _scrollChanged() {
    if (!mounted || !pausedByScroll) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void watchScrolling(ValueListenable<bool> next) {
    if (identical(next, _scrolling)) return;
    _scrolling?.removeListener(_scrollChanged);
    _scrolling = next..addListener(_scrollChanged);
  }

  @override
  void dispose() {
    _scrolling?.removeListener(_scrollChanged);
    super.dispose();
  }
}

/// Something the user can click, focus with Tab and press with Enter or
/// Space. It draws a soft highlight on hover and a ring on focus.
class _Pressable extends StatefulWidget {
  const _Pressable({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.selected = false,
    this.focusable = true,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.radius = 8,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final bool selected;
  final bool focusable;
  final FocusNode? focusNode;
  final EdgeInsets padding;
  final double radius;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final launcher = scope.launcher;
    final accent = ShellTheme.of(context).accentPalette;
    final colors = context.shellColors;
    final enabled = widget.onPressed != null;
    final Color background;
    if (_pressed && enabled) {
      background = accent.primary.withValues(alpha: .20);
    } else if (widget.selected) {
      // One selected fill everywhere: accent at 16%.
      background = accent.primary.withValues(alpha: selectedFill);
    } else if (_hovered && enabled) {
      background = colors.textPrimary.withValues(alpha: hoverFill);
    } else {
      background = colors.textPrimary.withValues(alpha: 0);
    }
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: true,
      child: ExcludeFocus(
        excluding: !widget.focusable,
        child: FocusableActionDetector(
          enabled: enabled,
          focusNode: widget.focusNode,
          descendantsAreFocusable: false,
          descendantsAreTraversable: false,
          mouseCursor: enabled ? launcher.linkCursor : MouseCursor.defer,
          onShowHoverHighlight: (value) => setState(() => _hovered = value),
          onShowFocusHighlight: (value) => setState(() => _focused = value),
          onFocusChange: (focused) {
            if (!focused ||
                context.findAncestorWidgetOfExactType<_ConfigCard>() == null) {
              return;
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final render = context.findRenderObject();
              render?.showOnScreen();
            });
          },
          shortcuts:
              context.findAncestorWidgetOfExactType<_ConfigCard>() != null
              ? const <ShortcutActivator, Intent>{
                  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
                }
              : null,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onPressed?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: Opacity(
              opacity: 1,
              child: AnimatedContainer(
                duration: scope.motion.hover,
                curve: Motion.standard,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: widget.padding,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border.all(
                    width: 2,
                    // The ring means keyboard focus only; selection is
                    // the fill.
                    color: _focused
                        ? controlAccent(context)
                        : accent.primary.withValues(alpha: 0),
                  ),
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    color: enabled ? colors.textPrimary : colors.textSecondary,
                  ),
                  child: IconTheme(
                    data: IconThemeData(
                      color: enabled
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.focusable = true,
    this.focusNode,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool focusable;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _Pressable(
    label: label,
    onPressed: onPressed,
    focusable: focusable,
    focusNode: focusNode,
    padding: EdgeInsets.zero,
    radius: 14,
    child: SizedBox.square(
      dimension: 40,
      child: Icon(icon, size: 18, color: context.shellColors.textPrimary),
    ),
  );
}

/// A row of choices; the chosen one is highlighted.
class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final String label;

  /// Value to what the user sees.
  final Map<String, String> choices;
  final String value;

  /// Null shows the row disabled: the value is set elsewhere.
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final MapEntry(key: choice, value: text) in choices.entries)
          _Pressable(
            key: ValueKey<String>('choice-$label-$choice'),
            label: '$label: $text',
            selected: choice == value,
            onPressed: onChanged == null
                ? null
                : choice == value
                ? () {}
                : () => onChanged!(choice),
            child: Text(
              localText(context, text),
              style: const TextStyle(fontSize: 13),
            ),
          ),
      ],
    );
  }
}

/// An app's icon from the host, at [size].
class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.id, required this.size});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: _LauncherScope.of(context).launcher.buildIcon(context, id),
  );
}

/// Selection look shared by tiles and rows: the accent at 14% and a 1 px
/// ring. [glow] adds a soft accent shadow for the Glow hover effect.
/// The selected fill (accent) and the hover wash (text color), the same in
/// every list, strip and menu.
const double selectedFill = .16;
const double hoverFill = .08;

BoxDecoration _selectionDecoration(
  BuildContext context, {
  required bool selected,
  required bool hovered,
  required double radius,
  bool glow = false,
}) {
  final accent = ShellTheme.of(context).accentPalette;
  final Color color;
  if (selected) {
    color = accent.primary.withValues(alpha: selectedFill);
  } else if (hovered) {
    // Hover is a neutral wash, so it never reads as a second selection.
    color = context.shellColors.textPrimary.withValues(alpha: hoverFill);
  } else {
    color = accent.primary.withValues(alpha: 0);
  }
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: selected ? accent.primary : accent.primary.withValues(alpha: 0),
    ),
    boxShadow: [
      BoxShadow(
        color: accent.primary.withValues(alpha: glow ? 0.35 : 0),
        blurRadius: 14,
      ),
    ],
  );
}

class _ChoiceControl extends StatefulWidget {
  const _ChoiceControl({
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
  });
  final String label, value;
  final Map<String, String> choices;
  final ValueChanged<String> onChanged;
  @override
  State<_ChoiceControl> createState() => _ChoiceControlState();
}

class _ChoiceControlState extends State<_ChoiceControl> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) {
    if (widget.choices.length <= 4) {
      return _Segmented(
        label: widget.label,
        choices: widget.choices,
        value: widget.value,
        onChanged: widget.onChanged,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Pressable(
          key: ValueKey('choice-menu-${widget.label}'),
          label: widget.label,
          onPressed: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  localText(
                    context,
                    widget.choices[widget.value] ?? widget.value,
                  ),
                ),
              ),
              Icon(
                _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 18,
              ),
            ],
          ),
        ),
        if (_expanded)
          for (final entry in widget.choices.entries)
            _Pressable(
              key: ValueKey('choice-${widget.label}-${entry.key}'),
              label: '${widget.label}: ${entry.value}',
              selected: widget.value == entry.key,
              onPressed: () {
                setState(() => _expanded = false);
                widget.onChanged(entry.key);
              },
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: entry.key == widget.value
                        ? const Icon(Icons.check_rounded, size: 18)
                        : null,
                  ),
                  Expanded(child: Text(localText(context, entry.value))),
                ],
              ),
            ),
      ],
    );
  }
}
