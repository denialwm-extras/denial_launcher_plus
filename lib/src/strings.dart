/// Launcher+'s own text, in English. The host's [LauncherStrings] cover the
/// shared launcher text (search, loading, launch); these cover what only
/// Launcher+ shows.
library;

import 'package:flutter/widgets.dart';

import 'model/catalog.dart';
import 'model/tabs.dart';

/// The shell's locale as `language` or `language_COUNTRY`, `en` when there
/// is none.
String localeOf(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  if (locale == null) return 'en';
  final country = locale.countryCode;
  return country == null || country.isEmpty
      ? locale.languageCode
      : '${locale.languageCode}_$country';
}

final class PlusStrings {
  const PlusStrings._({
    required this.settingsTitle,
    required this.openSettings,
    required this.closeSettings,
    required this.layoutTab,
    required this.lookTab,
    required this.motionTab,
    required this.favoritesTab,
    required this.behaviorTab,
    required this.resetSection,
    required this.mode,
    required this.modeGrid,
    required this.modeRofi,
    required this.position,
    required this.positionLayout,
    required this.positionCenter,
    required this.positionTop,
    required this.positionRise,
    required this.positionFollow,
    required this.fitPanel,
    required this.fitPanelHint,
    required this.gridSection,
    required this.rofiSection,
    required this.width,
    required this.height,
    required this.columns,
    required this.iconSize,
    required this.showFavorites,
    required this.showRecent,
    required this.showCategories,
    required this.paging,
    required this.pagingScroll,
    required this.pagingPages,
    required this.visibleRows,
    required this.secondaryText,
    required this.searchSymbol,
    required this.searchSymbolNone,
    required this.on,
    required this.off,
    required this.decrease,
    required this.increase,
    required this.theme,
    required this.themeFollow,
    required this.themeDark,
    required this.themeLight,
    required this.themeSolid,
    required this.opacity,
    required this.opacityHint,
    required this.accent,
    required this.accentDenial,
    required this.accentCustom,
    required this.accentHexHint,
    required this.fontSize,
    required this.labelLines,
    required this.lookNote,
    required this.openStyle,
    required this.closeStyle,
    required this.styleAuto,
    required this.styleFade,
    required this.styleScale,
    required this.styleSlideUp,
    required this.styleNone,
    required this.stagger,
    required this.hover,
    required this.hoverLift,
    required this.hoverGlow,
    required this.hoverWash,
    required this.hoverLiftHelp,
    required this.stageHeading,
    required this.dimBackground,
    required this.blurBackground,
    required this.blurBackgroundHelp,
    required this.clickOutside,
    required this.searchTween,
    required this.modeCrossfade,
    required this.launchPulse,
    required this.speed,
    required this.reduceMotion,
    required this.systemReducedMotion,
    required this.pluginResults,
    required this.searchScope,
    required this.scopeAll,
    required this.scopeName,
    required this.fuzzy,
    required this.rememberQuery,
    required this.hiddenApps,
    required this.noHiddenApps,
    required this.restore,
    required this.restoreAll,
    required this.behaviorNote,
    required this.favoritesRow,
    required this.addApp,
    required this.filterApps,
    required this.favoritesFull,
    required this.noFavorites,
    required this.favoritesHint,
    required this.notInstalled,
    required this.moveUp,
    required this.moveDown,
    required this.remove,
    required this.noMatches,
    required this.pressEscToClear,
    required this.noAppsMatchPrefix,
    required this.launch,
    required this.addFavorite,
    required this.removeFavorite,
    required this.hideApp,
    required this.itemMenu,
    required this.page,
    required this.categories,
  });

  static const PlusStrings english = PlusStrings._(
    settingsTitle: 'Launcher+ settings',
    openSettings: 'Launcher+ settings (Ctrl+,)',
    closeSettings: 'Close settings',
    layoutTab: 'Layout',
    lookTab: 'Look',
    motionTab: 'Motion',
    favoritesTab: 'Favorites',
    behaviorTab: 'Behavior',
    resetSection: 'Reset this section',
    mode: 'Mode',
    modeGrid: 'App grid',
    modeRofi: 'Rofi',
    position: 'Position',
    positionLayout: 'Default for this mode',
    positionCenter: 'Center',
    positionTop: 'Top center',
    positionRise: 'Rise to center (full screen)',
    positionFollow: 'Same as Denial',
    fitPanel: 'Fit panel',
    fitPanelHint: 'Fits the panel to this mode',
    gridSection: 'App grid',
    rofiSection: 'Rofi',
    width: 'Width',
    height: 'Height',
    columns: 'Columns',
    iconSize: 'Icon size',
    showFavorites: 'Show favorites',
    showRecent: 'Show recent apps',
    showCategories: 'Show categories',
    paging: 'Browse with',
    pagingScroll: 'Scroll',
    pagingPages: 'Pages',
    visibleRows: 'Visible rows',
    secondaryText: 'Extra info on the right',
    searchSymbol: 'Search symbol',
    searchSymbolNone: 'None',
    on: 'On',
    off: 'Off',
    decrease: 'Decrease',
    increase: 'Increase',
    theme: 'Theme',
    themeFollow: 'Follow Denial',
    themeDark: 'Dark glass',
    themeLight: 'Light glass',
    themeSolid: 'Solid',
    opacity: 'Panel opacity',
    opacityHint: 'For dark and light glass',
    accent: 'Highlight color',
    accentDenial: "Denial's color",
    accentCustom: 'Custom',
    accentHexHint: 'Color code (#RRGGBB)',
    fontSize: 'Font size',
    labelLines: 'Lines for app names',
    lookNote: "Blur and rounded corners are set in Denial's own settings.",
    openStyle: 'Open style',
    closeStyle: 'Close style',
    styleAuto: 'Auto',
    styleFade: 'Fade',
    styleScale: 'Scale',
    styleSlideUp: 'Slide up',
    styleNone: 'None',
    stagger: 'Icons appear one by one',
    hover: 'Hover effect',
    hoverLift: 'Lift',
    hoverGlow: 'Glow',
    hoverWash: 'Highlight',
    hoverLiftHelp: 'Raises the icon slightly. Paused while scrolling.',
    stageHeading: 'Background behind Launcher+',
    dimBackground: 'Dim background',
    blurBackground: 'Blur background',
    blurBackgroundHelp: "Uses Denial's transparency setting",
    clickOutside: 'Click outside to close',
    searchTween: 'Fade results while typing',
    modeCrossfade: 'Smooth switch between modes',
    launchPulse: 'Pulse when an app opens',
    speed: 'Speed',
    reduceMotion: 'Reduce motion',
    systemReducedMotion: 'Denial asks for reduced motion, so motion is off.',
    pluginResults: 'Results from other plugins',
    searchScope: 'Search matches',
    scopeAll: 'Name, keywords, categories',
    scopeName: 'Name only',
    fuzzy: 'Accept similar names',
    rememberQuery: 'Remember last search',
    hiddenApps: 'Hidden apps',
    noHiddenApps: 'No hidden apps. Right click an app to hide it.',
    restore: 'Restore',
    restoreAll: 'Restore all',
    behaviorNote: 'Launcher+ always closes after it opens an app.',
    favoritesRow: 'Favorites',
    addApp: '+ Add app',
    filterApps: 'Filter apps',
    favoritesFull: 'Favorites are full (20 apps).',
    noFavorites: 'No favorites yet.',
    favoritesHint: 'Ctrl+D adds the selected app to favorites',
    notInstalled: 'not installed',
    moveUp: 'Move up',
    moveDown: 'Move down',
    remove: 'Remove',
    noMatches: 'No matches',
    pressEscToClear: 'Press Esc to clear',
    noAppsMatchPrefix: 'No apps found for',
    launch: 'Launch',
    addFavorite: 'Add to favorites',
    removeFavorite: 'Remove from favorites',
    hideApp: 'Hide from Launcher+',
    itemMenu: 'App menu',
    page: 'Page',
    categories: {
      AppCategory.all: 'All',
      AppCategory.internet: 'Internet',
      AppCategory.development: 'Development',
      AppCategory.media: 'Media',
      AppCategory.graphics: 'Graphics',
      AppCategory.games: 'Games',
      AppCategory.office: 'Office',
      AppCategory.education: 'Education',
      AppCategory.system: 'System',
      AppCategory.utilities: 'Utilities',
    },
  );

  /// English text for all locales.
  static PlusStrings forLocale(String locale) => english;

  static PlusStrings of(BuildContext context) => forLocale(localeOf(context));

  final String settingsTitle;
  final String openSettings;
  final String closeSettings;
  final String layoutTab;
  final String lookTab;
  final String motionTab;
  final String favoritesTab;
  final String behaviorTab;
  final String resetSection;
  final String mode;
  final String modeGrid;
  final String modeRofi;
  final String position;
  final String positionLayout;
  final String positionCenter;
  final String positionTop;
  final String positionRise;
  final String positionFollow;
  final String fitPanel;
  final String fitPanelHint;
  final String gridSection;
  final String rofiSection;
  final String width;
  final String height;
  final String columns;
  final String iconSize;
  final String showFavorites;
  final String showRecent;
  final String showCategories;
  final String paging;
  final String pagingScroll;
  final String pagingPages;
  final String visibleRows;
  final String secondaryText;
  final String searchSymbol;
  final String searchSymbolNone;
  final String on;
  final String off;
  final String decrease;
  final String increase;
  final String theme;
  final String themeFollow;
  final String themeDark;
  final String themeLight;
  final String themeSolid;
  final String opacity;
  final String opacityHint;
  final String accent;
  final String accentDenial;
  final String accentCustom;
  final String accentHexHint;
  final String fontSize;
  final String labelLines;
  final String lookNote;
  final String openStyle;
  final String closeStyle;
  final String styleAuto;
  final String styleFade;
  final String styleScale;
  final String styleSlideUp;
  final String styleNone;
  final String stagger;
  final String hover;
  final String hoverLift;
  final String hoverGlow;
  final String hoverWash;
  final String hoverLiftHelp;
  final String stageHeading;
  final String dimBackground;
  final String blurBackground;
  final String blurBackgroundHelp;
  final String clickOutside;
  final String searchTween;
  final String modeCrossfade;
  final String launchPulse;
  final String speed;
  final String reduceMotion;
  final String systemReducedMotion;
  final String pluginResults;
  final String searchScope;
  final String scopeAll;
  final String scopeName;
  final String fuzzy;
  final String rememberQuery;
  final String hiddenApps;
  final String noHiddenApps;
  final String restore;
  final String restoreAll;
  final String behaviorNote;
  final String favoritesRow;
  final String addApp;
  final String filterApps;
  final String favoritesFull;
  final String noFavorites;
  final String favoritesHint;
  final String notInstalled;
  final String moveUp;
  final String moveDown;
  final String remove;
  final String noMatches;
  final String pressEscToClear;
  final String noAppsMatchPrefix;
  final String launch;
  final String addFavorite;
  final String removeFavorite;
  final String hideApp;
  final String itemMenu;
  final String page;
  final Map<AppCategory, String> categories;

  String noAppsMatch(String query) => '$noAppsMatchPrefix "$query"';
  String matchCount(int shown, int total) => '$shown/$total';
  String pageOf(int page, int count) => '${this.page} $page/$count';
}

/// Motion tab label for the saved `auto` style: Launcher+'s own scale.
const launcherMotionAutoLabel = 'Scale (auto)';

/// Motion tab label for the saved `scale` style.
const launcherMotionScaleLabel = 'Scale';

/// Note at the top of the Motion section.
const launcherMotionNote =
    'Choose how Launcher+ opens and closes. Denial may add its own effect too.';

/// Returns [value] as-is in English.
String localText(BuildContext context, String value) => value;

/// Text for the launcher tabs, in English.
final class TabStrings {
  const TabStrings._();

  static const en = TabStrings._();

  static TabStrings of(BuildContext context) => en;

  String get all => 'All';
  String get tabsTitle => 'Tabs';
  String get newTab => 'New tab';
  String get tabName => 'Tab name';
  String get duplicate => 'A tab with this name already exists';
  String get restoreFavorites => 'Restore Favorites';
  String get rename => 'Rename';
  String get moveLeft => 'Move left';
  String get moveRight => 'Move right';
  String get deleteTab => 'Delete tab';
  String get undo => 'Undo';
  String get tabsMenu => 'Tabs';
  String get back => 'Back';
  String get addToNewTab => 'Add to new tab…';
  String get open => 'Open';
  String get showTabBar => 'Show tab bar';
  String get favoritesFirst => 'Favorites first in All';
  String get favoritesFirstForced => 'Because there is no Favorites tab';
  String get noTabs => 'No tabs. Create one with New tab.';
  String get favoritesDeleted =>
      'Favorites tab deleted. Favorites now appear first in All.';
  String get clearSearch => 'Clear search';
  String get favorites => 'Favorites';
  String get tabMenu => 'Tab menu';
  String get tabStrip => 'Tabs';
  String get restoreLimit => 'Remove a tab to restore this one.';
  String get viewTabs => 'View tabs';
  String get invalidDelete => 'Tab data is invalid. Nothing was deleted.';
  String get invalidJournal =>
      'Deleted tabs could not be read. Nothing was changed.';
  String get invalidRestore => 'Tab data is invalid. Nothing was restored.';
  String restored(String name) => 'Restored $name.';
  String restoreConflict(String name) =>
      'A tab named $name already exists. Rename to restore.';
  String validationError(String message) => 'Error: $message';
  String get noApps => 'No apps';

  /// The Favorites tab keeps its stored English name until renamed.
  String nameOf(LauncherTab tab) =>
      tab.isFavorites && tab.name == 'Favorites' ? favorites : tab.name;

  String deleted(String name) => '$name deleted. Apps were not removed.';
  String emptyTab(String name) =>
      'No apps in $name yet. Right-click an app in All and choose Add to '
      '$name.';
  String addTo(String name) => 'Add to $name';
  String addedTo(String name) => 'Added to $name';
  String removeFrom(String name) => 'Remove from $name';
  String removedFrom(String name) => 'Removed from $name';
  String appCount(int count) => count == 1 ? '1 app' : '$count apps';
  String noMatch(String query) => 'No apps found for "$query".';
}
