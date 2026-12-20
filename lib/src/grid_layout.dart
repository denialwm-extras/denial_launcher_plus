part of 'launcher_plus.dart';

/// The app grid: an optional row of favorites (or recent apps), optional
/// category chips, and every app that matches the search, as one scrolling
/// grid or as pages.
class _GridLayout extends StatelessWidget {
  const _GridLayout({
    required this.contents,
    required this.tileHeight,
    required this.strip,
    required this.emptyHint,
    required this.prefs,
    required this.query,
    required this.selected,
    required this.loading,
    required this.scroll,
    required this.pages,
    required this.categories,
    required this.category,
    required this.onCategory,
    required this.onPerPage,
    required this.onPageChanged,
    required this.onTurnPage,
    required this.onLaunch,
  });

  static const double spacing = 8;
  double get gap => prefs.spacing;
  static const double _rowLabel = 20;
  static const double _divider = spacing * 2 + 1;

  /// Height of the category chips row, with its gap below.
  static const double chipsExtent = 38;
  static const double _dots = 22;

  /// Icon motion envelope plus measured typography for every requested
  /// label line, padding, gap and the selection border. Uses the same
  /// effective scaler and text style as the painted label.
  static double tileExtent(BuildContext context, LauncherPrefs prefs) {
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(
        text: List.filled(prefs.labelLines, 'Ag').join('\n'),
        style: context.shellTheme.text.base.copyWith(
          fontSize: 11,
          height: 1.15,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: TextScaler.linear(scaler.scale(14) / 14 * prefs.fontScale),
    )..layout();
    final height = painter.height.ceilToDouble();
    painter.dispose();
    // Decoration contributes a one-pixel border above and below padding.
    return prefs.iconSize * 1.42 + 18 + 8 + height;
  }

  final double tileHeight;

  /// Scroll offset where the catalog starts when the top row is shown.
  static double catalogTop(double tileHeight, {double gap = 8}) =>
      _rowLabel + tileHeight + _divider + gap;

  /// The person's tabs; null hides the strip.
  final Widget? strip;

  /// What to do in an empty tab; null in All.
  final String? emptyHint;
  final GridContents contents;
  final LauncherPrefs prefs;
  final String query;
  final int selected;
  final bool loading;
  final ScrollController scroll;
  final PageController pages;

  /// Chips to show; empty hides the row.
  final List<AppCategory> categories;
  final AppCategory category;
  final ValueChanged<AppCategory> onCategory;
  final ValueChanged<int> onPerPage;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onTurnPage;
  final ValueChanged<String> onLaunch;

  Widget _row(List<AppEntry> apps, int start, int offset, double width) {
    final cellWidth = (width - gap * (prefs.columns - 1)) / prefs.columns;
    final end = math.min(start + prefs.columns, apps.length);
    return SizedBox(
      height: tileHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = start; i < end; i++) ...[
            if (i > start) SizedBox(width: gap),
            SizedBox(width: cellWidth, child: _tile(apps[i], offset + i)),
          ],
        ],
      ),
    );
  }

  Widget _sliverRows(List<AppEntry> apps, int offset, double width) =>
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, row) => Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: _row(apps, row * prefs.columns, offset, width),
          ),
          childCount: (apps.length / prefs.columns).ceil(),
        ),
      );

  Widget _tile(AppEntry app, int index) {
    final topCount = contents.topRow.length;
    final row = index < topCount
        ? 0
        : (topCount > 0 ? 1 : 0) + (index - topCount) ~/ prefs.columns;
    return _GridTile(
      key: LauncherPlusKeys.item(
        '${index < topCount ? 'top' : 'all'}:${app.id}',
      ),
      app: app,
      index: index,
      row: row,
      iconSize: prefs.iconSize,
      labelLines: prefs.labelLines,
      selected: index == selected,
      favorite: prefs.favorites.contains(app.id),
      onTap: () => onLaunch(app.id),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) =>
        _build(context, bounds.maxWidth, bounds.maxHeight),
  );

  Widget _build(BuildContext context, double width, double height) {
    final scope = _LauncherScope.of(context);
    final colors = context.shellColors;
    final topCount = contents.topRow.length;
    final topLabel = SizedBox(
      height: _rowLabel,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(
          contents.topRowSection == EntrySection.favorite
              ? scope.strings.favoritesRow
              : scope.launcher.strings.suggestionsTitle,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    final divider = Padding(
      padding: const EdgeInsets.symmetric(vertical: spacing),
      child: SizedBox(
        height: 1,
        child: ColoredBox(color: colors.hairlineSoft.withValues(alpha: 0.55)),
      ),
    );
    final chips = categories.isEmpty
        ? null
        : SizedBox(
            height: chipsExtent,
            child: Align(
              alignment: Alignment.topLeft,
              child: _CategoryChips(
                categories: categories,
                selected: category,
                onSelected: onCategory,
              ),
            ),
          );
    final Widget? placeholder = loading
        ? Center(child: Text(scope.launcher.strings.loadingApplications))
        : contents.catalog.isEmpty
        ? (emptyHint != null && normalizeQuery(query).isEmpty
              ? _EmptyTab(text: emptyHint!)
              : _EmptyMatches(query: query))
        : null;

    final Widget main;
    if (prefs.pages &&
        topCount <= prefs.columns &&
        height >=
            (topCount > 0 ? catalogTop(tileHeight, gap: gap) : 0) +
                (chips != null ? chipsExtent : 0) +
                tileHeight +
                _dots +
                40) {
      main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (topCount > 0) ...[
            topLabel,
            SizedBox(
              height: tileHeight,
              child: _row(contents.topRow, 0, 0, width),
            ),
            divider,
          ],
          ?chips,
          Expanded(child: placeholder ?? _pagedCatalog()),
        ],
      );
    } else {
      onPerPage(0);
      main = CustomScrollView(
        controller: scroll,
        slivers: [
          if (topCount > 0) ...[
            SliverToBoxAdapter(child: topLabel),
            _sliverRows(contents.topRow, 0, width),
            SliverToBoxAdapter(child: divider),
          ],
          if (chips != null) SliverToBoxAdapter(child: chips),
          if (placeholder != null)
            SliverFillRemaining(hasScrollBody: false, child: placeholder)
          else
            _sliverRows(contents.catalog, topCount, width),
        ],
      );
    }

    final strip = this.strip;
    if (strip == null) return main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        strip,
        const SizedBox(height: 8),
        Expanded(child: main),
      ],
    );
  }

  Widget _pagedCatalog() {
    final topCount = contents.topRow.length;
    final catalog = contents.catalog;
    return LayoutBuilder(
      builder: (context, constraints) {
        final rows = rowsThatFit(
          constraints.maxHeight - _dots,
          tileHeight,
          gap,
        ).clamp(1, prefs.gridRows);
        final perPage = rows * prefs.columns;
        onPerPage(perPage);
        final count = pageCount(catalog.length, perPage);
        final current = selected >= topCount
            ? pageOf(selected - topCount, perPage)
            : (pages.hasClients ? (pages.page ?? 0).round() : 0);
        return Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: pages,
                itemCount: count,
                onPageChanged: onPageChanged,
                itemBuilder: (context, page) {
                  final start = page * perPage;
                  final end = math.min(start + perPage, catalog.length);
                  final pageApps = catalog.sublist(start, end);
                  return LayoutBuilder(
                    builder: (context, bounds) => ListView.separated(
                      key: ValueKey('page-$page'),
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: (pageApps.length / prefs.columns).ceil(),
                      separatorBuilder: (_, _) => SizedBox(height: gap),
                      itemBuilder: (context, row) => _row(
                        pageApps,
                        row * prefs.columns,
                        topCount + start,
                        bounds.maxWidth,
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: _dots,
              child: count < 2
                  ? null
                  : _PageDots(
                      count: count,
                      current: current.clamp(0, count - 1),
                      onSelected: onTurnPage,
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<AppCategory> categories;
  final AppCategory selected;
  final ValueChanged<AppCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = _LauncherScope.of(context).strings;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in categories) ...[
            _Pressable(
              key: ValueKey<String>('category-${category.name}'),
              label: strings.categories[category]!,
              selected: category == selected,
              focusable: false,
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              onPressed: () => onSelected(category),
              child: Text(
                strings.categories[category]!,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.count,
    required this.current,
    required this.onSelected,
  });

  final int count;
  final int current;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final accent = ShellTheme.of(context).accentPalette;
    final colors = context.shellColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var page = 0; page < count; page += 1)
          Semantics(
            button: true,
            selected: page == current,
            label: scope.strings.pageOf(page + 1, count),
            excludeSemantics: true,
            child: MouseRegion(
              cursor: scope.launcher.linkCursor,
              child: GestureDetector(
                key: ValueKey<String>('page-dot-$page'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(page),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: AnimatedContainer(
                    duration: scope.motion.hover,
                    width: page == current ? 16 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: page == current
                          ? accent.primary
                          : colors.textPrimary.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _GridTile extends StatefulWidget {
  const _GridTile({
    super.key,
    required this.app,
    required this.index,
    required this.row,
    required this.iconSize,
    required this.labelLines,
    required this.selected,
    required this.favorite,
    required this.onTap,
  });

  final AppEntry app;

  /// Position among all items, for the keyboard and the menu.
  final int index;

  /// Visual row from the top, for the open stagger.
  final int row;
  final double iconSize;
  final int labelLines;
  final bool selected;
  final bool favorite;
  final VoidCallback onTap;

  @override
  State<_GridTile> createState() => _GridTileState();
}

class _GridTileState extends State<_GridTile> with _PausedWhileScrolling {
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

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    scope.onAnchor(widget.index, context, attached: true);
    final launcher = scope.launcher;
    final motion = scope.motion;
    final colors = context.shellColors;
    final accent = ShellTheme.of(context).accentPalette;
    final effect = motion.hoverEffect;
    // No hover effect while the list scrolls: scrolling only scrolls.
    final hovered = _hovered && !scrolling && scope.highlight;
    // Scrolling drops the hover at once: no effect animates on a moving row.
    final hoverTime = scrolling ? Duration.zero : motion.hover;
    final lifted = hovered && effect == HoverEffect.lift;

    Widget icon = Center(
      child: _AnimatedAppIcon(
        id: widget.app.id,
        size: widget.iconSize,
        selected: widget.selected,
        favorite: widget.favorite,
      ),
    );
    icon = AnimatedSlide(
      duration: hoverTime,
      curve: Motion.standard,
      offset: Offset(0, lifted ? -2 / widget.iconSize : 0),
      child: AnimatedScale(
        duration: hoverTime,
        curve: Motion.standard,
        scale: lifted ? 1.04 : 1,
        child: icon,
      ),
    );
    {
      icon = AnimatedBuilder(
        animation: scope.pulse,
        builder: (context, child) => Transform.scale(
          scale: scope.pulsingId == widget.app.id
              ? pulseScale(scope.pulse.value)
              : 1,
          child: child,
        ),
        child: icon,
      );
    }

    Widget tile = Semantics(
      button: true,
      selected: widget.selected,
      label: launcher.strings.launchApplication(widget.app.name),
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
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
            decoration: _selectionDecoration(
              context,
              selected: widget.selected,
              hovered: hovered,
              glow: hovered && effect == HoverEffect.glow,
              radius: 16,
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    icon,
                    const SizedBox(height: 8),
                    // The row reserves the measured height of all requested lines.
                    Flexible(
                      child: Text(
                        widget.app.name,
                        maxLines: widget.labelLines,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 11,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: AnimatedScale(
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
                ),
              ],
            ),
          ),
        ),
      ),
    );

    {
      // Keep the transform subtree stable after the entrance completes.
      final (start, end) = intervalOf(
        motion.staggerDelay(widget.row),
        motion.open,
        motion.openTotal,
      );
      final curve = Interval(start, end, curve: Curves.easeOut);
      tile = AnimatedBuilder(
        animation: scope.entrance,
        builder: (context, child) {
          final t = motion.stagger && !scope.closing
              ? curve.transform(scope.entrance.value)
              : 1.0;
          // Fade in place: a tile never travels inside the panel.
          return ShellFadeScale(opacity: t, child: child!);
        },
        child: tile,
      );
    }
    return tile;
  }
}

class _EmptyMatches extends StatelessWidget {
  const _EmptyMatches({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final scope = _LauncherScope.of(context);
    final tabStrings = TabStrings.of(context);
    final colors = context.shellColors;
    final searching = normalizeQuery(query).isNotEmpty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 34, color: colors.textPrimary),
          const SizedBox(height: 10),
          Text(
            searching
                ? tabStrings.noMatch(query.trim())
                : localText(context, 'No apps found'),
            key: const ValueKey<String>('empty-matches'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.shellTheme.text.cardTitle.copyWith(
              color: colors.textPrimary,
            ),
          ),
          if (searching) ...[
            const SizedBox(height: 8),
            _Pressable(
              key: const ValueKey<String>('empty-clear-search'),
              label: tabStrings.clearSearch,
              onPressed: scope.clearQuery,
              child: Text(tabStrings.clearSearch),
            ),
          ],
        ],
      ),
    );
  }
}

/// An empty tab says how to fill it.
class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.shellColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Text(
            text,
            key: const ValueKey<String>('empty-tab'),
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textPrimary, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
