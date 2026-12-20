part of 'launcher_plus.dart';

/// The Rofi list: compact rows, the matched letters in the accent color and
/// secondary text on the right.
class _RofiLayout extends StatelessWidget {
  const _RofiLayout({
    required this.items,
    required this.prefs,
    required this.query,
    required this.selected,
    required this.loading,
    required this.scroll,
    required this.onLaunch,
  });

  final List<LauncherItem> items;
  final LauncherPrefs prefs;
  final String query;
  final int selected;
  final bool loading;
  final ScrollController scroll;
  final ValueChanged<String> onLaunch;

  static double rowExtent(
    BuildContext context,
    LauncherPrefs prefs, {
    double fontScale = 1,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'AgÉpq',
        style: context.shellTheme.text.base.copyWith(fontSize: 14, height: 1.3),
      ),
      textDirection: Directionality.of(context),
      textScaler: TextScaler.linear(
        MediaQuery.textScalerOf(context).scale(14) / 14 * fontScale,
      ),
      maxLines: 1,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return math.max(40, math.max(prefs.iconSize * .5 * 1.42 + 8, height + 16));
  }

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final colors = context.shellColors;
    if (loading) {
      return Center(child: Text(scope.launcher.strings.loadingApplications));
    }
    if (items.isEmpty) {
      return Center(
        child: Text(
          scope.strings.noMatches,
          style: TextStyle(color: colors.textPrimary),
        ),
      );
    }
    final iconSize = prefs.iconSize * .5;
    final extent = rowExtent(context, prefs);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: prefs.sizes.rofiRows * extent),
        child: ListView.builder(
          controller: scroll,
          itemExtent: extent,
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _RofiRow(
              key: LauncherPlusKeys.item(item.app.id),
              iconSize: iconSize,
              extent: extent,
              item: item,
              index: index,
              query: query,
              selected: index == selected,
              favorite: prefs.favorites.contains(item.app.id),
              secondary: prefs.secondaryText,
              onTap: () => onLaunch(item.app.id),
            );
          },
        ),
      ),
    );
  }
}

class _RofiRow extends StatefulWidget {
  const _RofiRow({
    super.key,
    required this.item,
    required this.iconSize,
    required this.extent,
    required this.index,
    required this.query,
    required this.selected,
    required this.favorite,
    required this.secondary,
    required this.onTap,
  });

  final double iconSize, extent;
  final LauncherItem item;
  final int index;
  final String query;
  final bool selected;
  final bool favorite;
  final bool secondary;
  final VoidCallback onTap;

  @override
  State<_RofiRow> createState() => _RofiRowState();
}

class _RofiRowState extends State<_RofiRow> with _PausedWhileScrolling {
  bool _hovered = false;
  _LauncherScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = _LauncherScope.of(context);
    watchScrolling(_scope!.scrolling);
  }

  @override
  bool get pausedByScroll => _hovered;

  @override
  void deactivate() {
    _scope?.onAnchor(widget.index, context, attached: false);
    super.deactivate();
  }

  /// What the right side says: the section on an empty query, else the
  /// app's ID without `.desktop`.
  String _secondaryText(_LauncherScope scope) {
    final id = widget.item.app.id;
    return switch (widget.item.section) {
      EntrySection.favorite => scope.strings.favoritesRow,
      EntrySection.recent => scope.launcher.strings.suggestionsTitle,
      _ => id.endsWith('.desktop') ? id.substring(0, id.length - 8) : id,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    scope.onAnchor(widget.index, context, attached: true);
    final launcher = scope.launcher;
    final motion = scope.motion;
    final colors = context.shellColors;
    final accent = ShellTheme.of(context).accentPalette;
    final app = widget.item.app;
    final range = matchRange(app.name, widget.query);
    final nameStyle = TextStyle(
      color: colors.textPrimary,
      fontSize: 14,
      height: 1.3,
    );
    // The match is only recolored: a bolder weight would make the name
    // jump in width while typing.
    final name = range == null
        ? TextSpan(text: app.name, style: nameStyle)
        : TextSpan(
            style: nameStyle,
            children: [
              TextSpan(text: app.name.substring(0, range.start)),
              TextSpan(
                text: app.name.substring(range.start, range.end),
                style: TextStyle(
                  color: colors.textPrimary,
                  decoration: TextDecoration.underline,
                ),
              ),
              TextSpan(text: app.name.substring(range.end)),
            ],
          );
    final effect = motion.hoverEffect;
    // No hover effect while the list scrolls: scrolling only scrolls.
    final hovered = _hovered && !scrolling && scope.highlight;
    // Scrolling drops the hover at once: no effect animates on a moving row.
    final hoverTime = scrolling ? Duration.zero : motion.hover;

    Widget icon = _AnimatedAppIcon(
      id: app.id,
      size: widget.iconSize,
      selected: widget.selected,
      favorite: widget.favorite,
    );
    {
      icon = AnimatedBuilder(
        animation: scope.pulse,
        builder: (context, child) => Transform.scale(
          scale: scope.pulsingId == app.id ? pulseScale(scope.pulse.value) : 1,
          child: child,
        ),
        child: icon,
      );
    }

    Widget row = Semantics(
      button: true,
      selected: widget.selected,
      label: launcher.strings.launchApplication(app.name),
      excludeSemantics: true,
      child: MouseRegion(
        cursor: launcher.linkCursor,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onSecondaryTapUp: (details) =>
              scope.onMenu(widget.index, details.globalPosition),
          child: AnimatedContainer(
            duration: hoverTime,
            curve: Motion.standard,
            padding: const EdgeInsets.only(right: 10),
            decoration: _selectionDecoration(
              context,
              selected: widget.selected,
              hovered: hovered,
              glow: hovered && effect == HoverEffect.glow,
              radius: 8,
            ),
            child: Row(
              children: [
                // The selected row also gets a bar on the left, so the
                // selection reads without relying on the fill alone.
                AnimatedContainer(
                  duration: hoverTime,
                  width: 3,
                  height: widget.extent - 14,
                  margin: const EdgeInsets.only(left: 2, right: 5),
                  decoration: BoxDecoration(
                    color: widget.selected
                        ? accent.primary
                        : accent.primary.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                icon,
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Text.rich(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...[
                  const SizedBox(width: 6),
                  AnimatedScale(
                    duration: motion.prefs.favorites
                        ? motion.hover
                        : Duration.zero,
                    scale: widget.favorite ? 1 : 0,
                    child: Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: accent.primary,
                    ),
                  ),
                ],
                if (widget.secondary) ...[
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 1,
                    child: Text(
                      _secondaryText(scope),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.textPrimary, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    {
      // Keep the transform subtree stable after the entrance completes.
      final (start, end) = intervalOf(
        motion.staggerDelay(widget.index),
        motion.open,
        motion.openTotal,
      );
      final curve = Interval(start, end, curve: Curves.easeOut);
      row = AnimatedBuilder(
        animation: scope.entrance,
        builder: (context, child) {
          final t = motion.stagger && !scope.closing
              ? curve.transform(scope.entrance.value)
              : 1.0;
          // Fade in place: a tile never travels inside the panel.
          return ShellFadeScale(opacity: t, child: child!);
        },
        child: row,
      );
    }
    return row;
  }
}
