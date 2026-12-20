part of 'launcher_plus.dart';

/// Settings inside the panel. In the grid it is a 560×520 card over the
/// dimmed grid; in Rofi it fills the panel. Every change applies at once.
class _ConfigCard extends ConsumerStatefulWidget {
  const _ConfigCard({
    super.key,
    required this.rofi,
    required this.tab,
    required this.apps,
    required this.onTab,
    required this.onClose,
    required this.onFavorites,
    required this.onHidden,
    required this.onDeleteTab,
    required this.onRestoreTab,
    required this.notice,
  });

  /// Tab order; tests and the README use the keys `tab-<name>`.
  static const tabs = ['layout', 'look', 'motion', 'tabs', 'behavior'];

  final bool rofi;
  final int tab;

  /// Every installed app, hidden ones included.
  final List<AppEntry> apps;
  final ValueChanged<int> onTab;
  final VoidCallback onClose;
  final ValueChanged<List<String>> onFavorites;
  final ValueChanged<List<String>> onHidden;
  final ValueChanged<String> onDeleteTab;
  final ValueChanged<String> onRestoreTab;
  final _Notice? notice;

  @override
  ConsumerState<_ConfigCard> createState() => _ConfigCardState();
}

class _ConfigCardState extends ConsumerState<_ConfigCard> {
  final TextEditingController _filter = TextEditingController();
  final FocusNode _filterFocus = FocusNode(debugLabel: 'launcher-plus-filter');
  final FocusNode _closeFocus = FocusNode(debugLabel: 'launcher-plus-close');
  final TextEditingController _hex = TextEditingController();
  final FocusNode _hexFocus = FocusNode(debugLabel: 'launcher-plus-hex');
  bool _adding = false;
  bool _sectionPicker = false;
  bool _saveError = false;
  final _formKey = GlobalKey();
  final _pickerScroll = ScrollController();
  final _scrolls = List.generate(5, (_) => ScrollController());
  final Set<String> _expandedGroups = {};
  Map<String, Object>? _undo;
  ShellPopupPlacement? _undoPlacement;

  @override
  void initState() {
    super.initState();
    _filter.addListener(() => setState(() {}));
    _hex.text = LauncherOptions.accentHex.read(ref.read(shellSettingsProvider));
    // Take focus from the search field so typing and Tab stay in the card.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _closeFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final scroll in _scrolls) {
      scroll.dispose();
    }
    _pickerScroll.dispose();
    _filter.dispose();
    _filterFocus.dispose();
    _closeFocus.dispose();
    _hex.dispose();
    _hexFocus.dispose();
    _tabName.dispose();
    _tabNameFocus.dispose();
    super.dispose();
  }

  PlusStrings get _strings => _LauncherScope.of(context).strings;

  void _option(PluginOption<Object> option, Object value) => ref
      .read(shellSettingsProvider.notifier)
      .setPluginOption(option.id, value);

  /// A change that moves or resizes the panel: saved, then written once.
  void _layout(PluginOption<Object> option, Object value) =>
      applyLayoutChange(ref, {option.id: value});

  void _reset(List<PluginOption<Object>> section) {
    final settings = ref.read(shellSettingsProvider);
    setState(() {
      _undo = {for (final option in section) option.id: option.read(settings)};
      _undoPlacement = settings.overlays.placementFor(
        ShellOverlaySurface.launcher,
      );
    });
    final controller = ref.read(shellSettingsProvider.notifier);
    for (final option in section) {
      controller.setPluginOption(option.id, option.initial);
    }
  }

  void _resetLayout() {
    _reset(LauncherOptions.layoutSection);
    applyPlacement(ref);
  }

  void _resetLook() {
    _reset(LauncherOptions.lookSection);
    _hex.text = LauncherOptions.accentHex.initial;
  }

  /// Saves the typed accent only when it is a valid color, in `#RRGGBB`.
  void _hexChanged(String text) {
    final color = parseOpaqueColorHex(text);
    if (color == null) return;
    _option(LauncherOptions.accentHex, formatOpaqueColorHex(color));
  }

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    final theme = ShellTheme.of(context);
    final colors = context.shellColors;
    final tabNames = [
      strings.layoutTab,
      strings.lookTab,
      strings.motionTab,
      TabStrings.of(context).tabsTitle,
      strings.behaviorTab,
    ];
    final tab = widget.tab.clamp(0, _ConfigCard.tabs.length - 1);
    final Widget page = switch (tab) {
      0 => _layoutTab(),
      1 => _lookTab(),
      2 => _motionTab(),
      3 => _tabsTab(),
      _ => _behaviorTab(),
    };
    final card = ShellBackdropBlur(
      blur: watchOption(ref, LauncherOptions.configBlur),
      strength: watchOption(ref, LauncherOptions.blur),
      separateChild: true,
      borderRadius: BorderRadius.circular(widget.rofi ? 0 : 18),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceContainer.withValues(
            alpha:
                theme.backdropBlurEnabled &&
                    (theme.transparencyMode == ShellTransparencyMode.glass ||
                        theme.backdropBlurSigma > 0) &&
                    watchOption(ref, LauncherOptions.configBlur)
                ? 0.96
                : 1,
          ),
          borderRadius: BorderRadius.circular(widget.rofi ? 0 : 18),
          border: widget.rofi ? null : Border.all(color: colors.hairline),
        ),
        padding: EdgeInsets.zero,
        child: LayoutBuilder(
          builder: (context, box) {
            final gap = box.maxHeight < 300 ? 4.0 : 12.0;
            final wide = box.maxWidth >= 720;
            Widget navigation() => wide
                ? SizedBox(
                    width: 144,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < tabNames.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: _Pressable(
                              key: ValueKey('tab-${_ConfigCard.tabs[i]}'),
                              label: tabNames[i],
                              selected: tab == i,
                              onPressed: () => widget.onTab(i),
                              child: Text(tabNames[i]),
                            ),
                          ),
                      ],
                    ),
                  )
                : _Pressable(
                    key: const ValueKey('settings-section-selector'),
                    label:
                        '${localText(context, 'Settings section')}: ${tabNames[tab]}',
                    onPressed: () =>
                        setState(() => _sectionPicker = !_sectionPicker),
                    child: Row(
                      children: [
                        Expanded(child: Text(tabNames[tab])),
                        const Icon(Icons.expand_more),
                      ],
                    ),
                  );
            final form = Semantics(
              liveRegion: true,
              namesRoute: true,
              label: tabNames[tab],
              child: !wide && _sectionPicker
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < tabNames.length; i++)
                          _Pressable(
                            key: ValueKey('tab-${_ConfigCard.tabs[i]}'),
                            label: tabNames[i],
                            selected: tab == i,
                            onPressed: () {
                              setState(() => _sectionPicker = false);
                              widget.onTab(i);
                            },
                            child: Text(tabNames[i]),
                          ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ref.watch(shellSettingsSyncStatusProvider).phase ==
                                ShellSettingsSyncPhase.failed ||
                            _saveError) ...[
                          _note(
                            "Couldn't save settings. Your changes are still here.",
                          ),
                          _Pressable(
                            label: localText(context, 'Retry saving settings'),
                            onPressed: () async {
                              try {
                                await ref
                                    .read(shellSettingsProvider.notifier)
                                    .retrySynchronization();
                                await ref
                                    .read(shellSettingsProvider.notifier)
                                    .flush();
                                if (mounted) {
                                  setState(() => _saveError = false);
                                }
                              } catch (_) {
                                if (mounted) {
                                  setState(() => _saveError = true);
                                }
                              }
                            },
                            child: Text(localText(context, 'Retry')),
                          ),
                        ],
                        page,
                      ],
                    ),
            );
            return SingleChildScrollView(
              key: PageStorageKey(
                _sectionPicker ? 'config-picker' : 'config-$tab',
              ),
              controller: _sectionPicker ? _pickerScroll : _scrolls[tab],
              child: Padding(
                padding: EdgeInsets.all(wide ? 24 : 16),
                child: FocusTraversalGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              strings.settingsTitle,
                              style: context.shellTheme.text.cardTitle.copyWith(
                                color: colors.textPrimary,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          _IconButton(
                            icon: Icons.close_rounded,
                            label: strings.closeSettings,
                            onPressed: widget.onClose,
                            focusNode: _closeFocus,
                          ),
                        ],
                      ),

                      SizedBox(height: gap),
                      if (!wide) ...[navigation(), SizedBox(height: gap)],
                      wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                navigation(),
                                const SizedBox(width: 24),
                                Expanded(
                                  child: KeyedSubtree(
                                    key: _formKey,
                                    child: form,
                                  ),
                                ),
                              ],
                            )
                          : KeyedSubtree(key: _formKey, child: form),
                      SizedBox(height: gap),
                      if (widget.notice case final notice?)
                        _NoticeBar(notice: notice),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Pressable(
                            key: ValueKey('reset-${_ConfigCard.tabs[tab]}'),
                            label: '${strings.resetSection}: ${tabNames[tab]}',
                            onPressed: () {
                              switch (tab) {
                                case 0:
                                  _resetLayout();
                                case 1:
                                  _resetLook();
                                case 2:
                                  _reset(LauncherOptions.motionSection);
                                case 3:
                                  // Switches only: tabs and favorites stay.
                                  _reset(LauncherOptions.tabsSection);
                                default:
                                  _reset(LauncherOptions.behaviorSection);
                              }
                            },
                            child: Text(
                              box.maxWidth < 500
                                  ? localText(context, 'Reset')
                                  : strings.resetSection,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          if (_undo != null)
                            _Pressable(
                              label: TabStrings.of(context).undo,
                              onPressed: () {
                                final controller = ref.read(
                                  shellSettingsProvider.notifier,
                                );
                                for (final entry in _undo!.entries) {
                                  controller.setPluginOption(
                                    entry.key,
                                    entry.value,
                                  );
                                }
                                if (_undoPlacement != null && tab == 0) {
                                  controller.setOverlayPlacement(
                                    ShellOverlaySurface.launcher,
                                    _undoPlacement!,
                                  );
                                }
                                // Brings the placement back in line with the
                                // restored position.
                                if (tab == 0) applyPlacement(ref);
                                setState(() => _undo = null);
                              },
                              child: Text(TabStrings.of(context).undo),
                            ),
                          _Pressable(
                            label: localText(context, 'Done'),
                            onPressed: widget.onClose,
                            child: Text(
                              localText(context, 'Done'),
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final shown = DefaultTextStyle.merge(
      style: context.shellTheme.text.base.copyWith(
        fontSize: 14,
        color: colors.textPrimary,
      ),
      child: card,
    );
    if (widget.rofi) return shown;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: ColoredBox(
              // "Dim background" belongs to the Rise to center stage.
              color: colors.shadow.withValues(alpha: .25),
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920, maxHeight: 640),
              child: shown,
            ),
          ),
        ),
      ],
    );
  }

  Widget _advanced(String id, String label, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Pressable(
        key: ValueKey('advanced-$id'),
        label: localText(context, label),
        selected: _expandedGroups.contains(id),
        onPressed: () => setState(() {
          if (!_expandedGroups.remove(id)) _expandedGroups.add(id);
        }),
        child: Row(
          children: [
            Expanded(child: Text(localText(context, label))),
            Icon(
              _expandedGroups.contains(id)
                  ? Icons.expand_less
                  : Icons.expand_more,
            ),
          ],
        ),
      ),
      if (_expandedGroups.contains(id)) ...children,
    ],
  );

  Widget _row(String label, Widget control) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            localText(context, label),
            style: const TextStyle(fontSize: 14, height: 1.3),
          ),
          const SizedBox(height: 8),
        ],
        control,
      ],
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(
      localText(context, text),
      style: TextStyle(
        color: context.shellColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      localText(context, text),
      style: TextStyle(color: context.shellColors.textPrimary, fontSize: 12),
    ),
  );

  Widget _switch(String label, SwitchOption option, bool value) => _Segmented(
    label: label,
    choices: {'on': _strings.on, 'off': _strings.off},
    value: value ? 'on' : 'off',
    onChanged: (choice) => _option(option, choice == 'on'),
  );

  Widget _switchRow(String label, SwitchOption option, bool value) =>
      _row(label, _switch(label, option, value));

  Widget _choiceRow(
    String label,
    ChoiceOption option,
    Map<String, String> choices,
    String value, {
    bool layout = false,
  }) => _row(
    label,
    _ChoiceControl(
      label: label,
      choices: choices,
      value: value,
      onChanged: (next) =>
          layout ? _layout(option, next) : _option(option, next),
    ),
  );

  Widget _stepper(
    String label,
    SliderOption option,
    double value, {
    bool layout = false,
    String Function(double value)? format,
  }) => _PresetSlider(
    label: label,
    value: value,
    values: sliderValues(option),
    majorLabels: sliderMajorLabels(option),
    format: format ?? (v) => sliderValueLabel(option, v),
    onPreview: (next) =>
        ref.read(launcherPreviewProvider.notifier).set(option.id, next),
    onChanged: (next) {
      ref.read(launcherPreviewProvider.notifier).set(option.id, null);
      if (layout) {
        _layout(option, next);
      } else {
        _option(option, next);
      }
    },
  );

  Widget _resetButton(String key, VoidCallback? onPressed) =>
      const SizedBox.shrink();

  Color colorsForPreview(BuildContext context) =>
      context.shellColors.surfaceContainerHigh.withValues(alpha: 1);

  Widget _layoutTab() {
    final strings = _strings;
    final prefs = LauncherPrefs.watch(ref);
    final sizes = prefs.sizes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choiceRow(
          strings.mode,
          LauncherOptions.mode,
          {
            LauncherMode.grid.value: strings.modeGrid,
            LauncherMode.rofi.value: strings.modeRofi,
          },
          prefs.mode.value,
          layout: true,
        ),
        _choiceRow(
          strings.position,
          LauncherOptions.position,
          {
            PositionChoice.layout.value: strings.positionLayout,
            PositionChoice.center.value: strings.positionCenter,
            PositionChoice.topCenter.value: strings.positionTop,
            PositionChoice.bottomCenter.value: 'Bottom',
            PositionChoice.rise.value: strings.positionRise,
            PositionChoice.follow.value: strings.positionFollow,
          },
          prefs.position.value,
          layout: true,
        ),
        if (prefs.position != PositionChoice.follow)
          _row(
            '',
            _Pressable(
              key: const ValueKey<String>('fit-panel'),
              label: '${strings.fitPanel}: ${strings.fitPanelHint}',
              onPressed: () => applyPlacement(ref),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fit_screen_rounded, size: 16),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      strings.fitPanel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        _heading('Size'),
        _row(
          strings.iconSize,
          _stepper(strings.iconSize, LauncherOptions.iconSize, prefs.iconSize),
        ),
        if (prefs.mode == LauncherMode.grid) ...[
          _heading(strings.gridSection),
          _row(
            'Visible rows',
            _stepper(
              'Grid rows',
              LauncherOptions.gridRows,
              watchOption(ref, LauncherOptions.gridRows),
            ),
          ),
          _row(
            strings.width,
            _stepper(
              'grid ${strings.width}',
              LauncherOptions.gridWidth,
              sizes.gridWidth,
              layout: true,
            ),
          ),
          _row(
            strings.height,
            _stepper(
              'grid ${strings.height}',
              LauncherOptions.gridHeight,
              sizes.gridHeight,
              layout: true,
            ),
          ),
          _row(
            strings.columns,
            _stepper(
              strings.columns,
              LauncherOptions.columns,
              prefs.columns.toDouble(),
            ),
          ),
          _switchRow(
            strings.showCategories,
            LauncherOptions.showCategories,
            prefs.showCategories,
          ),
          _choiceRow(strings.paging, LauncherOptions.paging, {
            'scroll': strings.pagingScroll,
            'pages': strings.pagingPages,
          }, prefs.pages ? 'pages' : 'scroll'),
        ],
        if (prefs.mode == LauncherMode.rofi) ...[
          _heading(strings.rofiSection),
          _row(
            strings.height,
            _stepper(
              'Rofi height',
              LauncherOptions.rofiHeight,
              watchOption(ref, LauncherOptions.rofiHeight),
              layout: true,
            ),
          ),
          _row(
            strings.width,
            _stepper(
              'rofi ${strings.width}',
              LauncherOptions.rofiWidth,
              sizes.rofiWidth,
              layout: true,
            ),
          ),
          _row(
            strings.visibleRows,
            _stepper(
              strings.visibleRows,
              LauncherOptions.rofiRows,
              sizes.rofiRows.toDouble(),
              layout: true,
            ),
          ),
          _switchRow(
            strings.secondaryText,
            LauncherOptions.secondaryText,
            prefs.secondaryText,
          ),
          _choiceRow(strings.searchSymbol, LauncherOptions.promptSymbol, {
            for (final symbol in LauncherOptions.promptSymbols)
              symbol: symbol.isEmpty ? strings.searchSymbolNone : symbol,
          }, prefs.promptSymbol),
        ],
        _resetButton('reset-layout', _resetLayout),
      ],
    );
  }

  Widget _lookTab() {
    final strings = _strings;
    final prefs = LauncherPrefs.watch(ref);
    final colors = context.shellColors;
    final accent = watchOption(ref, LauncherOptions.accent);
    final saved = parseOpaqueColorHex(
      watchOption(ref, LauncherOptions.accentHex),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Background'),
        _choiceRow(strings.theme, LauncherOptions.theme, {
          ThemeChoice.follow.value: strings.themeFollow,
          ThemeChoice.dark.value: strings.themeDark,
          ThemeChoice.light.value: strings.themeLight,
          ThemeChoice.solid.value: strings.themeSolid,
        }, prefs.theme.value),
        // Follow keeps Denial's own panel alpha and Solid is opaque: the
        // slider would have no effect there, so it is hidden.
        if (prefs.theme == ThemeChoice.dark || prefs.theme == ThemeChoice.light)
          _row(
            strings.opacity,
            _stepper(strings.opacity, LauncherOptions.opacity, prefs.opacity),
          ),
        _advanced('_lookTab', 'More appearance options', [
          _switchRow(
            'Blur behind settings',
            LauncherOptions.configBlur,
            watchOption(ref, LauncherOptions.configBlur),
          ),
          _choiceRow(strings.accent, LauncherOptions.accent, {
            'denial': strings.accentDenial,
            'custom': strings.accentCustom,
          }, accent == 'custom' ? 'custom' : 'denial'),
          if (accent == 'custom')
            _row(
              '',
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: saved,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: colors.hairline),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    textField: true,
                    label: strings.accentHexHint,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _hexFocus.requestFocus,
                      child: _FieldFrame(
                        frameKey: const ValueKey('frame-accent-hex'),
                        focusNode: _hexFocus,
                        width: 110,
                        height: _editHeight,
                        horizontalPadding: 8,
                        child: Semantics(
                          textField: true,
                          label: strings.accentHexHint,
                          child: EditableText(
                            key: const ValueKey<String>('accent-hex'),
                            controller: _hex,
                            focusNode: _hexFocus,
                            mouseCursor: _LauncherScope.of(context)
                                .launcher
                                .textCursor,
                            maxLines: 1,
                            style: context.shellTheme.text.base,
                            cursorColor: ShellTheme.of(context)
                                .accentPalette
                                .primary,
                            backgroundCursorColor: colors.textPrimary,
                            inputFormatters: [
                              ..._noControlCharacters,
                              LengthLimitingTextInputFormatter(9),
                            ],
                            onChanged: _hexChanged,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _heading('Text and shape'),
          _choiceRow(strings.labelLines, LauncherOptions.labelLines, const {
            '1': '1',
            '2': '2',
          }, '${prefs.labelLines}'),
          for (final entry in <String, SliderOption>{
            'Spacing': LauncherOptions.spacing,
            'Text size': LauncherOptions.textSize,
            'Blur': LauncherOptions.blur,
          }.entries)
            _row(
              entry.key,
              _stepper(entry.key, entry.value, entry.value.watch(ref)),
            ),
          // The screen around the panel exists only on the Rise stage.
          if (prefs.position == PositionChoice.rise) ...[
            _heading(strings.stageHeading),
            _row(
              strings.dimBackground,
              _stepper(
                strings.dimBackground,
                LauncherOptions.dim,
                LauncherOptions.dim.watch(ref),
              ),
            ),
            _row(
              strings.blurBackground,
              _Segmented(
                label: strings.blurBackground,
                choices: {'on': strings.on, 'off': strings.off},
                value: _hostBlursStage(context) ? 'on' : 'off',
                onChanged: null,
              ),
            ),
            _note(strings.blurBackgroundHelp),
          ],
          _note(strings.lookNote),
        ]),
        _resetButton('reset-look', _resetLook),
      ],
    );
  }

  Widget _motionTab() {
    final strings = _strings;
    final motion = LauncherPrefs.watch(ref).motion;
    final styles = {
      OpenStyle.auto.value: launcherMotionAutoLabel,
      for (final style in OpenStyle.values.where(
        (s) => ![
          OpenStyle.slideDown,
          OpenStyle.auto,
          OpenStyle.none,
          OpenStyle.scale,
          OpenStyle.fade,
          OpenStyle.slideUp,
        ].contains(s),
      ))
        style.value: style.value,
      OpenStyle.fade.value: 'Fade',
      OpenStyle.scale.value: launcherMotionScaleLabel,
      OpenStyle.slideUp.value: 'Slide Up/Down',
      OpenStyle.none.value: 'None',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (MediaQuery.disableAnimationsOf(context) ||
            !(ref.watch(
                  shellSettingsProvider.select(
                    (settings) => settings.animations.durationScale,
                  ),
                ) >
                0))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              strings.systemReducedMotion,
              key: const ValueKey<String>('system-reduced-motion'),
              style: TextStyle(
                color: context.shellColors.textPrimary,
                fontSize: 12,
              ),
            ),
          ),
        _note(launcherMotionNote),
        _heading('Opening and closing'),
        _choiceRow(
          strings.openStyle,
          LauncherOptions.openStyle,
          styles,
          motion.openStyle.value,
        ),
        _choiceRow(
          strings.closeStyle,
          LauncherOptions.closeStyle,
          styles,
          motion.closeStyle.value,
        ),
        _advanced('_motionTab', 'More icon and animation options', [
          _heading('Icons'),
          _choiceRow('Icon animation', LauncherOptions.iconAnimation, {
            for (final s in iconStyles) s: s,
          }, watchOption(ref, LauncherOptions.iconAnimation)),
          _switchRow(
            'Animate icons on open',
            LauncherOptions.animateIcons,
            watchOption(ref, LauncherOptions.animateIcons),
          ),
          _switchRow(
            'Highlight icons on hover',
            LauncherOptions.highlightIcons,
            watchOption(ref, LauncherOptions.highlightIcons),
          ),
          _switchRow(
            'Show tooltips on hover',
            LauncherOptions.tooltips,
            watchOption(ref, LauncherOptions.tooltips),
          ),
          _choiceRow('Slide direction', LauncherOptions.slideDirection, const {
            'up': 'Up',
            'down': 'Down',
          }, watchOption(ref, LauncherOptions.slideDirection)),
          _heading('Transitions'),
          _switchRow(
            'Selection animation',
            LauncherOptions.selectionMotion,
            motion.selection,
          ),
          _switchRow(
            'Favorites animation',
            LauncherOptions.favoritesMotion,
            motion.favorites,
          ),
          _switchRow(
            'Animation between categories and pages',
            LauncherOptions.pageMotion,
            motion.page,
          ),
          _switchRow(strings.stagger, LauncherOptions.stagger, motion.stagger),
          _choiceRow(strings.hover, LauncherOptions.hover, {
            HoverEffect.wash.value: strings.hoverWash,
            HoverEffect.lift.value: strings.hoverLift,
            HoverEffect.glow.value: strings.hoverGlow,
          }, motion.hover.value),
          if (motion.hover == HoverEffect.lift) _note(strings.hoverLiftHelp),
          _switchRow(
            strings.searchTween,
            LauncherOptions.searchTween,
            motion.searchTween,
          ),
          _switchRow(
            strings.modeCrossfade,
            LauncherOptions.modeCrossfade,
            motion.modeCrossfade,
          ),
          _switchRow(
            strings.launchPulse,
            LauncherOptions.launchPulse,
            motion.launchPulse,
          ),
          _row(
            strings.speed,
            _stepper(strings.speed, LauncherOptions.speed, motion.speed),
          ),
          _switchRow(
            strings.reduceMotion,
            LauncherOptions.reduceMotion,
            motion.reduce,
          ),
        ]),
        _resetButton(
          'reset-motion',
          () => _reset(LauncherOptions.motionSection),
        ),
      ],
    );
  }

  /// Denial blurs what is behind its translucent panels; on the Rise stage
  /// that is the whole screen. The plugin cannot turn it on or off.
  static bool _hostBlursStage(BuildContext context) {
    final theme = context.shellTheme;
    return theme.backdropBlurEnabled && theme.effectivePanelOpacity < 1;
  }

  Widget _behaviorTab() {
    final strings = _strings;
    final prefs = LauncherPrefs.watch(ref);
    final colors = context.shellColors;
    final byId = {for (final app in widget.apps) app.id: app};
    final hidden = prefs.hidden;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _switchRow(
          strings.pluginResults,
          LauncherOptions.pluginResults,
          prefs.pluginResults,
        ),
        _choiceRow(strings.searchScope, LauncherOptions.searchScope, {
          'all': strings.scopeAll,
          'name': strings.scopeName,
        }, prefs.search.nameOnly ? 'name' : 'all'),
        _switchRow(strings.fuzzy, LauncherOptions.fuzzy, prefs.search.fuzzy),
        _switchRow(
          strings.rememberQuery,
          LauncherOptions.rememberQuery,
          prefs.rememberQuery,
        ),
        _switchRow(
          strings.clickOutside,
          LauncherOptions.clickOutside,
          watchOption(ref, LauncherOptions.clickOutside),
        ),
        _heading('Content'),
        _switchRow(
          strings.showFavorites,
          LauncherOptions.showFavorites,
          prefs.showFavorites,
        ),
        _switchRow(
          strings.showRecent,
          LauncherOptions.showRecent,
          prefs.showRecent,
        ),
        _heading('Power and session'),
        _switchRow(
          'Show button labels',
          LauncherOptions.buttonLabels,
          watchOption(ref, LauncherOptions.buttonLabels),
        ),
        _powerSettings(),
        _note("Switching users isn't available yet."),
        _advanced('_behaviorTab', 'More behavior options', [
          _heading(strings.hiddenApps),
          if (hidden.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                strings.noHiddenApps,
                style: TextStyle(color: colors.textPrimary, fontSize: 13),
              ),
            ),
          for (final id in hidden)
            SizedBox(
              key: ValueKey<String>('hidden-$id'),
              height: 36,
              child: Row(
                children: [
                  byId.containsKey(id)
                      ? _AppIcon(id: id, size: 20)
                      : const SizedBox.square(dimension: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      byId[id]?.name ?? '$id (${strings.notInstalled})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  _Pressable(
                    key: ValueKey<String>('restore-$id'),
                    label: '${strings.restore} ${byId[id]?.name ?? id}',
                    onPressed: () => widget.onHidden(
                      hidden.where((other) => other != id).toList(),
                    ),
                    child: Text(
                      strings.restore,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          if (hidden.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: _Pressable(
                key: const ValueKey<String>('restore-all'),
                label: strings.restoreAll,
                onPressed: () => widget.onHidden(const []),
                child: Text(strings.restoreAll),
              ),
            ),
          _note(strings.behaviorNote),
        ]),
        _resetButton(
          'reset-behavior',
          () => _reset(LauncherOptions.behaviorSection),
        ),
      ],
    );
  }

  Widget _powerSettings() {
    final order = powerOrder(watchOption(ref, LauncherOptions.powerButtons));
    final menu = powerOrder(watchOption(ref, LauncherOptions.powerMenu));
    void save(List<String> next) =>
        _option(LauncherOptions.powerButtons, favoritesCodec.encode(next));
    return Column(
      children: [
        for (final id in powerNames.keys)
          _row(
            powerNames[id]!,
            _Segmented(
              label: powerNames[id]!,
              choices: const {'on': 'Button', 'menu': 'Menu', 'off': 'Hidden'},
              value: order.contains(id)
                  ? (menu.contains(id) ? 'menu' : 'on')
                  : 'off',
              onChanged: (v) {
                save(
                  v == 'off'
                      ? order.where((s) => s != id).toList()
                      : order.contains(id)
                      ? order
                      : [...order, id],
                );
                _option(
                  LauncherOptions.powerMenu,
                  favoritesCodec.encode(
                    v == 'menu'
                        ? [...menu.where((s) => s != id), id]
                        : menu.where((s) => s != id).toList(),
                  ),
                );
              },
            ),
          ),
        _advanced('powerOrder', 'Session button order', [
          for (var i = 0; i < order.length; i++)
            _PowerOrderRow(
              id: order[i],
              index: i,
              count: order.length,
              onMove: (to) {
                final next = [...order];
                final id = next.removeAt(i);
                next.insert(to, id);
                save(next);
              },
            ),
        ]),
      ],
    );
  }

  // ---- Tabs ---------------------------------------------------------------

  String? _renaming;
  final TextEditingController _tabName = TextEditingController();
  final FocusNode _tabNameFocus = FocusNode(debugLabel: 'config-tab-name');
  TabNameProblem? _tabNameProblem;

  void _saveTabs(List<LauncherTab> tabs) =>
      _option(LauncherOptions.tabs, TabsCodec.encode(tabs));

  /// Starts naming: a rename of [id], or a new tab when null.
  void _nameTab(String? id, List<LauncherTab> tabs) {
    setState(() {
      _renaming = id ?? '';
      _tabNameProblem = null;
      _tabName.text = id == null
          ? ''
          : tabs.firstWhere((tab) => tab.id == id).name;
      _tabName.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _tabName.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabNameFocus.requestFocus();
    });
  }

  void _submitTabName(List<LauncherTab> tabs) {
    final id = _renaming;
    if (id == null) return;
    final name = _tabName.text;
    final problem = checkTabName(tabs, name, exceptId: id.isEmpty ? null : id);
    if (problem == TabNameProblem.duplicate) {
      setState(() => _tabNameProblem = problem);
      return;
    }
    if (problem == null) {
      if (id.isEmpty) {
        final created = TabEdits.create(
          tabs,
          name,
          reserved: TabJournal.read(
            LauncherOptions.tabJournal.read(ref.read(shellSettingsProvider)),
          ).records.map((r) => r.tab).toList(),
        );
        if (created != null) _saveTabs(created.$1);
      } else {
        final next = TabEdits.rename(tabs, id, name);
        if (next != null) _saveTabs(next);
      }
    }
    setState(() => _renaming = null);
    _closeFocus.requestFocus();
  }

  void _deleteTabHere(List<LauncherTab> tabs, String id) =>
      widget.onDeleteTab(id);

  double get _editHeight {
    final style = context.shellTheme.text.base;
    return math.max(
      40,
      MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
              (style.height ?? 1.4) +
          16,
    );
  }

  Widget _tabNameField(List<LauncherTab> tabs) {
    final colors = context.shellColors;
    final tabStrings = TabStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          textField: true,
          label: tabStrings.tabName,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tabNameFocus.requestFocus,
            child: _FieldFrame(
              frameKey: const ValueKey('frame-config-tab-name'),
              focusNode: _tabNameFocus,
              height: _editHeight,
              horizontalPadding: 12,
              error: _tabNameProblem == TabNameProblem.duplicate,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  if (_tabName.text.isEmpty)
                    IgnorePointer(
                      child: Text(
                        tabStrings.tabName,
                        style: TextStyle(
                          color: colors.textPrimary.withValues(alpha: .6),
                        ),
                      ),
                    ),
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): () {
                        setState(() => _renaming = null);
                        _closeFocus.requestFocus();
                      },
                    },
                    child: EditableText(
                      key: const ValueKey<String>('config-tab-name'),
                      controller: _tabName,
                      focusNode: _tabNameFocus,
                      mouseCursor: _LauncherScope.of(context)
                          .launcher
                          .textCursor,
                      maxLines: 1,
                      style: context.shellTheme.text.base,
                      cursorColor: ShellTheme.of(context).accentPalette.primary,
                      backgroundCursorColor: colors.textPrimary,
                      inputFormatters: [
                        ..._noControlCharacters,
                        LengthLimitingTextInputFormatter(maximumTabName),
                      ],
                      onChanged: (_) => setState(() => _tabNameProblem = null),
                      onSubmitted: (_) => _submitTabName(tabs),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_tabNameProblem == TabNameProblem.duplicate)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tabStrings.validationError(tabStrings.duplicate),
              key: const ValueKey<String>('config-tab-name-error'),
              style: TextStyle(color: colors.performanceBad, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _tabsTab() {
    final strings = _strings;
    final tabStrings = TabStrings.of(context);
    final prefs = LauncherPrefs.watch(ref);
    final tabs = prefs.tabs;
    final colors = context.shellColors;
    final installed = {for (final app in widget.apps) app.id};
    int count(LauncherTab tab) => (tab.isFavorites ? prefs.favorites : tab.apps)
        .where(installed.contains)
        .length;
    final forced = !TabEdits.hasFavorites(tabs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tabs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              tabStrings.noTabs,
              style: TextStyle(color: colors.textPrimary, fontSize: 13),
            ),
          ),
        for (var index = 0; index < tabs.length; index += 1)
          _ReorderRow(
            key: ValueKey('tab-drag-${tabs[index].id}'),
            index: index,
            count: tabs.length,
            height: _renaming == tabs[index].id
                ? _editHeight +
                      (_tabNameProblem == null
                          ? 0
                          : MediaQuery.textScalerOf(context).scale(16) * 2 + 8)
                : _editHeight,
            onMove: (to) => _saveTabs(TabEdits.moveTo(tabs, index, to)),
            child: SizedBox(
              key: ValueKey<String>('tab-row-${tabs[index].id}'),
              height: _renaming == tabs[index].id
                  ? _editHeight +
                        (_tabNameProblem == null
                            ? 0
                            : MediaQuery.textScalerOf(context).scale(16) * 2 +
                                  8)
                  : _editHeight,
              child: Row(
                children: [
                  Icon(
                    Icons.drag_indicator_rounded,
                    size: 18,
                    color: colors.textPrimary.withValues(alpha: .6),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _renaming == tabs[index].id
                        ? _tabNameField(tabs)
                        : _Pressable(
                            key: ValueKey<String>('tab-name-${tabs[index].id}'),
                            label:
                                '${tabStrings.rename} '
                                '${tabStrings.nameOf(tabs[index])}',
                            onPressed: () => _nameTab(tabs[index].id, tabs),
                            child: Text(
                              tabStrings.nameOf(tabs[index]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tabStrings.appCount(count(tabs[index])),
                    style: TextStyle(color: colors.textPrimary, fontSize: 12),
                  ),
                  _IconButton(
                    key: ValueKey<String>('tab-delete-${tabs[index].id}'),
                    icon: Icons.delete_outline_rounded,
                    label: tabStrings.deleteTab,
                    onPressed: () => _deleteTabHere(tabs, tabs[index].id),
                  ),
                ],
              ),
            ),
          ),
        if (_renaming == '') ...[
          const SizedBox(height: 4),
          _tabNameField(tabs),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (tabs.length < maximumTabs)
              _Pressable(
                key: const ValueKey<String>('config-new-tab'),
                label: tabStrings.newTab,
                onPressed: () => _nameTab(null, tabs),
                child: Text(tabStrings.newTab),
              ),
          ],
        ),
        _restoreList(tabs),
        _switchRow(
          tabStrings.showTabBar,
          LauncherOptions.showTabBar,
          prefs.showTabBar,
        ),
        _row(
          tabStrings.favoritesFirst,
          _Segmented(
            label: tabStrings.favoritesFirst,
            choices: {'on': strings.on, 'off': strings.off},
            value: prefs.favoritesFirstInAll ? 'on' : 'off',
            onChanged: forced
                ? null
                : (choice) =>
                      _option(LauncherOptions.favoritesFirst, choice == 'on'),
          ),
        ),
        if (forced) _note(tabStrings.favoritesFirstForced),
        _heading(strings.favoritesTab),
        _favoritesTab(),
      ],
    );
  }

  /// One "Restore Favorites" button while the deleted Favorites tab is
  /// recoverable; deleted custom tabs are not offered here.
  Widget _restoreList(List<LauncherTab> tabs) {
    final strings = TabStrings.of(context);
    final record = TabJournal.read(watchOption(ref, LauncherOptions.tabJournal))
        .favorites(tabs);
    if (record == null) return const SizedBox.shrink();
    final full = tabs.length >= maximumTabs;
    final label = strings.restoreFavorites;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        if (full) _note(strings.restoreLimit),
        _Pressable(
          key: const ValueKey<String>('config-restore-favorites'),
          label: full ? '$label. ${strings.restoreLimit}' : label,
          onPressed: full ? null : () => widget.onRestoreTab(record.key),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.restore, color: context.shellColors.textSecondary),
              const SizedBox(width: 8),
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _favoritesTab() {
    final strings = _strings;
    final favorites = LauncherPrefs.watch(ref).favorites;
    final colors = context.shellColors;
    final byId = {for (final app in widget.apps) app.id: app};
    final full = favorites.length >= maximumFavorites;
    final candidates = _adding
        ? searchApps(
            widget.apps.where((app) => !favorites.contains(app.id)),
            _filter.text,
          ).take(6).toList()
        : const <AppEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (favorites.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${strings.noFavorites} ${strings.favoritesHint}.',
              style: TextStyle(color: colors.textPrimary, fontSize: 13),
            ),
          ),
        for (var index = 0; index < favorites.length; index += 1)
          _ReorderRow(
            key: ValueKey('favorite-drag-${favorites[index]}'),
            index: index,
            count: favorites.length,
            height: 36,
            onMove: (to) {
              final next = [...favorites];
              final id = next.removeAt(index);
              next.insert(to, id);
              widget.onFavorites(next);
            },
            child: _favoriteRow(favorites, index, byId[favorites[index]]),
          ),
        const SizedBox(height: 8),
        if (full)
          Text(
            strings.favoritesFull,
            style: TextStyle(color: colors.textPrimary, fontSize: 12),
          )
        else if (!_adding)
          Align(
            alignment: Alignment.centerLeft,
            child: _Pressable(
              key: const ValueKey<String>('add-favorite'),
              label: strings.addApp,
              onPressed: () {
                setState(() => _adding = true);
                _filterFocus.requestFocus();
              },
              child: Text(strings.addApp),
            ),
          )
        else ...[
          Semantics(
            textField: true,
            label: strings.filterApps,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _filterFocus.requestFocus,
              child: _FieldFrame(
                frameKey: const ValueKey('frame-favorite-filter'),
                focusNode: _filterFocus,
                height: _editHeight,
                horizontalPadding: 12,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    if (_filter.text.isEmpty)
                      IgnorePointer(
                        child: Text(
                          strings.filterApps,
                          style: TextStyle(color: colors.textPrimary),
                        ),
                      ),
                    EditableText(
                      key: const ValueKey<String>('favorite-filter'),
                      controller: _filter,
                      focusNode: _filterFocus,
                      mouseCursor: _LauncherScope.of(context)
                          .launcher
                          .textCursor,
                      maxLines: 1,
                      style: context.shellTheme.text.base,
                      cursorColor: ShellTheme.of(context).accentPalette.primary,
                      backgroundCursorColor: colors.textPrimary,
                      inputFormatters: _noControlCharacters,
                      onSubmitted: (_) {
                        if (candidates.isNotEmpty) {
                          _add(favorites, candidates.first);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          for (final app in candidates)
            _Pressable(
              key: ValueKey<String>('add-${app.id}'),
              label: '${strings.addApp} ${app.name}',
              onPressed: () => _add(favorites, app),
              child: Row(
                children: [
                  _AppIcon(id: app.id, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  void _add(List<String> favorites, AppEntry app) {
    widget.onFavorites(favoritesCodec.toggle(favorites, app.id));
    _filter.clear();
    setState(() => _adding = false);
  }

  Widget _favoriteRow(List<String> favorites, int index, AppEntry? app) {
    final strings = _strings;
    final colors = context.shellColors;
    final id = favorites[index];
    final installed = app != null;
    return SizedBox(
      key: ValueKey<String>('favorite-$id'),
      height: 36,
      child: Row(
        children: [
          Opacity(
            opacity: installed ? 1 : 0.4,
            child: installed
                ? _AppIcon(id: id, size: 20)
                : const SizedBox.square(dimension: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              installed ? app.name : '$id (${strings.notInstalled})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: installed ? colors.textPrimary : colors.textPrimary,
              ),
            ),
          ),
          _IconButton(
            icon: Icons.arrow_upward_rounded,
            label: '${strings.moveUp} $id',
            onPressed: index == 0
                ? null
                : () => widget.onFavorites(
                    favoritesCodec.move(favorites, index, -1),
                  ),
          ),
          _IconButton(
            icon: Icons.arrow_downward_rounded,
            label: '${strings.moveDown} $id',
            onPressed: index == favorites.length - 1
                ? null
                : () => widget.onFavorites(
                    favoritesCodec.move(favorites, index, 1),
                  ),
          ),
          _IconButton(
            icon: Icons.close_rounded,
            label: '${strings.remove} $id',
            onPressed: () =>
                widget.onFavorites([...favorites]..removeAt(index)),
          ),
        ],
      ),
    );
  }
}

/// The frame of a one-line text editor in Settings. The outline follows
/// [focusNode]: a 2px accent ring only while focused, a quiet hairline
/// otherwise, and the error token while [error]. The outline is painted
/// over a fixed padding, so focus changes never move the bounds or the text.
class _FieldFrame extends StatelessWidget {
  const _FieldFrame({
    required this.frameKey,
    required this.focusNode,
    required this.height,
    required this.horizontalPadding,
    required this.child,
    this.width,
    this.error = false,
  });

  /// Stroke slot reserved inside the frame for the widest outline.
  static const double ring = 2;

  final Key frameKey;
  final FocusNode focusNode;
  final double height;
  final double? width;
  final double horizontalPadding;
  final bool error;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: focusNode,
    child: child,
    builder: (context, child) {
      final colors = context.shellColors;
      final focused = focusNode.hasFocus;
      final Color color;
      final double stroke;
      if (error) {
        color = colors.performanceBad;
        stroke = ring;
      } else if (focused) {
        color = ShellTheme.of(context).accentPalette.primary;
        stroke = ring;
      } else {
        color = colors.hairline;
        stroke = 1;
      }
      return Container(
        key: frameKey,
        width: width,
        height: height,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        alignment: Alignment.centerLeft,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color, width: stroke),
        ),
        child: child,
      );
    },
  );
}
