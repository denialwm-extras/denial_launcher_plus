part of 'launcher_plus.dart';

/// "All" is not a stored tab; this is its ID in the launcher's state.
const String allTabId = 'all';

/// A tab name being typed: a new tab, a rename, or a new tab for an app
/// ("Add to new tab…").
final class _TabEditing {
  _TabEditing({
    this.renameId,
    this.addApp,
    this.floating = false,
    this.position = Offset.zero,
    String text = '',
  }) : controller = TextEditingController(text: text)
         ..selection = TextSelection(baseOffset: 0, extentOffset: text.length),
       focus = FocusNode(debugLabel: 'tab-name');

  /// The tab being renamed; null for a new tab.
  final String? renameId;

  /// The app the new tab starts with.
  final String? addApp;

  /// Shown over the panel at [position] (from an app's menu) rather than
  /// inside the strip.
  final bool floating;
  final Offset position;
  final TextEditingController controller;
  final FocusNode focus;
  TabNameProblem? problem;

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// A short message at the bottom of the grid, with an optional Undo.
final class _Notice {
  const _Notice({required this.text, this.onUndo, this.actionLabel = 'Undo'});

  final String text;
  final VoidCallback? onUndo;
  final String actionLabel;
}

/// The person's tabs above the grid: All, each tab, then `+`.
///
/// Each tab is 32 px tall inside a 40 px hit target, 12 px padding, 4 px
/// apart. Selected is the accent fill at 16% with no border; the 2 px ring
/// shows keyboard focus only.
class _TabStrip extends StatefulWidget {
  const _TabStrip({
    super.key,
    required this.tabs,
    required this.selected,
    required this.editing,
    required this.onSelect,
    required this.onTabMenu,
    required this.onStripMenu,
    required this.onNewTab,
    required this.onRename,
    required this.onMove,
    required this.onSubmitName,
    required this.onCancelName,
  });

  static const double extent = 40;

  final List<LauncherTab> tabs;
  final String selected;
  final _TabEditing? editing;
  final ValueChanged<String> onSelect;
  final void Function(String id, Offset global) onTabMenu;
  final ValueChanged<Offset> onStripMenu;

  /// The `+` button; [Offset] is where it is, for its menu.
  final ValueChanged<Offset> onNewTab;
  final ValueChanged<String> onRename;

  /// A tab dragged [delta] places along the strip.
  final void Function(String id, int delta) onMove;
  final VoidCallback onSubmitName;
  final VoidCallback onCancelName;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _selectedKey = GlobalKey();
  bool _overflows = false;
  String? _revealed;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _afterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final overflows = _scroll.position.maxScrollExtent > 0;
      if (overflows != _overflows) setState(() => _overflows = overflows);
      if (_revealed != widget.selected) {
        _revealed = widget.selected;
        final selected = _selectedKey.currentContext;
        if (selected != null && overflows) {
          Scrollable.ensureVisible(selected, alignment: 0.5);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabStrings = TabStrings.of(context);
    final editing = widget.editing;
    final inline = editing != null && !editing.floating;
    _afterLayout();
    final chips = <Widget>[
      _TabChip(
        key: const ValueKey<String>('tab-chip-$allTabId'),
        label: tabStrings.all,
        selected: widget.selected == allTabId,
        onTap: () => widget.onSelect(allTabId),
        selectionKey: widget.selected == allTabId ? _selectedKey : null,
      ),
      for (final tab in widget.tabs)
        if (inline && editing.renameId == tab.id)
          _TabNameField(
            key: const ValueKey<String>('tab-name-field'),
            editing: editing,
            onSubmit: widget.onSubmitName,
            onCancel: widget.onCancelName,
          )
        else
          _TabChip(
            key: ValueKey<String>('tab-chip-${tab.id}'),
            label: tabStrings.nameOf(tab),
            selected: widget.selected == tab.id,
            selectionKey: widget.selected == tab.id ? _selectedKey : null,
            onTap: () => widget.onSelect(tab.id),
            onDoubleTap: () => widget.onRename(tab.id),
            onSecondary: (global) => widget.onTabMenu(tab.id, global),
            onShift: (delta) => widget.onMove(tab.id, delta),
          ),
      if (inline && editing.renameId == null)
        _TabNameField(
          key: const ValueKey<String>('tab-name-field'),
          editing: editing,
          onSubmit: widget.onSubmitName,
          onCancel: widget.onCancelName,
        ),
      Builder(
        builder: (context) => _TabChip(
          key: const ValueKey<String>('tab-new'),
          label: tabStrings.newTab,
          tooltip: tabStrings.newTab,
          width: 32,
          onTap: () {
            final box = context.findRenderObject();
            widget.onNewTab(
              box is RenderBox && box.hasSize
                  ? box.localToGlobal(box.size.bottomLeft(Offset.zero))
                  : Offset.zero,
            );
          },
          onSecondary: widget.onStripMenu,
          child: Icon(
            Icons.add_rounded,
            size: 18,
            color: context.shellColors.textPrimary,
          ),
        ),
      ),
    ];
    final row = LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: bounds.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < chips.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                chips[i],
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      label: tabStrings.tabStrip,
      child: GestureDetector(
        key: const ValueKey<String>('tab-strip'),
        behavior: HitTestBehavior.translucent,
        onSecondaryTapUp: (details) =>
            widget.onStripMenu(details.globalPosition),
        child: _overflows
            ? ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [
                    Color(0x00FFFFFF),
                    Color(0xFFFFFFFF),
                    Color(0xFFFFFFFF),
                    Color(0x00FFFFFF),
                  ],
                  stops: [0, .05, .95, 1],
                ).createShader(rect),
                child: row,
              )
            : row,
      ),
    );
  }
}

/// One tab, or the `+` button when [child] is given.
class _TabChip extends StatefulWidget {
  const _TabChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.onDoubleTap,
    this.onSecondary,
    this.child,
    this.width,
    this.tooltip,
    this.selectionKey,
    this.onShift,
  });

  static const double maxWidth = 160;

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final ValueChanged<Offset>? onSecondary;
  final Widget? child;
  final double? width;
  final String? tooltip;
  final Key? selectionKey;

  /// Dragged sideways by this many tab widths.
  final ValueChanged<int>? onShift;

  @override
  State<_TabChip> createState() => _TabChipState();
}

class _TabChipState extends State<_TabChip> {
  bool _hovered = false;
  bool _focused = false;
  DateTime? _lastTap;
  double _drag = 0;

  void _tap() {
    final now = DateTime.now();
    final last = _lastTap;
    _lastTap = now;
    if (widget.onDoubleTap != null &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 300)) {
      _lastTap = null;
      widget.onDoubleTap!();
      return;
    }
    widget.onTap();
  }

  /// Long names are cut at [_TabChip.maxWidth]; their tooltip has the
  /// whole name.
  bool _cut(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: widget.label, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: _TabChip.maxWidth - 24);
    final cut = painter.didExceedMaxLines;
    painter.dispose();
    return cut;
  }

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final colors = context.shellColors;
    final accent = ShellTheme.of(context).accentPalette;
    final style = context.shellTheme.text.base.copyWith(
      fontSize: 13,
      fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w400,
      color: colors.textPrimary,
    );
    final tooltip =
        widget.tooltip ??
        (widget.child == null && _cut(context, style) ? widget.label : null);
    final Color fill;
    if (widget.selected) {
      fill = accent.primary.withValues(alpha: selectedFill);
    } else if (_hovered) {
      fill = colors.textPrimary.withValues(alpha: hoverFill);
    } else {
      fill = colors.textPrimary.withValues(alpha: 0);
    }
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: scope.launcher.linkCursor,
        onShowHoverHighlight: (value) {
          setState(() => _hovered = value);
          if (tooltip != null) scope.textTooltip(tooltip, context, value);
        },
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          onSecondaryTapUp: widget.onSecondary == null
              ? null
              : (details) => widget.onSecondary!(details.globalPosition),
          // Drag along the strip to reorder: the tab follows the pointer
          // and lands where it is let go.
          onHorizontalDragUpdate: widget.onShift == null
              ? null
              : (details) => setState(() => _drag += details.delta.dx),
          onHorizontalDragCancel: widget.onShift == null
              ? null
              : () => setState(() => _drag = 0),
          onHorizontalDragEnd: widget.onShift == null
              ? null
              : (_) {
                  final width = context.size?.width ?? 1;
                  final delta = (_drag / (width + 4)).round();
                  setState(() => _drag = 0);
                  if (delta != 0) widget.onShift!(delta);
                },
          child: Transform.translate(
            offset: Offset(_drag, 0),
            child: SizedBox(
              height: _TabStrip.extent,
              width: widget.width,
              child: Center(
                child: AnimatedContainer(
                  key: widget.selectionKey,
                  duration: scope.motion.hover,
                  curve: Motion.standard,
                  height: 32,
                  width: widget.width,
                  constraints: BoxConstraints(
                    maxWidth: widget.width ?? _TabChip.maxWidth,
                  ),
                  padding: widget.child == null
                      ? const EdgeInsets.symmetric(horizontal: 12)
                      : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(16),
                    // Always 2 px, so focus never moves the text; the ring
                    // shows keyboard focus only, never selection.
                    border: Border.all(
                      width: 2,
                      color: _focused
                          ? controlAccent(context)
                          : colors.textPrimary.withValues(alpha: 0),
                    ),
                  ),
                  child:
                      widget.child ??
                      Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: style,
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

/// The inline name field: Enter saves, Esc cancels, an empty name is not
/// saved, a taken name shows why under the field.
class _TabNameField extends StatefulWidget {
  const _TabNameField({
    super.key,
    required this.editing,
    required this.onSubmit,
    required this.onCancel,
  });

  final _TabEditing editing;
  final VoidCallback onSubmit;
  final VoidCallback onCancel;

  @override
  State<_TabNameField> createState() => _TabNameFieldState();
}

class _TabNameFieldState extends State<_TabNameField> {
  bool _hadFocus = false;

  @override
  void initState() {
    super.initState();
    widget.editing.focus.addListener(_focusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.editing.focus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.editing.focus.removeListener(_focusChanged);
    super.dispose();
  }

  /// Clicking elsewhere cancels, like Esc.
  void _focusChanged() {
    final focused = widget.editing.focus.hasFocus;
    if (_hadFocus && !focused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.editing.focus.hasFocus) widget.onCancel();
      });
    }
    _hadFocus = focused;
  }

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final tabStrings = TabStrings.of(context);
    final colors = context.shellColors;
    final accent = ShellTheme.of(context).accentPalette;
    final editing = widget.editing;
    final problem = editing.problem;
    final style = context.shellTheme.text.base.copyWith(
      fontSize: 13,
      color: colors.textPrimary,
    );
    return SizedBox(
      width: 180,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _TabStrip.extent,
            child: Center(
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: ShellTheme.of(context)
                      .cardColor(colors.surfaceContainerHigh),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    width: 2,
                    color: problem == null
                        ? accent.primary
                        : colors.textPrimary,
                  ),
                ),
                alignment: Alignment.centerLeft,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ListenableBuilder(
                      listenable: editing.controller,
                      builder: (context, _) => editing.controller.text.isEmpty
                          ? IgnorePointer(
                              child: Text(
                                tabStrings.tabName,
                                maxLines: 1,
                                style: style.copyWith(
                                  color: colors.textPrimary.withValues(
                                    alpha: .6,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    EditableText(
                      key: const ValueKey<String>('tab-name-input'),
                      controller: editing.controller,
                      focusNode: editing.focus,
                      mouseCursor: scope.launcher.textCursor,
                      maxLines: 1,
                      style: style,
                      cursorColor: accent.primary,
                      backgroundCursorColor: colors.textPrimary,
                      selectionColor: accent.selection,
                      inputFormatters: [
                        ..._noControlCharacters,
                        LengthLimitingTextInputFormatter(maximumTabName),
                      ],
                      onChanged: (_) {
                        if (editing.problem != null) {
                          setState(() => editing.problem = null);
                        }
                      },
                      onSubmitted: (_) => widget.onSubmit(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (problem == TabNameProblem.duplicate)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 4),
              child: Text(
                tabStrings.duplicate,
                key: const ValueKey<String>('tab-name-error'),
                maxLines: 2,
                style: TextStyle(fontSize: 11, color: colors.textPrimary),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Work deleted. Apps were not removed. [Undo]" at the bottom of the grid.
class _NoticeBar extends StatelessWidget {
  const _NoticeBar({required this.notice});

  final _Notice notice;

  @override
  Widget build(BuildContext context) {
    final colors = context.shellColors;
    final theme = ShellTheme.of(context);
    final undo = notice.onUndo;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('tab-notice'),
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.only(left: 14, right: 4),
        decoration: BoxDecoration(
          color: theme.cardColor(colors.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                notice.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: colors.textPrimary),
              ),
            ),
            if (undo != null)
              _Pressable(
                key: const ValueKey<String>('tab-undo'),
                label: notice.actionLabel == 'Undo'
                    ? TabStrings.of(context).undo
                    : notice.actionLabel,
                onPressed: undo,
                child: Text(
                  notice.actionLabel == 'Undo'
                      ? TabStrings.of(context).undo
                      : notice.actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
