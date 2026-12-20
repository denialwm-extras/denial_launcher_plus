/// Launcher+ options. Each one is kept in Denial's settings as a bool, a
/// number or a string, and the panel reads it live.
library;

import 'package:denial_flutter_sdk/plugin_settings.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'model/catalog.dart';
import 'model/layout.dart';
import 'model/motion.dart';
import 'model/tabs.dart';

/// Prefix of every option ID.
const String optionPrefix = 'denial_launcher_plus';

abstract final class LauncherOptions {
  static const motionMigration = SliderOption(
    '$optionPrefix.motionMigration',
    initial: 0,
    min: 0,
    max: 1,
  );

  static const slideDirection = ChoiceOption(
    '$optionPrefix.slideDirection',
    initial: 'up',
  );
  static const selectionMotion = SwitchOption(
    '$optionPrefix.selectionMotion',
    initial: true,
  );
  static const favoritesMotion = SwitchOption(
    '$optionPrefix.favoritesMotion',
    initial: true,
  );
  static const pageMotion = SwitchOption(
    '$optionPrefix.pageMotion',
    initial: true,
  );

  /// Clicking the dimmed screen around the Rise panel closes the launcher.
  static const clickOutside = SwitchOption(
    '$optionPrefix.clickOutside',
    initial: true,
  );
  static const configBlur = SwitchOption(
    '$optionPrefix.configBlur',
    initial: true,
  );
  static const iconAnimation = ChoiceOption(
    '$optionPrefix.iconAnimation',
    initial: 'None',
  );
  static const animateIcons = SwitchOption(
    '$optionPrefix.animateIcons',
    initial: false,
  );
  static const highlightIcons = SwitchOption(
    '$optionPrefix.highlightIcons',
    initial: true,
  );
  static const tooltips = SwitchOption(
    '$optionPrefix.tooltips',
    initial: false,
  );
  static const powerButtons = TextOption(
    '$optionPrefix.powerButtons',
    initial: '["suspend","reboot","powerOff","session","lock","logout"]',
  );
  static const powerMenu = TextOption('$optionPrefix.powerMenu');
  static const buttonLabels = SwitchOption(
    '$optionPrefix.buttonLabels',
    initial: false,
  );

  static const rofiHeight = SliderOption(
    '$optionPrefix.rofiHeight',
    initial: 420,
    min: 260,
    max: 740,
    step: 40,
  );
  static const gridRows = SliderOption(
    '$optionPrefix.gridRows',
    initial: 4,
    min: 2,
    max: 8,
  );
  static const spacing = SliderOption(
    '$optionPrefix.spacing',
    initial: 16,
    min: 8,
    max: 32,
  );
  static const textSize = SliderOption(
    '$optionPrefix.textSize',
    initial: 14,
    min: 12,
    max: 20,
  );
  static const blur = SliderOption(
    '$optionPrefix.blur',
    initial: .6,
    min: 0,
    max: 1,
  );
  static const dim = SliderOption(
    '$optionPrefix.dim',
    initial: .25,
    min: 0,
    max: .6,
  );
  static const tabJournal = ChoiceOption(
    '$optionPrefix.tabJournal',
    initial: '[]',
  );
  static const mode = ChoiceOption('$optionPrefix.mode', initial: 'grid');
  static const position = ChoiceOption(
    '$optionPrefix.position',
    initial: 'layout',
  );
  static const gridWidth = SliderOption(
    '$optionPrefix.gridWidth',
    initial: 920,
    min: 480,
    max: 1440,
    step: 40,
    unit: 'px',
  );
  static const gridHeight = SliderOption(
    '$optionPrefix.gridHeight',
    initial: 640,
    min: 360,
    max: 960,
    step: 40,
    unit: 'px',
  );
  static const rofiWidth = SliderOption(
    '$optionPrefix.rofiWidth',
    initial: 640,
    min: 360,
    max: 1040,
    step: 40,
    unit: 'px',
  );
  static const rofiRows = SliderOption(
    '$optionPrefix.rofiRows',
    initial: 8,
    min: 4,
    max: 15,
    step: 1,
  );
  static const columns = SliderOption(
    '$optionPrefix.columns',
    initial: 6,
    min: 3,
    max: 10,
    step: 1,
  );
  static const iconSize = SliderOption(
    '$optionPrefix.iconSize',
    initial: 48,
    min: 24,
    max: 80,
    step: 8,
    unit: 'px',
  );
  static const showFavorites = SwitchOption(
    '$optionPrefix.showFavorites',
    initial: true,
  );
  static const showRecent = SwitchOption(
    '$optionPrefix.showRecent',
    initial: true,
  );
  static const secondaryText = SwitchOption(
    '$optionPrefix.secondaryText',
    initial: true,
  );
  static const promptSymbol = ChoiceOption(
    '$optionPrefix.promptSymbol',
    initial: '❯',
  );

  static const showCategories = SwitchOption(
    '$optionPrefix.showCategories',
    initial: false,
  );

  /// `scroll` or `pages`.
  static const paging = ChoiceOption('$optionPrefix.paging', initial: 'scroll');

  // ---- Look ----

  /// `follow`, `dark`, `light` or `solid`.
  static const theme = ChoiceOption('$optionPrefix.theme', initial: 'follow');

  /// Panel opacity for the dark and light themes. 0.40 (Clear) is the most
  /// translucent readable material; older saved values below it read as it.
  static const minOpacity = 0.40;
  static const opacity = SliderOption(
    '$optionPrefix.opacity',
    initial: 0.85,
    min: minOpacity,
    max: 1,
    step: 0.05,
  );

  /// `denial` or `custom`.
  static const accent = ChoiceOption('$optionPrefix.accent', initial: 'denial');

  /// The custom accent as `#RRGGBB`.
  static const accentHex = TextOption(
    '$optionPrefix.accentHex',
    initial: '#7C9CFF',
  );

  /// `s`, `m` or `l`.
  static const fontSize = ChoiceOption('$optionPrefix.fontSize', initial: 'm');

  /// `1` or `2` lines under each grid icon.
  static const labelLines = ChoiceOption(
    '$optionPrefix.labelLines',
    initial: '1',
  );

  // ---- Motion ----

  static const openStyle = ChoiceOption(
    '$optionPrefix.openStyle',
    initial: 'scale',
  );
  static const closeStyle = ChoiceOption(
    '$optionPrefix.closeStyle',
    initial: 'scale',
  );
  static const stagger = SwitchOption('$optionPrefix.stagger', initial: false);
  static const hover = ChoiceOption('$optionPrefix.hover', initial: 'wash');
  static const searchTween = SwitchOption(
    '$optionPrefix.searchTween',
    initial: true,
  );
  static const modeCrossfade = SwitchOption(
    '$optionPrefix.modeCrossfade',
    initial: true,
  );
  static const launchPulse = SwitchOption(
    '$optionPrefix.launchPulse',
    initial: true,
  );
  static const speed = SliderOption(
    '$optionPrefix.speed',
    initial: 1,
    min: 0.5,
    max: 2,
    step: 0.25,
    unit: '×',
  );
  static const reduceMotion = SwitchOption(
    '$optionPrefix.reduceMotion',
    initial: false,
  );

  // ---- Behavior ----

  static const pluginResults = SwitchOption(
    '$optionPrefix.pluginResults',
    initial: true,
  );

  /// `all` (name, keywords, categories) or `name`.
  static const searchScope = ChoiceOption(
    '$optionPrefix.searchScope',
    initial: 'all',
  );
  static const fuzzy = SwitchOption('$optionPrefix.fuzzy', initial: false);
  static const rememberQuery = SwitchOption(
    '$optionPrefix.rememberQuery',
    initial: false,
  );

  /// Apps hidden with "Hide from launcher", as one JSON list of app IDs.
  static const hidden = TextOption('$optionPrefix.hidden');

  /// The favorites, in order, as one JSON list of app IDs.
  static const favorites = TextOption('$optionPrefix.favorites');

  /// The person's tabs as JSON (see `model/tabs.dart`). Empty until the
  /// first change: the default is one Favorites tab.
  static const tabs = TextOption('$optionPrefix.tabs');
  static const showTabBar = SwitchOption(
    '$optionPrefix.showTabBar',
    initial: true,
  );

  /// All starts with the favorites. Always on while no Favorites tab exists.
  static const favoritesFirst = SwitchOption(
    '$optionPrefix.favoritesFirst',
    initial: false,
  );

  /// Denial's launcher placement before Launcher+ first changed it.
  static const originalPlacement = TextOption(
    '$optionPrefix.originalPlacement',
  );

  /// The symbols shown before the Rofi search field. Empty means none.
  static const promptSymbols = ['❯', '>', 'λ', ''];

  /// Options of the Layout tab, for "Reset this section".
  static const List<PluginOption<Object>> layoutSection = [
    rofiHeight,
    gridRows,
    mode,
    position,
    gridWidth,
    gridHeight,
    rofiWidth,
    rofiRows,
    columns,
    iconSize,
    secondaryText,
    promptSymbol,
    showCategories,
    paging,
  ];

  static const List<PluginOption<Object>> lookSection = [
    spacing,
    textSize,
    blur,
    dim,
    configBlur,
    highlightIcons,
    tooltips,
    theme,
    opacity,
    accent,
    accentHex,
    fontSize,
    labelLines,
  ];

  static const List<PluginOption<Object>> motionSection = [
    slideDirection,
    selectionMotion,
    favoritesMotion,
    pageMotion,
    iconAnimation,
    animateIcons,
    openStyle,
    closeStyle,
    stagger,
    hover,
    searchTween,
    modeCrossfade,
    launchPulse,
    speed,
    reduceMotion,
  ];

  /// The Tabs tab's switches. Its reset never touches the tabs or the
  /// favorites themselves.
  static const List<PluginOption<Object>> tabsSection = [
    showTabBar,
    favoritesFirst,
  ];

  /// The hidden list has its own "Restore all" button.
  static const List<PluginOption<Object>> behaviorSection = [
    showFavorites,
    showRecent,
    clickOutside,
    powerButtons,
    powerMenu,
    buttonLabels,
    pluginResults,
    searchScope,
    fuzzy,
    rememberQuery,
  ];
}

/// The Look tab's choices.
enum ThemeChoice {
  follow('follow'),
  dark('dark'),
  light('light'),
  solid('solid');

  const ThemeChoice(this.value);

  final String value;

  static ThemeChoice parse(String value) => values.firstWhere(
    (choice) => choice.value == value,
    orElse: () => follow,
  );
}

/// Text size multipliers for the Look tab's S, M and L.
const Map<String, double> fontScales = {'s': 0.9, 'm': 1, 'l': 1.15};

/// Every option the panel reads while drawing, read once per build.
final class LauncherPrefs {
  const LauncherPrefs({
    required this.mode,
    required this.position,
    required this.sizes,
    required this.columns,
    required this.iconSize,
    required this.showFavorites,
    required this.showRecent,
    required this.secondaryText,
    required this.promptSymbol,
    required this.favorites,
    required this.showCategories,
    required this.pages,
    required this.theme,
    required this.opacity,
    required this.customAccent,
    required this.fontScale,
    required this.labelLines,
    required this.motion,
    required this.pluginResults,
    required this.search,
    required this.rememberQuery,
    required this.hidden,
    this.spacing = 16,
    this.gridRows = 4,
    this.tabs = TabsCodec.defaults,
    this.showTabBar = true,
    this.favoritesFirst = false,
  });

  factory LauncherPrefs.watch(WidgetRef ref, {int? columns}) {
    final symbol = watchOption(ref, LauncherOptions.promptSymbol);
    return LauncherPrefs(
      mode: LauncherMode.parse(watchOption(ref, LauncherOptions.mode)),
      position: PositionChoice.parse(
        watchOption(ref, LauncherOptions.position),
      ),
      sizes: LayoutSizes(
        gridWidth: watchOption(ref, LauncherOptions.gridWidth),
        gridHeight: watchOption(ref, LauncherOptions.gridHeight),
        rofiHeight: watchOption(ref, LauncherOptions.rofiHeight),
        rofiWidth: watchOption(ref, LauncherOptions.rofiWidth),
        rofiRows: watchOption(ref, LauncherOptions.rofiRows).round(),
      ),
      columns: columns ?? watchOption(ref, LauncherOptions.columns).round(),
      iconSize: _iconSize(watchOption(ref, LauncherOptions.iconSize)),
      showFavorites: watchOption(ref, LauncherOptions.showFavorites),
      showRecent: watchOption(ref, LauncherOptions.showRecent),
      secondaryText: watchOption(ref, LauncherOptions.secondaryText),
      promptSymbol: LauncherOptions.promptSymbols.contains(symbol)
          ? symbol
          : LauncherOptions.promptSymbol.initial,
      favorites: favoritesCodec.decode(
        watchOption(ref, LauncherOptions.favorites),
      ),
      showCategories: watchOption(ref, LauncherOptions.showCategories),
      pages: watchOption(ref, LauncherOptions.paging) == 'pages',
      theme: ThemeChoice.parse(watchOption(ref, LauncherOptions.theme)),
      opacity: watchOption(
        ref,
        LauncherOptions.opacity,
      ).clamp(LauncherOptions.opacity.min, 1).toDouble(),
      customAccent: watchOption(ref, LauncherOptions.accent) == 'custom'
          ? watchOption(ref, LauncherOptions.accentHex)
          : null,
      fontScale:
          (fontScales[watchOption(ref, LauncherOptions.fontSize)] ?? 1) *
          watchOption(ref, LauncherOptions.textSize) /
          14,
      labelLines: watchOption(ref, LauncherOptions.labelLines) == '2' ? 2 : 1,
      motion: MotionPrefs(
        selection: watchOption(ref, LauncherOptions.selectionMotion),
        favorites: watchOption(ref, LauncherOptions.favoritesMotion),
        page: watchOption(ref, LauncherOptions.pageMotion),
        openStyle: OpenStyle.parse(watchOption(ref, LauncherOptions.openStyle)),
        closeStyle: OpenStyle.parse(
          watchOption(ref, LauncherOptions.closeStyle),
        ),
        stagger: watchOption(ref, LauncherOptions.stagger),
        hover: HoverEffect.parse(watchOption(ref, LauncherOptions.hover)),
        searchTween: watchOption(ref, LauncherOptions.searchTween),
        modeCrossfade: watchOption(ref, LauncherOptions.modeCrossfade),
        launchPulse: watchOption(ref, LauncherOptions.launchPulse),
        speed: watchOption(ref, LauncherOptions.speed),
        reduce: watchOption(ref, LauncherOptions.reduceMotion),
      ),
      pluginResults: watchOption(ref, LauncherOptions.pluginResults),
      search: SearchOptions(
        nameOnly: watchOption(ref, LauncherOptions.searchScope) == 'name',
        fuzzy: watchOption(ref, LauncherOptions.fuzzy),
      ),
      rememberQuery: watchOption(ref, LauncherOptions.rememberQuery),
      spacing: watchOption(ref, LauncherOptions.spacing),
      gridRows: watchOption(ref, LauncherOptions.gridRows).round(),
      hidden: hiddenCodec.decode(watchOption(ref, LauncherOptions.hidden)),
      tabs: TabsCodec.decode(watchOption(ref, LauncherOptions.tabs)),
      showTabBar: watchOption(ref, LauncherOptions.showTabBar),
      favoritesFirst: watchOption(ref, LauncherOptions.favoritesFirst),
    );
  }

  /// The person's tabs; the default when nothing valid is saved.
  final List<LauncherTab> tabs;
  final bool showTabBar;
  final bool favoritesFirst;

  /// All shows the favorites first: asked for, or forced because the
  /// Favorites tab was deleted (the star still works).
  bool get favoritesFirstInAll =>
      favoritesFirst || !TabEdits.hasFavorites(tabs);

  /// The tabs, read outside a build.
  static List<LauncherTab> tabsOf(ShellSettings settings) =>
      TabsCodec.decode(LauncherOptions.tabs.read(settings));

  final double spacing;
  final int gridRows;
  final LauncherMode mode;
  final PositionChoice position;
  final LayoutSizes sizes;
  final int columns;
  final double iconSize;
  final bool showFavorites;
  final bool showRecent;
  final bool secondaryText;
  final String promptSymbol;
  final List<String> favorites;
  final bool showCategories;

  /// Grid pages instead of one scrolling grid.
  final bool pages;
  final ThemeChoice theme;
  final double opacity;

  /// The custom accent text when the user picked one, else null.
  final String? customAccent;
  final double fontScale;
  final int labelLines;
  final MotionPrefs motion;
  final bool pluginResults;
  final SearchOptions search;
  final bool rememberQuery;
  final List<String> hidden;

  /// The saved favorites, read outside a build.
  static List<String> favoritesOf(ShellSettings settings) =>
      favoritesCodec.decode(LauncherOptions.favorites.read(settings));

  /// The hidden apps, read outside a build.
  static List<String> hiddenOf(ShellSettings settings) =>
      hiddenCodec.decode(LauncherOptions.hidden.read(settings));

  /// Icon sizes come in steps of 8 (40, 48, 56, 64).
  static double _iconSize(double value) => value.clamp(24, 80).toDouble();
}

/// Versioned and idempotent. Must run after settings sync, outside build.
void migrateIconMotion(WidgetRef ref) {
  final settings = ref.read(shellSettingsProvider);
  if (LauncherOptions.motionMigration.read(settings) >= 1) return;
  final controller = ref.read(shellSettingsProvider.notifier);
  final saved = LauncherOptions.iconAnimation.read(settings);
  if (saved == 'Shake' || saved == 'Shuffle') {
    controller.setPluginOption(LauncherOptions.iconAnimation.id, 'None');
  }
  controller.setPluginOption(LauncherOptions.motionMigration.id, 1);
}

final launcherPreviewProvider =
    NotifierProvider<LauncherPreview, Map<String, Object>>(LauncherPreview.new);

class LauncherPreview extends Notifier<Map<String, Object>> {
  @override
  Map<String, Object> build() => {};
  void set(String id, Object? value) {
    state = {...state}..remove(id);
    if (value != null) state = {...state, id: value};
  }

  void clear() => state = {};
}

T watchOption<T extends Object>(WidgetRef ref, PluginOption<T> option) {
  final preview = ref.watch(
    launcherPreviewProvider.select((values) => values[option.id]),
  );
  final saved = option.watch(ref);
  return option.accept(preview) ?? saved;
}

/// Each control has its own physical domain. Existing values stay unchanged
/// until the user edits them; icon sizes intentionally have unequal steps.
List<double> sliderValues(SliderOption option) {
  if (option == LauncherOptions.iconSize) return [24, 32, 48, 56, 64, 80];
  final step = option == LauncherOptions.textSize
      ? 1.0
      : option == LauncherOptions.spacing
      ? 4.0
      : option == LauncherOptions.blur
      ? .1
      : option == LauncherOptions.dim
      ? .05
      : option.step ?? 1;
  return [
    for (var i = 0; i <= ((option.max - option.min) / step).round(); i++)
      // Rounded so 0.40 + 9 × 0.05 is stored as 0.85, not 0.8500000000000001.
      ((option.min + i * step).clamp(option.min, option.max) * 1e6).round() /
          1e6,
  ];
}

String sliderValueLabel(SliderOption option, double v) {
  final name = sliderMajorLabels(option)[v];
  final unit =
      option == LauncherOptions.opacity || option == LauncherOptions.dim
      ? '${(v * 100).round()}%'
      : option == LauncherOptions.speed
      ? '${v.toStringAsFixed(2)}×'
      : option == LauncherOptions.blur
      ? v.toStringAsFixed(1)
      : option == LauncherOptions.columns
      ? '${v.round()} columns'
      : option == LauncherOptions.gridRows || option == LauncherOptions.rofiRows
      ? '${v.round()} rows'
      : '${v.round()} px';
  return name == null ? unit : '$name · $unit';
}

Map<double, String> sliderMajorLabels(SliderOption option) {
  if (option == LauncherOptions.iconSize) {
    return {
      24: 'Tiny',
      32: 'Small',
      48: 'Medium',
      56: 'Large',
      64: 'Extra large',
      80: 'Huge',
    };
  }
  if (option == LauncherOptions.speed) {
    return {.5: 'Relaxed', 1: 'Normal', 2: 'Fast'};
  }
  if (option == LauncherOptions.opacity) {
    return {.40: 'Clear', .85: 'Balanced', 1: 'Solid'};
  }
  if (option == LauncherOptions.blur) {
    return {0: 'Subtle', .5: 'Balanced', 1: 'Strong'};
  }
  if (option == LauncherOptions.spacing) {
    return {8: 'Tight', 16: 'Balanced', 32: 'Airy'};
  }
  if (option == LauncherOptions.textSize) {
    return {12: 'Small', 14: 'Standard', 20: 'Large'};
  }
  if (option == LauncherOptions.dim) {
    return {0: 'None', .25: 'Soft', .4: 'Medium', .6: 'Deep'};
  }
  final count = [
    LauncherOptions.columns,
    LauncherOptions.gridRows,
    LauncherOptions.rofiRows,
  ].contains(option);
  if (count) {
    return {
      option.min: '${option.min.round()}',
      option.initial: '${option.initial.round()}',
      option.max: '${option.max.round()}',
    };
  }
  final width = [
    LauncherOptions.gridWidth,
    LauncherOptions.rofiWidth,
  ].contains(option);
  return {
    option.min: width ? 'Compact' : 'Short',
    option.initial: 'Balanced',
    option.max: width ? 'Wide' : 'Tall',
  };
}
