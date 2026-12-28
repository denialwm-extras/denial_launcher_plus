import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/models.dart'
    show ShellPopupAnchor, ShellPopupPlacement;
import 'package:denial_flutter_sdk/effects.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/plugin_settings.dart';
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'model/catalog.dart';
import 'model/layout.dart';
import 'model/motion.dart';
import 'model/presets.dart';
import 'model/tabs.dart';
import 'model/tab_journal.dart';
import 'old_names.dart';
import 'options.dart';
import 'placement.dart';
import 'strings.dart';

part 'config_card.dart';
part 'presets_control.dart';
part 'icon_motion.dart';
part 'session_controls.dart';
part 'controls.dart';
part 'grid_layout.dart';
part 'item_menu.dart';
part 'rofi_layout.dart';
part 'tab_strip.dart';

/// Keys tests and the README refer to.
abstract final class LauncherPlusKeys {
  static const searchField = ValueKey<String>('launcher-plus-search');
  static const gear = ValueKey<String>('launcher-plus-gear');
  static const configCard = ValueKey<String>('launcher-plus-config');
  static const matchCount = ValueKey<String>('launcher-plus-count');
  static const itemMenu = ValueKey<String>('launcher-plus-menu');
  static const content = ValueKey<String>('launcher-plus-content');
  static const stageBackdrop = ValueKey<String>('launcher-plus-stage');
  static ValueKey<String> item(String id) =>
      ValueKey<String>('launcher-plus-item-$id');
}

/// Launcher+: one model, two layouts (the app grid and the Rofi list), and a
/// settings card inside the panel.
class LauncherPlus extends ConsumerStatefulWidget {
  const LauncherPlus({super.key, required this.launcher});

  final LauncherContext launcher;

  @override
  ConsumerState<LauncherPlus> createState() => LauncherPlusState();
}

enum _MenuKind { app, tab, strip }

/// What the right-click menu is open on: an app, a tab, or the strip.
final class _MenuTarget {
  const _MenuTarget({
    this.kind = _MenuKind.app,
    this.app,
    this.installed = false,
    this.tabId,
    this.submenu = false,
    required this.position,
  });

  final _MenuKind kind;
  final AppEntry? app;

  /// A desktop app (not a plugin result), so it can be a favorite or hidden.
  final bool installed;

  /// The tab of a tab menu.
  final String? tabId;

  /// The app menu shows its "Tabs" submenu.
  final bool submenu;

  /// Top left of the menu, in the panel's coordinates.
  final Offset position;

  _MenuTarget copyWith({bool? submenu, Offset? position}) => _MenuTarget(
    kind: kind,
    app: app,
    installed: installed,
    tabId: tabId,
    submenu: submenu ?? this.submenu,
    position: position ?? this.position,
  );
}

enum _BodyMotion { search, mode }

/// Public so tests can read the selection; not part of any contract.
class LauncherPlusState extends ConsumerState<LauncherPlus>
    with TickerProviderStateMixin {
  late final OldNames _oldNames;
  late final TextEditingController _query;
  final ScrollController _scroll = ScrollController();
  final PageController _pages = PageController();
  final GlobalKey _panelKey = GlobalKey(debugLabel: 'launcher-plus-panel');

  /// 0 = content hidden, 1 = shown. Runs on open and on close.
  late final AnimationController _entrance;
  late final AnimationController _iconsOpen;

  /// Search tween and mode cross-fade of the list below the search bar.
  late final AnimationController _body;
  late final AnimationController _pulse;
  List<({AppEntry app, Rect rect, bool rofi})> _exits = [];
  ProviderSubscription<ShellSettingsSyncStatus>? _syncSubscription;
  ProviderSubscription<String>? _modeSubscription;

  String _lastQuery = '';
  int _selected = 0;
  String? _pendingSelectionId;
  List<AppEntry> _results = const [];
  bool _configOpen = false;

  /// The tab on screen: [allTabId] or a stored tab's ID.
  String _tabId = allTabId;
  List<LauncherTab> _tabs = TabsCodec.defaults;
  _TabEditing? _tabEdit;
  _Notice? _notice;
  Timer? _noticeTimer;
  ({String text, Offset position})? _tooltip;
  int _configTab = 0;
  AppCategory _category = AppCategory.all;
  _MenuTarget? _menu;
  int _menuIndex = 0;
  String? _pulsingId;
  bool _closing = false;
  OpenStyle _entranceStyle = OpenStyle.none;
  _BodyMotion _bodyMotion = _BodyMotion.search;

  /// The automatic first fit ran (or was not needed) for this panel.
  bool _fitChecked = false;

  List<LauncherApplication>? _sourceApps;
  List<AppEntry> _apps = const [];
  Set<String> _catalogIds = const {};

  // What the last build showed, for the keyboard handlers.
  List<LauncherItem> _items = const [];
  List<int> _rowLengths = const [];
  LauncherMode _mode = LauncherMode.grid;
  int _columns = 1;
  double _rowExtent = 0;
  double _gridGap = 16;
  double _rofiExtent = 40;
  double _catalogTop = 0;
  int _topCount = 0;
  bool _paged = false;
  int _perPage = 0;
  MotionPlan _motion = MotionPlan(const MotionPrefs(), systemReduced: false);
  bool _pluginResults = true;
  bool _rememberQuery = false;
  final Map<int, BuildContext> _anchors = {};

  /// True from a scroll event until [MotionTimes.scrollSettle] after the
  /// last one. Hover effects and icon effects stay off meanwhile, so tiles
  /// passing under a still pointer never react.
  final ValueNotifier<bool> _scrolling = ValueNotifier(false);
  bool _iconFirstFrame = false;
  Timer? _scrollSettle;

  /// Whether hover effects are paused by a scroll, for tests.
  bool get scrolling => _scrolling.value;

  /// The selected item, for tests.
  String? get selectedId => _items.isEmpty
      ? null
      : _items[_selected.clamp(0, _items.length - 1)].app.id;

  bool get configOpen => _configOpen;

  bool get menuOpen => _menu != null;

  /// The tab on screen, for tests.
  String get tabId => _tabId;

  /// A tab name is being typed, for tests.
  bool get editingTab => _tabEdit != null;

  /// The grid page on screen in "Pages" mode, for tests.
  int get page => _pages.hasClients ? (_pages.page ?? 0).round() : 0;

  @override
  void initState() {
    super.initState();
    _oldNames = OldNames(ProviderScope.containerOf(context, listen: false));
    _query = TextEditingController()..addListener(_queryChanged);
    _entrance = AnimationController(vsync: this, value: 1);
    _iconsOpen = AnimationController(vsync: this, value: 1);
    _body = AnimationController(vsync: this, value: 1)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _exits.isNotEmpty &&
            mounted) {
          setState(() => _exits = []);
        }
      });
    _pulse = AnimationController(vsync: this);
    _syncSubscription = ref.listenManual(shellSettingsSyncStatusProvider, (
      previous,
      next,
    ) {
      if (next.phase == ShellSettingsSyncPhase.ready) _scheduleFirstFit();
    });
    _modeSubscription = ref.listenManual(
      shellSettingsProvider.select(LauncherOptions.mode.read),
      (previous, next) {
        if (previous != next) _playBody(_BodyMotion.mode);
      },
    );
    if (widget.launcher.visible) {
      _entrance.value = 0;
      // The first build sets the motion options; play after it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.launcher.visible) _playOpen();
      });
      _scheduleFirstFit();
    }
  }

  @override
  void dispose() {
    _oldNames.close();
    _syncSubscription?.close();
    _modeSubscription?.close();
    _query
      ..removeListener(_queryChanged)
      ..dispose();
    _scroll.dispose();
    _pages.dispose();
    _entrance.dispose();
    _iconsOpen.dispose();
    _body.dispose();
    _pulse.dispose();
    _scrollSettle?.cancel();
    _scrolling.dispose();
    _noticeTimer?.cancel();
    _tabEdit?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LauncherPlus oldWidget) {
    super.didUpdateWidget(oldWidget);
    final launcher = widget.launcher;
    if (oldWidget.launcher.searchFocusNode != launcher.searchFocusNode &&
        launcher.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) launcher.searchFocusNode.requestFocus();
      });
    }
    if (!oldWidget.launcher.visible && launcher.visible) {
      // Prepare a clean launcher on open, not on close, so the panel keeps
      // its content while it fades out.
      _selected = 0;
      _configOpen = false;
      _menu = null;
      _endTabEdit();
      _category = AppCategory.all;
      if (!_rememberQuery && _query.text.isNotEmpty) _query.clear();
      _jumpToTop();
      _playOpen();
      _scheduleFirstFit();
    } else if (oldWidget.launcher.visible && !launcher.visible) {
      _menu = null;
      _cancelPulse();
      _playClose();
    }
  }

  // ---- First fit ---------------------------------------------------------

  /// On the first visible open, writes the panel size for the current mode
  /// once, after the frame and never during a build. It waits until
  /// Denial's settings are loaded, so the defaults are never saved as the
  /// original placement.
  void _scheduleFirstFit() {
    if (_fitChecked) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _fitChecked || !widget.launcher.visible) return;
      final phase = ref.read(shellSettingsSyncStatusProvider).phase;
      if (phase != ShellSettingsSyncPhase.ready) return;
      _oldNames.copy();
      migrateIconMotion(ref);
      _fitChecked = true;
      if (needsFirstFit(ref.read(shellSettingsProvider), phase)) {
        applyPlacement(ref);
      }
    });
  }

  // ---- Motion ------------------------------------------------------------

  /// On the Rise stage, Auto means rising from the bottom.
  OpenStyle _onStage(OpenStyle resolved, OpenStyle chosen) {
    final rise =
        PositionChoice.parse(
          LauncherOptions.position.read(ref.read(shellSettingsProvider)),
        ) ==
        PositionChoice.rise;
    return rise && chosen == OpenStyle.auto && resolved != OpenStyle.none
        ? OpenStyle.slideUp
        : resolved;
  }

  OpenStyle _withDirection(OpenStyle style) =>
      style == OpenStyle.slideUp &&
          LauncherOptions.slideDirection.read(
                ref.read(shellSettingsProvider),
              ) ==
              'down'
      ? OpenStyle.slideDown
      : style;

  /// The close never outlasts the host's own close of the launcher box
  /// (fade on Center, slide on the edges, scaled by Denial's animation
  /// speed), so the content has finished before the box is gone.
  Duration _closeDuration() {
    if (_motion.reduced) return Duration.zero;
    final anchor = ref
        .read(shellSettingsProvider)
        .overlays
        .placementFor(ShellOverlaySurface.launcher)
        .anchor;
    final hostBase = anchor == ShellPopupAnchor.center
        ? Motion.desktopPanelFadeClose
        : Motion.desktopPanelClose;
    final host = Duration(
      microseconds: (hostBase.inMicroseconds * _motion.hostScale).floor(),
    );
    final own = _motion.close;
    return own < host ? own : host;
  }

  /// The controller value that shows progress [t] on [curve]; used when the
  /// entrance turns around midway, so the content continues from where it is.
  static double _valueFor(double t, double Function(double) curve) {
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 40; i++) {
      final mid = (low + high) / 2;
      if (curve(mid) < t) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return high;
  }

  void _playOpen() {
    if (_motion.reduced ||
        !LauncherOptions.animateIcons.read(ref.read(shellSettingsProvider))) {
      _iconsOpen.value = 1;
    } else {
      _iconsOpen.duration = _motion.openTotal;
      // Icons built until the end of the next frame belong to the first
      // screen of the open; rows built after it appear static.
      _iconFirstFrame = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _iconFirstFrame = false;
      });
      SchedulerBinding.instance.ensureVisualUpdate();
      unawaited(_iconsOpen.forward(from: 0));
    }
    final style = _withDirection(
      _onStage(_motion.openStyle(_mode), _motion.prefs.openStyle),
    );
    final wasClosing = _closing;
    final shown = _entranceT();
    _closing = false;
    _entranceStyle = style;
    if (style == OpenStyle.none && !_motion.stagger) {
      _entrance.value = 1;
      return;
    }
    _entrance.duration = _motion.openTotal;
    // Reopened during a close: continue from the current pose, no jump.
    final from = wasClosing && _entrance.isAnimating
        ? _valueFor(shown, _openCurve)
        : 0.0;
    unawaited(_entrance.forward(from: from));
  }

  void _playClose() {
    final style = _withDirection(
      _onStage(_motion.closeStyle(_mode), _motion.prefs.closeStyle),
    );
    final opening = !_closing && _entrance.isAnimating;
    final shown = _entranceT();
    // The outline goes from the first frame of every close.
    _closing = true;
    if (style == OpenStyle.none) {
      _entrance.stop();
      _entrance.value = 1;
      return;
    }
    _entranceStyle = style;
    _entrance.reverseDuration = _closeDuration();
    // Closed during the opening: turn around from the current pose.
    final from = opening ? _valueFor(shown, _closeCurve) : 1.0;
    unawaited(_entrance.reverse(from: from));
  }

  void _playBody(_BodyMotion motion) {
    if (!widget.launcher.visible || !_entrance.isCompleted || _configOpen) {
      return;
    }
    final panel = _panelKey.currentContext?.findRenderObject();
    if (panel is RenderBox && panel.hasSize) {
      final ghosts = <({AppEntry app, Rect rect, bool rofi})>[];
      for (final entry in _anchors.entries) {
        if (entry.key >= _items.length) continue;
        final box = entry.value.findRenderObject();
        if (box is! RenderBox || !box.hasSize || !box.attached) continue;
        final rect = box.localToGlobal(Offset.zero, ancestor: panel) & box.size;
        if ((Offset.zero & panel.size).contains(rect.topLeft) &&
            (Offset.zero & panel.size).contains(rect.bottomRight)) {
          ghosts.add((
            app: _items[entry.key].app,
            rect: rect,
            rofi: _mode == LauncherMode.rofi,
          ));
        }
      }
      _exits = ghosts;
    }
    final duration = motion == _BodyMotion.mode
        ? _motion.modeSwitch
        : _motion.search;
    if (duration == Duration.zero) return;
    _bodyMotion = motion;
    _body.duration = duration;
    unawaited(_body.forward(from: 0));
  }

  void _cancelPulse() {
    _pulsingId = null;
    _pulse.stop();
  }

  // ---- Data --------------------------------------------------------------

  void _queryChanged() {
    final text = _query.text;
    if (text == _lastQuery) return;
    _pendingSelectionId = selectedId;
    _lastQuery = text;
    if (normalizeQuery(text).isNotEmpty) _category = AppCategory.all;
    setState(() {
      _selected = 0;
      _results = const [];
      _menu = null;
    });
    _jumpToTop();
    _playBody(_BodyMotion.search);
    if (_pluginResults && normalizeQuery(text).isNotEmpty) {
      unawaited(_search(text));
    }
  }

  /// Adds what launcher source plugins find after the matching apps.
  Future<void> _search(String text) async {
    final found = await widget.launcher.search(text);
    if (!mounted || text != _lastQuery || found.isEmpty) return;
    setState(() => _results = [for (final app in found) _entryOf(app)]);
  }

  static AppEntry _entryOf(LauncherApplication app) =>
      AppEntry(id: app.id, name: app.name, searchableText: app.searchableText);

  List<AppEntry> _resolveApps() {
    final source = widget.launcher.applications;
    if (!identical(source, _sourceApps)) {
      _sourceApps = source;
      _apps = List.unmodifiable(source.map(_entryOf));
      _catalogIds = {for (final app in source) app.id};
    }
    return _apps;
  }

  void _jumpToTop() {
    if (_scroll.hasClients && _scroll.offset != 0) _scroll.jumpTo(0);
    if (_pages.hasClients && (_pages.page ?? 0) != 0) _pages.jumpToPage(0);
  }

  // ---- Keyboard ----------------------------------------------------------

  void _escape() {
    if (ref.read(sessionPowerProvider).confirmationAction != null) {
      ref.read(sessionPowerProvider.notifier).cancelConfirmation();
      _restoreSearchFocus();
      return;
    }
    if (_tabEdit != null) {
      _cancelTabName();
    } else if (_menu != null) {
      _closeMenu();
    } else if (_configOpen) {
      _closeConfig();
    } else if (_query.text.isNotEmpty) {
      _query.clear();
      widget.launcher.searchFocusNode.requestFocus();
    } else {
      widget.launcher.onDismiss();
    }
  }

  void _select(int index) {
    if (_items.isEmpty) return;
    setState(() => _selected = index.clamp(0, _items.length - 1));
    _reveal();
  }

  void _moveBy(int delta) => _select(moveBy(_items.length, _selected, delta));

  void _moveRow(int direction) {
    if (_mode == LauncherMode.rofi) return _moveBy(direction);
    _select(moveVertically(_rowLengths, _selected, direction));
  }

  void _moveEdge({required bool end}) =>
      _select(edgeOf(_items.length, end: end));

  /// PgUp / PgDn: a grid page (or a screen of rows) or 8 Rofi rows.
  void _movePage(int direction) {
    final int size;
    if (_mode == LauncherMode.rofi) {
      size = rofiSectionLimit;
    } else if (_paged && _perPage > 0) {
      size = _perPage;
    } else {
      final viewport = _scroll.hasClients
          ? _scroll.position.viewportDimension
          : 0.0;
      size = _columns * rowsThatFit(viewport, _rowExtent, _gridGap);
    }
    _select(moveByPage(_items.length, _selected, size, direction));
  }

  /// Enter in the search field: the menu item, or the selected app.
  void _submit() {
    if (_menu != null) return _activateMenu();
    _launchSelected();
  }

  void _launchSelected() {
    if (_items.isEmpty) return;
    _launch(_items[_selected.clamp(0, _items.length - 1)].app.id);
  }

  /// Launches [id], after a short pulse of its icon when that is on. The
  /// host closes the launcher after every launch.
  void _launch(String id) {
    if (_pulsingId != null ||
        _configOpen ||
        ref.read(sessionPowerProvider).confirmationAction != null) {
      return;
    }
    final duration = _motion.pulse;
    if (duration > Duration.zero) {
      setState(() => _pulsingId = id);
      _pulse.duration = duration;
      _pulse.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted && _pulsingId == id) setState(() => _pulsingId = null);
      });
    }
    widget.launcher.onLaunch(id);
  }

  void _showTooltip(String id, BuildContext ctx, bool show) {
    final name = _apps.where((app) => app.id == id).firstOrNull?.name ?? id;
    _showTextTooltip('$name\n$id', ctx, show);
  }

  void _showTextTooltip(String text, BuildContext ctx, bool show) {
    if (!mounted) return;
    if (!show) {
      if (_tooltip != null) setState(() => _tooltip = null);
      return;
    }
    if (_configOpen ||
        !LauncherOptions.tooltips.read(ref.read(shellSettingsProvider))) {
      return;
    }
    final panel = _panelKey.currentContext?.findRenderObject();
    final box = ctx.findRenderObject();
    if (panel is! RenderBox || box is! RenderBox || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero, ancestor: panel);
    setState(
      () => _tooltip = (
        text: text,
        position: Offset(
          origin.dx.clamp(8, math.max(8, panel.size.width - 232)),
          (origin.dy + box.size.height + 4).clamp(
            8,
            math.max(8, panel.size.height - 72),
          ),
        ),
      ),
    );
  }

  void _toggleMode() {
    applyLayoutChange(ref, {LauncherOptions.mode.id: _mode.other.value});
    setState(() {
      _selected = 0;
      _menu = null;
    });
    _jumpToTop();
  }

  void _toggleFavorite() {
    final id = selectedId;
    if (id != null) _toggleFavoriteOf(id);
  }

  void _toggleFavoriteOf(String id) {
    if (!_catalogIds.contains(id)) return;
    final favorites = LauncherPrefs.favoritesOf(
      ref.read(shellSettingsProvider),
    );
    _playBody(_BodyMotion.search);
    _saveFavorites(favoritesCodec.toggle(favorites, id));
  }

  void _saveFavorites(List<String> favorites) {
    _pendingSelectionId = selectedId;
    ref
        .read(shellSettingsProvider.notifier)
        .setPluginOption(
          LauncherOptions.favorites.id,
          favoritesCodec.encode(favorites),
        );
  }

  /// Ctrl+Shift+arrow: swaps the selected favorite with its neighbor.
  void _reorderFavorite(int delta) {
    if (_items.isEmpty) return;
    final tab = _tabById(_tabId);
    if (tab != null && !tab.isFavorites) {
      final index = tab.apps.indexOf(selectedId ?? '');
      final target = index + delta;
      if (index < 0 || target < 0 || target >= tab.apps.length) return;
      final apps = [...tab.apps]..insert(target, tab.apps[index]);
      apps.removeAt(index < target ? index : index + 1);
      _saveTabs([
        for (final other in _readTabs())
          other.id == tab.id ? other.copyWith(apps: apps) : other,
      ]);
      return;
    }
    final favorites = LauncherPrefs.favoritesOf(
      ref.read(shellSettingsProvider),
    );
    final index = favorites.indexOf(selectedId ?? '');
    if (index < 0) return;
    _saveFavorites(favoritesCodec.move(favorites, index, delta));
  }

  void _hide(String id) {
    if (!_catalogIds.contains(id)) return;
    final hidden = LauncherPrefs.hiddenOf(ref.read(shellSettingsProvider));
    if (hidden.contains(id) || hidden.length >= maximumHidden) return;
    _saveHidden([...hidden, id]);
  }

  void _saveHidden(List<String> hidden) {
    ref
        .read(shellSettingsProvider.notifier)
        .setPluginOption(LauncherOptions.hidden.id, hiddenCodec.encode(hidden));
  }

  void _setCategory(AppCategory category) {
    setState(() {
      if (_motion.prefs.page) _playBody(_BodyMotion.search);
      _category = category;
      _selected = 0;
    });
    _jumpToTop();
  }

  void _toggleConfig() => _configOpen ? _closeConfig() : _openConfig();

  void _openConfig() => setState(() {
    _configOpen = true;
    _menu = null;
  });

  void _restoreSearchFocus() {
    // ExcludeFocus is lifted by the next build. Requests before that build
    // are correctly rejected, so restore only after the barrier is gone.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !_configOpen &&
          widget.launcher.visible &&
          ref.read(sessionPowerProvider).confirmationAction == null) {
        widget.launcher.searchFocusNode.requestFocus();
      }
    });
  }

  void _closeConfig() {
    ref.read(launcherPreviewProvider.notifier).clear();
    setState(() => _configOpen = false);
    _restoreSearchFocus();
  }

  // ---- Tabs --------------------------------------------------------------

  /// The strip shows (grid, Show tab bar on, at least one tab); set by build.
  bool _stripShown = false;
  String? _restoringRecord;
  TabJournal _journal() => TabJournal.read(
    LauncherOptions.tabJournal.read(ref.read(shellSettingsProvider)),
  );
  DeletedTab? _deletedFavorites() => _journal().favorites(_readTabs());

  List<LauncherTab> _readTabs() =>
      LauncherPrefs.tabsOf(ref.read(shellSettingsProvider));

  /// Writes the tabs. A read never writes, so a broken stored value stays
  /// as it was until the person changes a tab.
  void _saveTabs(List<LauncherTab> tabs) {
    _pendingSelectionId = selectedId;
    ref
        .read(shellSettingsProvider.notifier)
        .setPluginOption(LauncherOptions.tabs.id, TabsCodec.encode(tabs));
  }

  LauncherTab? _tabById(String id) =>
      _tabs.where((tab) => tab.id == id).firstOrNull;

  void _selectTab(String id) {
    if (id == _tabId) return;
    setState(() {
      _endTabEdit();
      _tabId = id;
      _selected = 0;
      _menu = null;
    });
    _jumpToTop();
    _playBody(_BodyMotion.search);
  }

  void _showNotice(
    String text, {
    VoidCallback? onUndo,
    Duration duration = const Duration(seconds: 2),
    String actionLabel = 'Undo',
  }) {
    _noticeTimer?.cancel();
    setState(
      () => _notice = _Notice(
        text: text,
        actionLabel: actionLabel == 'Undo'
            ? TabStrings.of(context).undo
            : actionLabel,
        onUndo: onUndo == null
            ? null
            : () {
                _clearNotice();
                onUndo();
              },
      ),
    );
    _noticeTimer = Timer(duration, _clearNotice);
  }

  void _clearNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    if (mounted && _notice != null) setState(() => _notice = null);
  }

  /// Opens the name field: in the strip for a new tab or a rename, over the
  /// panel at [position] for "Add to new tab…".
  void _startTabName({
    String? renameId,
    String? addApp,
    bool floating = false,
    Offset position = Offset.zero,
  }) {
    final text = renameId == null ? '' : (_tabById(renameId)?.name ?? '');
    setState(() {
      _endTabEdit();
      _menu = null;
      _tabEdit = _TabEditing(
        renameId: renameId,
        addApp: addApp,
        floating: floating || !_stripShown,
        position: position,
        text: text,
      );
    });
  }

  /// Drops the field; call inside setState.
  void _endTabEdit() {
    final edit = _tabEdit;
    if (edit == null) return;
    _tabEdit = null;
    // The field leaves the tree with the next frame; free it after.
    WidgetsBinding.instance.addPostFrameCallback((_) => edit.dispose());
  }

  /// Esc, a click elsewhere, or an empty name. [which] limits it to one
  /// field, so a late focus loss never closes a newer one.
  void _cancelTabName([_TabEditing? which]) {
    if (_tabEdit == null || (which != null && !identical(which, _tabEdit))) {
      return;
    }
    _restoringRecord = null;
    setState(_endTabEdit);
    _restoreSearchFocus();
  }

  void _submitTabName() {
    final edit = _tabEdit;
    if (edit == null) return;
    final name = edit.controller.text;
    final tabs = _readTabs();
    final problem = checkTabName(tabs, name, exceptId: edit.renameId);
    if (problem == TabNameProblem.empty) return _cancelTabName(edit);
    if (problem != null) {
      setState(() => edit.problem = problem);
      edit.focus.requestFocus();
      return;
    }
    if (_restoringRecord case final String key) {
      _cancelTabName(edit);
      _restoreDeleted(key, name: name);
      return;
    }
    final renameId = edit.renameId;
    if (renameId != null) {
      final next = TabEdits.rename(tabs, renameId, name);
      if (next != null) _saveTabs(next);
      return _cancelTabName(edit);
    }
    final created = TabEdits.create(
      tabs,
      name,
      apps: [?edit.addApp],
      reserved: _journal().records.map((r) => r.tab).toList(),
    );
    _cancelTabName(edit);
    if (created == null) return;
    final (next, tab) = created;
    _saveTabs(next);
    if (edit.addApp != null) {
      _showNotice(TabStrings.of(context).addedTo(tab.name));
    } else {
      // The new tab opens, empty, with the hint of what to do next.
      _tabs = next;
      _selectTab(tab.id);
    }
  }

  void _deleteTab(String id) {
    final journal = _journal();
    final rawTabs = LauncherOptions.tabs.read(ref.read(shellSettingsProvider));
    if (!TabsCodec.canEdit(rawTabs)) {
      _showNotice(TabStrings.of(context).invalidDelete);
      return;
    }
    if (!journal.valid) {
      _showNotice(TabStrings.of(context).invalidJournal);
      return;
    }
    final deleted = TabEdits.delete(_readTabs(), id);
    if (deleted == null) return;
    final (next, tab, index) = deleted;
    final updated = journal.delete(
      tab,
      index,
      DateTime.now().millisecondsSinceEpoch,
    );
    ref
        .read(shellSettingsProvider.notifier)
        .setPluginOption(LauncherOptions.tabJournal.id, updated.encode());
    _saveTabs(next);
    final record = updated.records.last;
    if (_tabId == id) {
      setState(() {
        _tabId = allTabId;
        _selected = 0;
      });
      _jumpToTop();
    }
    final strings = TabStrings.of(context);
    _showNotice(
      tab.isFavorites
          ? strings.favoritesDeleted
          : strings.deleted(strings.nameOf(tab)),
      duration: const Duration(seconds: 6),
      onUndo: () => _restoreDeleted(record.key, notify: false),
    );
  }

  void _moveTab(String id, int delta) =>
      _saveTabs(TabEdits.move(_readTabs(), id, delta));

  void _restoreDeleted(String key, {String? name, bool notify = true}) {
    final journal = _journal();
    final tabs = _readTabs();
    if (!TabsCodec.canEdit(
      LauncherOptions.tabs.read(ref.read(shellSettingsProvider)),
    )) {
      _showNotice(TabStrings.of(context).invalidRestore);
      return;
    }
    final record = journal
        .eligible(tabs)
        .where((r) => r.key == key)
        .firstOrNull;
    if (record == null) return;
    if (tabs.length >= maximumTabs) {
      _showNotice(TabStrings.of(context).restoreLimit);
      return;
    }
    final tab = record.tab.copyWith(name: name);
    if (checkTabName(tabs, tab.name) != null) {
      _showNotice(TabStrings.of(context).restoreConflict(tab.name));
      _restoringRecord = key;
      if (_configOpen) _closeConfig();
      _startTabName(floating: true);
      _tabEdit!.controller.text = tab.name;
      setState(() => _tabEdit!.problem = TabNameProblem.duplicate);
      return;
    }
    // Both synchronous setters feed the SDK's one debounced settings save.
    // No async gap: persistence observes the pair, and ID eligibility makes
    // repeated/late Undo activations harmless.
    _saveTabs([...tabs]..insert(record.index.clamp(0, tabs.length), tab));
    ref
        .read(shellSettingsProvider.notifier)
        .setPluginOption(
          LauncherOptions.tabJournal.id,
          journal.consume(key).encode(),
        );
    _restoringRecord = null;
    if (LauncherOptions.showTabBar.read(ref.read(shellSettingsProvider)) &&
        _mode == LauncherMode.grid) {
      _selectTab(tab.id);
    }
    if (notify) {
      _showNotice(
        TabStrings.of(context).restored(tab.name),
        onUndo: !_stripShown
            ? () {
                setState(() {
                  _configTab = 3;
                  _configOpen = true;
                });
              }
            : null,
        actionLabel: !_stripShown
            ? TabStrings.of(context).viewTabs
            : TabStrings.of(context).undo,
      );
    }
  }

  /// The one restore row: "Restore Favorites", only while the deleted
  /// Favorites tab is recoverable. Other deleted tabs are not offered.
  List<_MenuEntry> _recoveryEntries() {
    final record = _deletedFavorites();
    if (record == null) return [];
    final strings = TabStrings.of(context);
    final room = _readTabs().length < maximumTabs;
    return [
      _MenuEntry(
        id: 'restoreFavorites',
        label: room
            ? strings.restoreFavorites
            : '${strings.restoreFavorites}\n${strings.restoreLimit}',
        icon: Icons.restore_rounded,
        enabled: room,
        run: () => _restoreDeleted(record.key),
      ),
    ];
  }

  /// Adds [app] to the custom tab [tabId], or takes it out.
  void _toggleInTab(String tabId, String app) {
    if (!_catalogIds.contains(app)) return;
    final tabs = _readTabs();
    final tab = tabs.where((other) => other.id == tabId).firstOrNull;
    if (tab == null || tab.isFavorites) return;
    final had = tab.apps.contains(app);
    if (!had && tab.apps.length >= maximumTabApps) return;
    _playBody(_BodyMotion.search);
    _saveTabs(TabEdits.toggleApp(tabs, tabId, app));
    final strings = TabStrings.of(context);
    _showNotice(
      had ? strings.removedFrom(tab.name) : strings.addedTo(tab.name),
    );
  }

  // ---- Menus -------------------------------------------------------------

  /// The rows of [target]'s menu. The app menu grows with the custom tabs:
  /// one check row each up to [inlineTabRows], a "Tabs" submenu from then.
  List<_MenuEntry> _menuEntries(_MenuTarget target) {
    final strings = PlusStrings.of(context);
    final tabStrings = TabStrings.of(context);
    switch (target.kind) {
      case _MenuKind.tab:
        final id = target.tabId!;
        final index = _tabs.indexWhere((tab) => tab.id == id);
        return [
          _MenuEntry(
            id: 'rename',
            label: tabStrings.rename,
            icon: Icons.edit_outlined,
            run: () => _startTabName(renameId: id),
          ),
          if (index > 0)
            _MenuEntry(
              id: 'moveLeft',
              label: tabStrings.moveLeft,
              icon: Icons.chevron_left_rounded,
              run: () => _moveTab(id, -1),
            ),
          if (index >= 0 && index < _tabs.length - 1)
            _MenuEntry(
              id: 'moveRight',
              label: tabStrings.moveRight,
              icon: Icons.chevron_right_rounded,
              run: () => _moveTab(id, 1),
            ),
          _MenuEntry(
            id: 'deleteTab',
            label: tabStrings.deleteTab,
            icon: Icons.delete_outline_rounded,
            divider: true,
            run: () => _deleteTab(id),
          ),
          ..._recoveryEntries(),
        ];
      case _MenuKind.strip:
        return [
          if (_tabs.length < maximumTabs)
            _MenuEntry(
              id: 'newTab',
              label: tabStrings.newTab,
              icon: Icons.add_rounded,
              run: _startTabName,
            ),
          ..._recoveryEntries(),
        ];
      case _MenuKind.app:
        final app = target.app!;
        final open = _MenuEntry(
          id: 'launch',
          label: tabStrings.open,
          icon: Icons.open_in_new_rounded,
          run: () => _launch(app.id),
        );
        if (!target.installed) return [open];
        final custom = [
          for (final tab in _tabs)
            if (!tab.isFavorites) tab,
        ];
        List<_MenuEntry> tabRows({bool divider = false}) => [
          for (var i = 0; i < custom.length; i++)
            _MenuEntry(
              id: 'tab-${custom[i].id}',
              label: custom[i].name,
              checked: custom[i].apps.contains(app.id),
              divider: divider && i == 0,
              run: () => _toggleInTab(custom[i].id, app.id),
            ),
        ];
        if (target.submenu) {
          return [
            _MenuEntry(
              id: 'back',
              label: tabStrings.back,
              icon: Icons.chevron_left_rounded,
              keepOpen: true,
              run: () => _setSubmenu(false),
            ),
            ...tabRows(divider: true),
            ..._recoveryEntries(),
          ];
        }
        final current = _tabById(_tabId);
        final inCustom =
            current != null &&
            !current.isFavorites &&
            current.apps.contains(app.id);
        final favorite = LauncherPrefs.favoritesOf(
          ref.read(shellSettingsProvider),
        ).contains(app.id);
        return [
          open,
          if (inCustom)
            _MenuEntry(
              id: 'removeFromTab',
              label: tabStrings.removeFrom(current.name),
              icon: Icons.remove_circle_outline_rounded,
              divider: true,
              run: () => _toggleInTab(current.id, app.id),
            ),
          _MenuEntry(
            id: favorite ? 'removeFavorite' : 'addFavorite',
            label: favorite ? strings.removeFavorite : strings.addFavorite,
            icon: favorite ? Icons.star_rounded : Icons.star_outline_rounded,
            divider: !inCustom,
            run: () => _toggleFavoriteOf(app.id),
          ),
          if (custom.length > inlineTabRows || _deletedFavorites() != null)
            _MenuEntry(
              id: 'tabs',
              label: tabStrings.tabsMenu,
              icon: Icons.folder_outlined,
              submenu: true,
              keepOpen: true,
              run: () => _setSubmenu(true),
            )
          else
            ...tabRows(),
          if (_tabs.length < maximumTabs)
            _MenuEntry(
              id: 'newTabWith',
              label: tabStrings.addToNewTab,
              icon: Icons.add_rounded,
              run: () => _startTabName(
                addApp: app.id,
                floating: true,
                position: target.position,
              ),
            ),
          _MenuEntry(
            id: 'hide',
            label: strings.hideApp,
            icon: Icons.visibility_off_outlined,
            divider: true,
            run: () => _hide(app.id),
          ),
        ];
    }
  }

  void _setSubmenu(bool open) => setState(() {
    _menu = _menu?.copyWith(submenu: open);
    _menuIndex = 0;
  });

  /// [global] to the panel's coordinates; null when the panel is not laid
  /// out.
  Offset? _panelPoint(Offset global) {
    final panel = _panelKey.currentContext?.findRenderObject();
    if (panel is! RenderBox || !panel.hasSize) return null;
    return panel.globalToLocal(global);
  }

  void _showMenu(_MenuTarget target) {
    if (_configOpen || _menuEntries(target).isEmpty) return;
    setState(() {
      _endTabEdit();
      _menuIndex = 0;
      _menu = target;
    });
  }

  void _openTabMenu(String id, Offset global) {
    final local = _panelPoint(global);
    if (local == null || id == allTabId) return;
    _showMenu(_MenuTarget(kind: _MenuKind.tab, tabId: id, position: local));
  }

  void _openStripMenu(Offset global) {
    final local = _panelPoint(global);
    if (local == null) return;
    _showMenu(_MenuTarget(kind: _MenuKind.strip, position: local));
  }

  /// Opens the menu on item [index]. [global] is the pointer position; the
  /// keyboard opens it under the item.
  void _openMenu(int index, {Offset? global}) {
    if (_configOpen || index < 0 || index >= _items.length) return;
    final panel = _panelKey.currentContext?.findRenderObject();
    if (panel is! RenderBox || !panel.hasSize) return;
    Offset? local;
    if (global != null) {
      local = panel.globalToLocal(global);
    } else {
      final anchor = _anchors[index]?.findRenderObject();
      if (anchor is RenderBox && anchor.attached && anchor.hasSize) {
        local = panel.globalToLocal(
          anchor.localToGlobal(
            Offset(anchor.size.width / 2, anchor.size.height * 0.75),
          ),
        );
      }
    }
    final app = _items[index].app;
    setState(() {
      _endTabEdit();
      _selected = index;
      _menuIndex = 0;
      _menu = _MenuTarget(
        app: app,
        installed: _catalogIds.contains(app.id),
        position: local ?? panel.size.center(Offset.zero),
      );
    });
  }

  void _openMenuOnSelection() {
    if (_items.isEmpty) {
      _openStripMenu(
        (_panelKey.currentContext?.findRenderObject() as RenderBox?)
                ?.localToGlobal(const Offset(24, 24)) ??
            Offset.zero,
      );
      return;
    }
    _openMenu(_selected.clamp(0, _items.length - 1));
  }

  void _closeMenu() {
    if (_menu == null) return;
    setState(() => _menu = null);
    widget.launcher.searchFocusNode.requestFocus();
  }

  void _moveMenu(int delta) {
    final menu = _menu;
    if (menu == null) return;
    final count = _menuEntries(menu).length;
    if (count == 0) return;
    setState(() => _menuIndex = (_menuIndex + delta) % count);
  }

  void _activateMenu([int? chosen]) {
    final menu = _menu;
    if (menu == null) return;
    final entries = _menuEntries(menu);
    if (entries.isEmpty) return _closeMenu();
    final entry = entries[(chosen ?? _menuIndex).clamp(0, entries.length - 1)];
    if (!entry.enabled) return;
    if (!entry.keepOpen) {
      setState(() => _menu = null);
      widget.launcher.searchFocusNode.requestFocus();
    }
    if (entry.enabled) entry.run();
  }

  Map<ShortcutActivator, VoidCallback> _bindings() {
    if (ref.watch(sessionPowerProvider).confirmationAction != null) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
        const SingleActivator(LogicalKeyboardKey.tab): () =>
            FocusManager.instance.primaryFocus?.nextFocus(),
        const SingleActivator(LogicalKeyboardKey.tab, shift: true): () =>
            FocusManager.instance.primaryFocus?.previousFocus(),
      };
    }
    final config = const SingleActivator(
      LogicalKeyboardKey.comma,
      control: true,
    );
    if (_tabEdit != null) {
      // Typing a tab name: Enter is the field's; only Esc is the panel's.
      return {const SingleActivator(LogicalKeyboardKey.escape): _escape};
    }
    if (_menu != null) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _moveMenu(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _moveMenu(-1),
        const SingleActivator(LogicalKeyboardKey.tab): () => _moveMenu(1),
        const SingleActivator(LogicalKeyboardKey.enter): _activateMenu,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _activateMenu,
        const SingleActivator(LogicalKeyboardKey.contextMenu): _closeMenu,
      };
    }
    if (_configOpen) {
      return {
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
        config: _closeConfig,
        const SingleActivator(LogicalKeyboardKey.tab): () =>
            FocusManager.instance.primaryFocus?.nextFocus(),
        const SingleActivator(LogicalKeyboardKey.tab, shift: true): () =>
            FocusManager.instance.primaryFocus?.previousFocus(),
      };
    }
    final grid = _mode == LauncherMode.grid;
    return {
      const SingleActivator(LogicalKeyboardKey.escape): _escape,
      const SingleActivator(LogicalKeyboardKey.tab): () => _moveBy(1),
      const SingleActivator(LogicalKeyboardKey.tab, shift: true): () =>
          _moveBy(-1),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => _moveRow(1),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _moveRow(-1),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
          _moveRow(1),
      const SingleActivator(LogicalKeyboardKey.keyP, control: true): () =>
          _moveRow(-1),
      const SingleActivator(LogicalKeyboardKey.pageDown): () => _movePage(1),
      const SingleActivator(LogicalKeyboardKey.pageUp): () => _movePage(-1),
      if (grid) ...{
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _moveBy(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _moveBy(-1),
        const SingleActivator(LogicalKeyboardKey.home): () =>
            _moveEdge(end: false),
        const SingleActivator(LogicalKeyboardKey.end): () =>
            _moveEdge(end: true),
        const SingleActivator(
          LogicalKeyboardKey.arrowRight,
          control: true,
          shift: true,
        ): () =>
            _reorderFavorite(1),
        const SingleActivator(
          LogicalKeyboardKey.arrowLeft,
          control: true,
          shift: true,
        ): () =>
            _reorderFavorite(-1),
      } else ...{
        const SingleActivator(
          LogicalKeyboardKey.arrowDown,
          control: true,
          shift: true,
        ): () =>
            _reorderFavorite(1),
        const SingleActivator(
          LogicalKeyboardKey.arrowUp,
          control: true,
          shift: true,
        ): () =>
            _reorderFavorite(-1),
      },
      const SingleActivator(LogicalKeyboardKey.keyM, control: true):
          _toggleMode,
      const SingleActivator(LogicalKeyboardKey.keyD, control: true):
          _toggleFavorite,
      const SingleActivator(LogicalKeyboardKey.contextMenu):
          _openMenuOnSelection,
      const SingleActivator(LogicalKeyboardKey.f10, shift: true):
          _openMenuOnSelection,
      config: _openConfig,
    };
  }

  Duration get _scrollDuration =>
      _motion.prefs.page ? _motion.scaled(Motion.tile) : Duration.zero;

  void _reveal() {
    if (_items.isEmpty) return;
    if (_paged && _perPage > 0 && _mode == LauncherMode.grid) {
      return _revealPage();
    }
    if (!_scroll.hasClients) return;
    final double top;
    final double extent;
    if (_mode == LauncherMode.rofi) {
      top = _selected * _rofiExtent;
      extent = _rofiExtent;
    } else {
      if (_selected < _topCount) {
        top = 0;
      } else {
        final row = (_selected - _topCount) ~/ _columns;
        top = _catalogTop + row * (_rowExtent + _gridGap);
      }
      extent = _rowExtent;
    }
    final position = _scroll.position;
    final viewport = position.viewportDimension;
    double? target;
    if (top + extent > position.pixels + viewport) {
      target = top + extent - viewport;
    } else if (top < position.pixels) {
      target = top;
    }
    if (target == null) return;
    final clamped = target
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if (_scrollDuration == Duration.zero) {
      _scroll.jumpTo(clamped);
    } else {
      unawaited(
        _scroll.animateTo(
          clamped,
          duration: _scrollDuration,
          curve: Motion.standard,
        ),
      );
    }
  }

  /// In "Pages" mode, turns to the page of the selected catalog item.
  void _revealPage() {
    if (!_pages.hasClients || _perPage <= 0 || _selected < _topCount) return;
    final target = pageOf(_selected - _topCount, _perPage);
    if ((_pages.page ?? 0).round() == target) return;
    if (_scrollDuration == Duration.zero) {
      _pages.jumpToPage(target);
    } else {
      unawaited(
        _pages.animateToPage(
          target,
          duration: _scrollDuration,
          curve: Motion.standard,
        ),
      );
    }
  }

  /// A page turned by swipe or dot: keep the selection on that page.
  void _pageChanged(int page) {
    if (_perPage <= 0 || _items.isEmpty) return;
    final current = _selected - _topCount;
    if (current >= 0 && pageOf(current, _perPage) == page) return;
    setState(
      () =>
          _selected = (_topCount + page * _perPage).clamp(0, _items.length - 1),
    );
  }

  void _turnPage(int page) {
    if (!_pages.hasClients) return;
    if (_scrollDuration == Duration.zero) {
      _pages.jumpToPage(page);
    } else {
      unawaited(
        _pages.animateToPage(
          page,
          duration: _scrollDuration,
          curve: Motion.standard,
        ),
      );
    }
  }

  /// Any vertical scroll of the list pauses hover effects; they come back
  /// [MotionTimes.scrollSettle] after the last scroll event.
  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    _scrollSettle?.cancel();
    _scrolling.value = true;
    _scrollSettle = Timer(
      const Duration(milliseconds: MotionTimes.scrollSettle),
      () {
        if (mounted) _scrolling.value = false;
      },
    );
    return false;
  }

  // ---- Build -------------------------------------------------------------

  /// Outside Rise the host box is the panel. On Rise the host box is the
  /// stage: the output, at most 1400×1200, with Launcher+'s dim and the
  /// panel in the middle.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final position = PositionChoice.parse(
        watchOption(ref, LauncherOptions.position),
      );
      if (position != PositionChoice.rise) {
        _stage = null;
        return _buildSized(context, bounds);
      }
      final stage = bounds.biggest;
      final rofi =
          LauncherMode.parse(watchOption(ref, LauncherOptions.mode)) ==
          LauncherMode.rofi;
      final panel = stagePanelSize(
        stage,
        rofi
            ? Size(
                watchOption(ref, LauncherOptions.rofiWidth),
                watchOption(ref, LauncherOptions.rofiHeight),
              )
            : Size(
                watchOption(ref, LauncherOptions.gridWidth),
                watchOption(ref, LauncherOptions.gridHeight),
              ),
      );
      _stage = stage;
      return _Stage(
        dim: watchOption(ref, LauncherOptions.dim),
        entrance: _entrance,
        onDismiss: watchOption(ref, LauncherOptions.clickOutside)
            ? widget.launcher.onDismiss
            : null,
        panel: SizedBox.fromSize(
          size: panel,
          child: _buildSized(context, BoxConstraints.tight(panel)),
        ),
      );
    },
  );

  /// The host box while Launcher+ draws its own stage ([PositionChoice.rise]),
  /// or null when the host box is the panel.
  Size? _stage;

  Widget _buildSized(BuildContext context, BoxConstraints bounds) {
    final raw = LauncherPrefs.watch(ref);
    final effectiveColumns = math.min(
      raw.columns,
      math.max(
        1,
        ((bounds.maxWidth - 40 + raw.spacing) /
                (math.max(120, raw.iconSize + 40) + raw.spacing))
            .floor(),
      ),
    );
    final prefs = LauncherPrefs.watch(ref, columns: effectiveColumns);
    final allApps = _resolveApps();
    final apps = withoutHidden(allApps, prefs.hidden);
    final launcher = widget.launcher;
    final strings = PlusStrings.of(context);
    _mode = prefs.mode;
    _tabs = prefs.tabs;
    // Rofi has no strip, and Show tab bar off hides it: both show All.
    _stripShown =
        prefs.mode == LauncherMode.grid &&
        prefs.showTabBar &&
        prefs.tabs.isNotEmpty;
    final tab = _stripShown ? _tabById(_tabId) : null;
    if (tab == null) _tabId = allTabId;
    _columns = prefs.columns;
    _gridGap = prefs.spacing;
    _rofiExtent = _RofiLayout.rowExtent(
      context,
      prefs,
      fontScale: prefs.fontScale,
    );
    _pluginResults = prefs.pluginResults;
    _rememberQuery = prefs.rememberQuery;
    _motion = MotionPlan(
      prefs.motion,
      systemReduced: MediaQuery.disableAnimationsOf(context),
      hostScale: ref.watch(
        shellSettingsProvider.select(
          (settings) => settings.animations.durationScale,
        ),
      ),
    );
    final results = prefs.pluginResults ? _results : const <AppEntry>[];

    final Widget body;
    if (prefs.mode == LauncherMode.grid) {
      final categories = prefs.showCategories
          ? availableCategories(apps)
          : const [AppCategory.all];
      if (!categories.contains(_category)) _category = AppCategory.all;
      final tabApps = tab == null
          ? null
          : (tab.isFavorites ? prefs.favorites : tab.apps);
      final inTab = tabApps?.toSet();
      final contents = gridContents(
        tab: tabApps,
        // A search inside a tab looks only at its apps.
        apps: inTab == null
            ? apps
            : apps.where((a) => inTab.contains(a.id)).toList(),
        favorites: prefs.favorites,
        recent: launcher.recentApplicationIds,
        query: _query.text,
        columns: prefs.columns,
        // All shows the favorites first when asked, or when the Favorites
        // tab was deleted.
        showFavorites: tab == null && prefs.favoritesFirstInAll,
        showRecent: prefs.showRecent && tab == null,
        pluginResults: results,
        search: prefs.search,
        category: _category,
      );
      _items = contents.items;
      _restoreSelectedId();
      _rowLengths = contents.rowLengths(prefs.columns);
      _topCount = contents.topRow.length;
      _paged = prefs.pages;
      _rowExtent = _GridLayout.tileExtent(context, prefs);
      final chips = prefs.showCategories;
      _catalogTop =
          (_topCount > 0
              ? _GridLayout.catalogTop(_rowExtent, gap: prefs.spacing)
              : 0) +
          (chips ? _GridLayout.chipsExtent : 0);
      body = _GridLayout(
        tileHeight: _rowExtent,
        strip: _stripShown ? _tabStrip(prefs) : null,
        emptyHint: tab == null
            ? null
            : TabStrings.of(context)
                  .emptyTab(TabStrings.of(context).nameOf(tab)),
        contents: contents,
        prefs: prefs,
        query: _query.text,
        selected: _clampedSelection,
        loading: allApps.isEmpty,
        scroll: _scroll,
        pages: _pages,
        categories: chips ? categories : const [],
        category: _category,
        onCategory: _setCategory,
        onPerPage: (perPage) => _perPage = perPage,
        onPageChanged: _pageChanged,
        onTurnPage: _turnPage,
        onLaunch: _launch,
      );
    } else {
      _items = rofiItems(
        apps: apps,
        favorites: prefs.favorites,
        recent: launcher.recentApplicationIds,
        query: _query.text,
        showFavorites: prefs.showFavorites,
        showRecent: prefs.showRecent,
        pluginResults: results,
        search: prefs.search,
      );
      _restoreSelectedId();
      _rowLengths = [_items.length];
      _topCount = 0;
      _paged = false;
      body = _RofiLayout(
        items: _items,
        prefs: prefs,
        query: _query.text,
        selected: _clampedSelection,
        loading: allApps.isEmpty,
        scroll: _scroll,
        onLaunch: _launch,
      );
    }

    final media = MediaQuery.of(context);
    return ShellTheme(
      data: themedFor(ShellTheme.of(context), prefs),
      child: MediaQuery(
        data: prefs.fontScale == 1
            ? media
            : media.copyWith(
                textScaler: TextScaler.linear(
                  media.textScaler.scale(14) / 14 * prefs.fontScale,
                ),
              ),
        child: _LauncherScope(
          clearQuery: () {
            _query.clear();
            launcher.searchFocusNode.requestFocus();
          },
          tooltip: _showTooltip,
          textTooltip: _showTextTooltip,
          highlight: watchOption(ref, LauncherOptions.highlightIcons),
          scrolling: _scrolling,
          iconFirstFrame: () => _iconFirstFrame,
          launcher: launcher,
          strings: strings,
          motion: _motion,
          entrance: _entrance,
          iconEntrance: _iconsOpen,
          closing: _closing,
          pulse: _pulse,
          pulsingId: _pulsingId,
          onMenu: (index, global) => _openMenu(index, global: global),
          onAnchor: (index, context, {required attached}) {
            if (attached) {
              _anchors[index] = context;
            } else if (identical(_anchors[index], context)) {
              _anchors.remove(index);
            }
          },
          child: Builder(
            builder: (context) =>
                _panel(context, prefs, body, apps.length, allApps),
          ),
        ),
      ),
    );
  }

  Widget _tabStrip(LauncherPrefs prefs) {
    final edit = _tabEdit;
    return _TabStrip(
      key: const ValueKey<String>('tab-strip-state'),
      tabs: prefs.tabs,
      selected: _tabId,
      editing: edit,
      onSelect: _selectTab,
      onTabMenu: _openTabMenu,
      onStripMenu: _openStripMenu,
      onNewTab: (global) => TabEdits.hasFavorites(_tabs)
          ? _startTabName()
          : _openStripMenu(global),
      onRename: (id) => _startTabName(renameId: id),
      onMove: _moveTab,
      onSubmitName: _submitTabName,
      onCancelName: () => _cancelTabName(edit),
    );
  }

  Widget _panel(
    BuildContext context,
    LauncherPrefs prefs,
    Widget body,
    int shownApps,
    List<AppEntry> allApps,
  ) {
    final launcher = widget.launcher;
    final theme = ShellTheme.of(context);
    final colors = context.shellColors;
    final rofi = prefs.mode == LauncherMode.rofi;
    final confirming =
        ref.watch(sessionPowerProvider).confirmationAction != null;
    final header = _SearchBar(
      controller: _query,
      focusNode: launcher.searchFocusNode,
      rofi: rofi,
      prompt: prefs.promptSymbol,
      count: null,
      onClear: () {
        _query.clear();
        launcher.searchFocusNode.requestFocus();
      },
      onSubmit: _submit,
      onGear: _toggleConfig,
    );
    final menu = _menu;

    // The readable floor lives in the material below; the body itself adds
    // no second opaque layer, so Background opacity stays visible.
    final content = ColoredBox(
      key: const ValueKey('content-backing'),
      color: const Color(0x00000000),
      child: Padding(
        padding: rofi ? const EdgeInsets.all(24) : const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeFocus(excluding: confirming, child: header),
            const SizedBox(height: 12),
            Expanded(
              child: AnimatedBuilder(
                animation: _body,
                builder: (context, child) {
                  // Search and mode changes cross-fade in place: no tile or
                  // list moves, so nothing seems to swap places.
                  final t = Curves.easeOut.transform(_body.value);
                  final mode = _bodyMotion == _BodyMotion.mode;
                  return ShellFadeScale(
                    opacity: mode ? t : 0.5 + 0.5 * t,
                    child: child!,
                  );
                },
                child: ExcludeFocus(
                  excluding: confirming,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: body,
                  ),
                ),
              ),
            ),
            if (_notice case final notice? when !_configOpen) ...[
              const SizedBox(height: 8),
              _NoticeBar(notice: notice),
            ],
            if (powerOrder(watchOption(ref, LauncherOptions.powerButtons))
                .isNotEmpty)
              const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: const SingleChildScrollView(child: _SessionControls()),
            ),
          ],
        ),
      ),
    );

    return GestureDetector(
      key: const ValueKey('launcher-context-surface'),
      behavior: HitTestBehavior.translucent,
      onSecondaryTapUp: (details) => _openStripMenu(details.globalPosition),
      child: MouseRegion(
        onEnter: (_) => launcher.onEnter(),
        onExit: (_) => launcher.onExit(),
        child: FocusTraversalGroup(
          child: CallbackShortcuts(
            bindings: _bindings(),
            child: DefaultTextStyle(
              style: context.shellTheme.text.base.copyWith(
                color: colors.textPrimary,
                decoration: TextDecoration.none,
              ),
              // Three layers. The material stands still (it moves only on
              // the Rise stage, see _stageMotion). The content moves and
              // fades inside the material, clipped by Denial's radius. The
              // outline is its own layer, never moved, and only shown while
              // the panel is fully open.
              child: IconTheme(
                data: IconThemeData(color: colors.textPrimary),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _stageMotion(
                      DecoratedBox(
                        key: const ValueKey('panel-material'),
                        decoration: BoxDecoration(
                          color: readablePanelColor(
                            theme.panelColor(colors.panelBackground),
                            colors.textPrimary,
                            prefs.theme == ThemeChoice.follow
                                ? null
                                : prefs.opacity,
                          ),
                          borderRadius: BorderRadius.circular(
                            theme.panelRadius,
                          ),
                        ),
                        child: ClipRRect(
                          key: const ValueKey('panel-clip'),
                          borderRadius: BorderRadius.circular(
                            theme.panelRadius,
                          ),
                          child: AnimatedBuilder(
                            key: const ValueKey('panel-motion'),
                            animation: _entrance,
                            builder: (context, child) => LayoutBuilder(
                              builder: (context, box) =>
                                  _entranceTransform(child!, box.biggest),
                            ),
                            child: Stack(
                              key: _panelKey,
                              children: [
                                Positioned.fill(
                                  key: LauncherPlusKeys.content,
                                  child: TickerMode(
                                    enabled: launcher.visible && !_configOpen,
                                    child: IgnorePointer(
                                      ignoring: _configOpen,
                                      child: ExcludeFocus(
                                        excluding: _configOpen,
                                        child: content,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_exits.isNotEmpty &&
                                    !_configOpen &&
                                    !_body.isCompleted)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: AnimatedBuilder(
                                        animation: _body,
                                        child: Stack(
                                          children: [
                                            for (final ghost in _exits.where(
                                              (g) => !_items.any(
                                                (item) =>
                                                    item.app.id == g.app.id,
                                              ),
                                            ))
                                              Positioned.fromRect(
                                                rect: ghost.rect,
                                                child: Center(
                                                  child: ghost.rofi
                                                      ? Row(
                                                          children: [
                                                            SizedBox.square(
                                                              dimension: 24,
                                                              child: launcher
                                                                  .buildIcon(
                                                                    context,
                                                                    ghost
                                                                        .app
                                                                        .id,
                                                                  ),
                                                            ),
                                                            const SizedBox(
                                                              width: 10,
                                                            ),
                                                            Expanded(
                                                              child: Text(
                                                                ghost.app.name,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                          ],
                                                        )
                                                      : Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            SizedBox.square(
                                                              dimension: prefs
                                                                  .iconSize,
                                                              child: launcher
                                                                  .buildIcon(
                                                                    context,
                                                                    ghost
                                                                        .app
                                                                        .id,
                                                                  ),
                                                            ),
                                                            const SizedBox(
                                                              height: 8,
                                                            ),
                                                            Text(
                                                              ghost.app.name,
                                                              maxLines: prefs
                                                                  .labelLines,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                            ),
                                                          ],
                                                        ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        builder: (context, child) =>
                                            ShellFadeScale(
                                              opacity: 1 - _body.value,
                                              child: child!,
                                            ),
                                      ),
                                    ),
                                  ),
                                if (_tooltip != null &&
                                    !_configOpen &&
                                    launcher.visible)
                                  Positioned(
                                    left: _tooltip!.position.dx,
                                    top: _tooltip!.position.dy,
                                    width: 224,
                                    child: IgnorePointer(
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceContainer,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          _tooltip!.text,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colors.textPrimary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_configOpen)
                                  Positioned.fill(
                                    child: FocusScope(
                                      debugLabel: 'launcher-config-scope',
                                      child: _ConfigCard(
                                        key: LauncherPlusKeys.configCard,
                                        rofi: rofi,
                                        tab: _configTab,
                                        apps: allApps,
                                        onTab: (tab) =>
                                            setState(() => _configTab = tab),
                                        onClose: _closeConfig,
                                        onFavorites: _saveFavorites,
                                        onHidden: _saveHidden,
                                        onDeleteTab: _deleteTab,
                                        onRestoreTab: _restoreDeleted,
                                        notice: _notice,
                                      ),
                                    ),
                                  ),
                                if (menu != null) ...[
                                  Positioned.fill(
                                    child: GestureDetector(
                                      key: const ValueKey<String>(
                                        'menu-barrier',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _closeMenu,
                                      onSecondaryTap: _closeMenu,
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: LayoutBuilder(
                                      builder: (context, box) {
                                        final entries = _menuEntries(menu);
                                        final size = _ItemMenu.sizeFor(entries);
                                        return Stack(
                                          children: [
                                            Positioned(
                                              left: menu.position.dx.clamp(
                                                8,
                                                math.max(
                                                  8,
                                                  box.maxWidth - size.width - 8,
                                                ),
                                              ),
                                              top: menu.position.dy.clamp(
                                                8,
                                                math.max(
                                                  8,
                                                  box.maxHeight -
                                                      size.height -
                                                      8,
                                                ),
                                              ),
                                              child: SizedBox(
                                                width: math.min(
                                                  240,
                                                  box.maxWidth - 16,
                                                ),
                                                height: math.min(
                                                  size.height,
                                                  box.maxHeight - 16,
                                                ),
                                                child: SingleChildScrollView(
                                                  child: _ItemMenu(
                                                    key: LauncherPlusKeys
                                                        .itemMenu,
                                                    entries: entries,
                                                    highlighted: _menuIndex,
                                                    onSelected: _activateMenu,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ],
                                if (_tabEdit case final edit?
                                    when edit.floating) ...[
                                  Positioned.fill(
                                    child: GestureDetector(
                                      key: const ValueKey<String>(
                                        'tab-name-barrier',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _cancelTabName(edit),
                                      onSecondaryTap: () =>
                                          _cancelTabName(edit),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: LayoutBuilder(
                                      builder: (context, box) => Stack(
                                        children: [
                                          Positioned(
                                            left: edit.position.dx.clamp(
                                              8,
                                              math.max(8, box.maxWidth - 212),
                                            ),
                                            top: edit.position.dy.clamp(
                                              8,
                                              math.max(8, box.maxHeight - 80),
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: theme.cardColor(
                                                  colors.surfaceContainerHigh,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: colors.hairline,
                                                ),
                                              ),
                                              child: _TabNameField(
                                                key: const ValueKey<String>(
                                                  'tab-name-field',
                                                ),
                                                editing: edit,
                                                onSubmit: _submitTabName,
                                                onCancel: () =>
                                                    _cancelTabName(edit),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _outline(theme.panelRadius, colors.hairline),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The content's pose at this entrance frame, inside the material.
  ///
  /// Outside Rise the host box is the panel and the material stands still,
  /// so every style moves the content only: travel styles cover the
  /// panel's own size, and the content enters from the material's clipped
  /// edge. On Rise the panel moves on the stage instead (see [_stageMotion])
  /// and the content stays in place inside it.
  /// Identity transforms remain mounted at rest, keyed as before, so effects
  /// never discard icon controllers or focus nodes.
  Widget _entranceTransform(Widget child, Size panel) {
    final pose = _stage != null
        ? PanelPose.rest
        : panelPose(
            style: _entranceStyle,
            t: _entranceT(),
            stage: panel,
            panel: panel,
          );
    return _posed(pose, child, 'panel');
  }

  /// The material with the content inside it. Outside Rise it never moves:
  /// the host clips and blurs its box with Denial's radius, so the panel
  /// background and the host's corners stay one shape on every frame. On
  /// Rise the host box is the stage, and the panel rises inside it as one
  /// piece, the full way from below the stage, as before Denial's entry.
  Widget _stageMotion(Widget material) => AnimatedBuilder(
    key: const ValueKey('stage-motion'),
    animation: _entrance,
    child: material,
    builder: (context, child) => LayoutBuilder(
      builder: (context, box) {
        final stage = _stage;
        final pose = stage == null
            ? PanelPose.rest
            : panelPose(
                style: _entranceStyle,
                t: _entranceT(),
                stage: stage,
                panel: box.biggest,
              );
        return _posed(pose, child!, 'stage');
      },
    ),
  );

  static Widget _posed(PanelPose pose, Widget child, String name) =>
      Transform.translate(
        key: ValueKey('$name-translate'),
        offset: pose.offset,
        child: Transform.rotate(
          key: ValueKey('$name-rotate'),
          angle: pose.angle,
          child: Transform.scale(
            key: ValueKey('$name-scale'),
            scale: pose.scale,
            alignment: Alignment.center,
            child: ShellFadeScale(
              key: ValueKey('$name-fade'),
              opacity: pose.opacity,
              child: child,
            ),
          ),
        ),
      );

  /// The panel outline: no transform, the material's rect and radius. It is
  /// hidden while the panel opens, shown once the opening ends, and hidden
  /// again from the first frame of the close. With reduced motion (or no
  /// opening effect) the opening ends at once, so the outline shows at once.
  Widget _outline(double radius, Color color) => Positioned.fill(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: _entrance,
        builder: (context, child) => Opacity(
          key: const ValueKey('panel-outline-fade'),
          opacity: _outlineShown ? 1 : 0,
          child: child,
        ),
        child: DecoratedBox(
          key: const ValueKey('panel-outline'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: color),
          ),
        ),
      ),
    ),
  );

  bool get _outlineShown =>
      widget.launcher.visible && !_closing && _entrance.isCompleted;

  /// The eased entrance progress, 0 = hidden and 1 = at rest.
  double _entranceT() =>
      _closing ? _closeCurve(_entrance.value) : _openCurve(_entrance.value);

  double _openCurve(double value) {
    final (_, end) = intervalOf(Duration.zero, _motion.open, _motion.openTotal);
    return Curves.easeOut.transform(
      end <= 0 ? 1 : (value / end).clamp(0, 1).toDouble(),
    );
  }

  double _closeCurve(double value) =>
      Curves.easeIn.transform(value.clamp(0, 1).toDouble());

  void _restoreSelectedId() {
    final id = _pendingSelectionId;
    _pendingSelectionId = null;
    if (id == null) return;
    final index = _items.indexWhere((item) => item.app.id == id);
    if (index >= 0) _selected = index;
  }

  int get _clampedSelection =>
      _items.isEmpty ? -1 : _selected.clamp(0, _items.length - 1);
}

/// The panel material for [opacity] (0.40 = Clear, 1 = Solid) in the Dark
/// and Light themes, or Denial's own color and alpha untouched when
/// [opacity] is null (Follow Denial): the rice decides there, no floor.
/// In Dark and Light every value keeps [text] at 4.5:1 or more over a black
/// or white wallpaper: the slider's range maps onto [readableAlphaFloor]..1,
/// so Clear is the most translucent readable alpha and every step still
/// changes the material.
Color readablePanelColor(Color panel, Color text, double? opacity) {
  if (opacity == null) return panel;
  final floor = readableAlphaFloor(panel, text);
  const min = LauncherOptions.minOpacity;
  final alpha =
      floor + (1 - floor) * ((opacity.clamp(min, 1) - min) / (1 - min));
  return panel.withValues(alpha: alpha);
}

/// Smallest alpha of [panel] that keeps [text] readable over any wallpaper.
double readableAlphaFloor(Color panel, Color text) {
  const wallpapers = [Color(0xff000000), Color(0xffffffff)];
  for (var step = 0; step <= 100; step += 1) {
    final alpha = step / 100;
    final ok = wallpapers.every((wallpaper) {
      final fill = Color.alphaBlend(panel.withValues(alpha: alpha), wallpaper);
      return contrastRatio(text, fill) >= 4.5;
    });
    if (ok) return alpha;
  }
  return 1;
}

/// The Look tab applied to Denial's theme. Blur and the corner radius stay
/// Denial's: the host draws the blur behind the panel with its own radius.
ShellThemeData themedFor(ShellThemeData base, LauncherPrefs prefs) {
  var data = switch (prefs.theme) {
    ThemeChoice.follow => base,
    ThemeChoice.dark => base.copyWith(
      colors: ShellColorScheme.dark,
      panelOpacity: prefs.opacity,
      transparencyMode: ShellTransparencyMode.blur,
    ),
    ThemeChoice.light => base.copyWith(
      colors: ShellColorScheme.light,
      panelOpacity: prefs.opacity,
      transparencyMode: ShellTransparencyMode.blur,
    ),
    ThemeChoice.solid => base.copyWith(
      panelOpacity: 1,
      transparencyMode: ShellTransparencyMode.blur,
    ),
  };
  final hex = prefs.customAccent;
  final accent = hex == null ? null : parseOpaqueColorHex(hex);
  if (accent != null) data = data.copyWith(accent: accent);
  return data;
}

class _LauncherScope extends InheritedWidget {
  const _LauncherScope({
    required this.launcher,
    required this.highlight,
    required this.scrolling,
    required this.iconFirstFrame,
    required this.tooltip,
    required this.textTooltip,
    required this.clearQuery,
    required this.strings,
    required this.motion,
    required this.entrance,
    required this.iconEntrance,
    required this.closing,
    required this.pulse,
    required this.pulsingId,
    required this.onMenu,
    required this.onAnchor,
    required super.child,
  });

  final VoidCallback clearQuery;
  final void Function(String, BuildContext, bool) tooltip;

  /// A tooltip with any text (long tab names).
  final void Function(String, BuildContext, bool) textTooltip;
  final bool highlight;

  /// True while the list scrolls and for a short time after.
  final ValueListenable<bool> scrolling;

  /// True until the end of the first frame of an open with icon animation.
  final bool Function() iconFirstFrame;
  final LauncherContext launcher;
  final PlusStrings strings;
  final MotionPlan motion;
  final Animation<double> entrance;
  final Animation<double> iconEntrance;
  final bool closing;
  final Animation<double> pulse;
  final String? pulsingId;

  /// Opens the item menu on an item index, at a pointer position.
  final void Function(int index, Offset global) onMenu;

  /// Tiles and rows report where they are, so the keyboard can open the
  /// menu under the selected one.
  final void Function(int index, BuildContext context, {required bool attached})
  onAnchor;

  static _LauncherScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LauncherScope>()!;

  @override
  bool updateShouldNotify(_LauncherScope oldWidget) =>
      !identical(launcher, oldWidget.launcher) ||
      !identical(strings, oldWidget.strings) ||
      motion.reduced != oldWidget.motion.reduced ||
      motion.prefs != oldWidget.motion.prefs ||
      highlight != oldWidget.highlight ||
      motion.hostScale != oldWidget.motion.hostScale ||
      closing != oldWidget.closing ||
      pulsingId != oldWidget.pulsingId;
}

/// Where the panel content is drawn at one entrance frame.
@immutable
class PanelPose {
  const PanelPose({
    this.offset = Offset.zero,
    this.scale = 1,
    this.angle = 0,
    this.opacity = 1,
  });

  /// At rest: the content in place.
  static const rest = PanelPose();

  final Offset offset;
  final double scale;
  final double angle;
  final double opacity;

  @override
  String toString() =>
      'PanelPose(dx=${offset.dx.toStringAsFixed(1)}, '
      'dy=${offset.dy.toStringAsFixed(1)}, scale=${scale.toStringAsFixed(3)}, '
      'angle=${angle.toStringAsFixed(3)}, alpha=${opacity.toStringAsFixed(2)})';
}

/// The content's pose for [style] at progress [t] (0 = hidden, 1 = at
/// rest) inside a [stage] box. Travel styles cover the full way from
/// outside it: Slide up and Auto rise from the bottom, so the content's top
/// starts at the bottom edge. Launcher+ passes the panel as the stage, so
/// the content enters from the panel's clipped edge.
PanelPose panelPose({
  required OpenStyle style,
  required double t,
  required Size stage,
  required Size panel,
}) {
  final rise = stage.height / 2 + panel.height / 2;
  final glide = stage.width / 2 + panel.width / 2;
  final left = 1 - t;
  return switch (style) {
    OpenStyle.none => PanelPose.rest,
    OpenStyle.auto ||
    OpenStyle.slideUp => PanelPose(offset: Offset(0, rise * left)),
    OpenStyle.slideDown => PanelPose(offset: Offset(0, -rise * left)),
    OpenStyle.growUp => PanelPose(
      offset: Offset(0, rise * left),
      scale: .90 + .10 * t,
    ),
    OpenStyle.glide => PanelPose(offset: Offset(glide * left, 0)),
    OpenStyle.fade => PanelPose(opacity: t),
    OpenStyle.scale => PanelPose(scale: .90 + .10 * t, opacity: t),
    OpenStyle.pop => PanelPose(
      scale: .90 + .10 * t + .08 * math.sin(math.pi * t),
      opacity: t,
    ),
    OpenStyle.slam => PanelPose(scale: 1 + .04 * left * left, opacity: t),
    OpenStyle.buzz => PanelPose(
      offset: Offset(math.sin(t * math.pi * 8) * 3 * left, 0),
      opacity: t,
    ),
    OpenStyle.twist => PanelPose(angle: -.025 * left, opacity: t),
  };
}

/// The panel's size on a [stage] box: the size of the current mode, kept
/// 14 px away from the stage edges.
Size stagePanelSize(Size stage, Size wanted) {
  const margin = 14.0;
  return Size(
    math.max(0, math.min(wanted.width, stage.width - 2 * margin)),
    math.max(0, math.min(wanted.height, stage.height - 2 * margin)),
  );
}

/// The stage box of [PositionChoice.rise]: Launcher+'s dim over the desktop,
/// the panel in the middle, and a click outside the panel closes.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.dim,
    required this.entrance,
    required this.onDismiss,
    required this.panel,
  });

  /// The dim of the screen around the panel at rest (0 to .6).
  final double dim;

  /// The panel entrance: the dim rises and falls on the same timeline.
  final Animation<double> entrance;

  /// Null when "Click outside to close" is off: the click is still taken,
  /// so it never reaches the windows below the open launcher.
  final VoidCallback? onDismiss;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    final background = context.shellColors.background;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          key: LauncherPlusKeys.stageBackdrop,
          behavior: HitTestBehavior.opaque,
          onTap: onDismiss,
          // Denial's background color, not black, so the dim follows the
          // rice.
          child: AnimatedBuilder(
            animation: entrance,
            builder: (context, _) => ColoredBox(
              color: background.withValues(
                alpha: dim * entrance.value.clamp(0.0, 1.0),
              ),
            ),
          ),
        ),
        // The panel keeps every click that lands on it, also on its padding.
        Center(
          child: Listener(behavior: HitTestBehavior.opaque, child: panel),
        ),
      ],
    );
  }
}
