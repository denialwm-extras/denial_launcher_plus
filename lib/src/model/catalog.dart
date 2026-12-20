/// The launcher's data model, in plain Dart so it is tested without a host.
///
/// Both layouts (the app grid and the Rofi list) read the same model: the
/// apps that match a query, the favorites and the recent apps.
library;

import 'dart:convert';

/// One application as the model sees it. Mirrors `LauncherApplication`.
final class AppEntry {
  const AppEntry({
    required this.id,
    required this.name,
    required this.searchableText,
  });

  /// Opaque host ID, shared with recent history and favorites.
  final String id;
  final String name;

  /// Lowercase metadata the host prepared for searching.
  final String searchableText;

  @override
  bool operator ==(Object other) =>
      other is AppEntry &&
      other.id == id &&
      other.name == name &&
      other.searchableText == searchableText;

  @override
  int get hashCode => Object.hash(id, name, searchableText);

  @override
  String toString() => 'AppEntry($id)';
}

/// The most favorites the launcher keeps.
const int maximumFavorites = 20;

/// The most favorites or recent apps the Rofi list shows with no query.
const int rofiSectionLimit = 8;

/// Normalizes what the user typed for matching.
String normalizeQuery(String query) => query.trim().toLowerCase();

/// Sorts by name, ignoring case, then by ID so the order is stable.
int compareByName(AppEntry a, AppEntry b) {
  final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return byName != 0 ? byName : a.id.compareTo(b.id);
}

/// How the search matches apps.
final class SearchOptions {
  const SearchOptions({this.nameOnly = false, this.fuzzy = false});

  /// Match the name only, not keywords, categories or the ID.
  final bool nameOnly;

  /// Also match names that hold the query's letters in order, with gaps
  /// ("ffx" finds Firefox). Those rank last.
  final bool fuzzy;
}

/// The apps that match [query], best first.
///
/// With no query every app comes back, sorted by name. Otherwise an app
/// matches when every word of the query is in its searchable text (or only
/// its name, with [SearchOptions.nameOnly]). A name that starts with the
/// query ranks first, then a word in the name that starts with it, then a
/// name that contains it, then any other match, then fuzzy matches. Ties
/// keep name order.
List<AppEntry> searchApps(
  Iterable<AppEntry> apps,
  String query, [
  SearchOptions options = const SearchOptions(),
]) {
  final normalized = normalizeQuery(query);
  final sorted = apps.toList()..sort(compareByName);
  if (normalized.isEmpty) return List.unmodifiable(sorted);
  final terms = normalized
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty)
      .toList(growable: false);
  final compact = terms.join();
  final ranked = <(int, int, AppEntry)>[];
  for (var index = 0; index < sorted.length; index += 1) {
    final app = sorted[index];
    final name = app.name.toLowerCase();
    final haystack = options.nameOnly ? name : '${app.searchableText} $name';
    if (terms.every(haystack.contains)) {
      ranked.add((_rank(name, normalized), index, app));
    } else if (options.fuzzy && isSubsequence(compact, name)) {
      ranked.add((4, index, app));
    }
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return List.unmodifiable(ranked.map((entry) => entry.$3));
}

/// Whether [needle]'s characters appear in [haystack] in order.
bool isSubsequence(String needle, String haystack) {
  if (needle.isEmpty) return true;
  var at = 0;
  for (final unit in haystack.codeUnits) {
    if (unit == needle.codeUnitAt(at)) {
      at += 1;
      if (at == needle.length) return true;
    }
  }
  return false;
}

int _rank(String name, String query) {
  if (name.startsWith(query)) return 0;
  if (RegExp('(^|[\\s\\-_.])${RegExp.escape(query)}').hasMatch(name)) {
    return 1;
  }
  if (name.contains(query)) return 2;
  return 3;
}

/// Where [query] appears in [name], ignoring case, for highlighting.
/// Null when the name does not contain it.
({int start, int end})? matchRange(String name, String query) {
  final normalized = normalizeQuery(query);
  if (normalized.isEmpty) return null;
  final start = name.toLowerCase().indexOf(normalized);
  if (start < 0) return null;
  return (start: start, end: start + normalized.length);
}

/// A list of app IDs kept in one plugin option as JSON text. Favorites and
/// hidden apps both use it.
final class IdListCodec {
  const IdListCodec(this.limit);

  /// The most IDs the list keeps.
  final int limit;

  /// Reads the stored text. Anything that is not a list of non-empty strings
  /// is dropped; duplicates keep their first place; at most [limit] stay.
  List<String> decode(String stored) {
    if (stored.trim().isEmpty) return const [];
    Object? parsed;
    try {
      parsed = jsonDecode(stored);
    } on FormatException {
      return const [];
    }
    if (parsed is! List) return const [];
    final seen = <String>{};
    final ids = <String>[];
    for (final value in parsed) {
      if (value is! String || value.isEmpty || !seen.add(value)) continue;
      ids.add(value);
      if (ids.length == limit) break;
    }
    return List.unmodifiable(ids);
  }

  String encode(List<String> ids) => jsonEncode(clean(ids));

  /// The same cleanup as [decode], for a list already in memory.
  List<String> clean(List<String> ids) {
    final seen = <String>{};
    return [
      for (final id in ids)
        if (id.isNotEmpty && seen.add(id)) id,
    ].take(limit).toList(growable: false);
  }

  /// Adds [id] at the end, or removes it when it is there. A full list stays
  /// as it is.
  List<String> toggle(List<String> ids, String id) {
    if (ids.contains(id)) return [...ids]..remove(id);
    if (ids.length >= limit || id.isEmpty) return [...ids];
    return [...ids, id];
  }

  /// Moves the ID at [index] by [delta] places, within the list.
  List<String> move(List<String> ids, int index, int delta) {
    if (index < 0 || index >= ids.length) return [...ids];
    final target = (index + delta).clamp(0, ids.length - 1);
    final next = [...ids];
    final id = next.removeAt(index);
    next.insert(target, id);
    return next;
  }
}

/// The most apps the hidden list keeps.
const int maximumHidden = 500;

/// Favorites: at most [maximumFavorites], in the user's order.
const IdListCodec favoritesCodec = IdListCodec(maximumFavorites);

/// Apps hidden from the launcher with "Hide from launcher".
const IdListCodec hiddenCodec = IdListCodec(maximumHidden);

/// Short names kept from earlier versions.
abstract final class FavoritesCodec {
  static List<String> decode(String stored) => favoritesCodec.decode(stored);
  static String encode(List<String> ids) => favoritesCodec.encode(ids);
  static List<String> decodeList(List<String> ids) => favoritesCodec.clean(ids);
  static List<String> toggle(List<String> ids, String id) =>
      favoritesCodec.toggle(ids, id);
  static List<String> move(List<String> ids, int index, int delta) =>
      favoritesCodec.move(ids, index, delta);
}

/// [apps] without the hidden ones.
List<AppEntry> withoutHidden(List<AppEntry> apps, Iterable<String> hidden) {
  final skip = hidden.toSet();
  if (skip.isEmpty) return apps;
  return List.unmodifiable(apps.where((app) => !skip.contains(app.id)));
}

/// The installed apps for [ids], in that order. IDs of apps that are not
/// installed are skipped.
List<AppEntry> resolveIds(
  Iterable<String> ids,
  Map<String, AppEntry> byId, {
  int? limit,
  Set<String> exclude = const {},
}) {
  final result = <AppEntry>[];
  for (final id in ids) {
    final app = byId[id];
    if (app == null || exclude.contains(id)) continue;
    if (result.any((entry) => entry.id == id)) continue;
    result.add(app);
    if (limit != null && result.length >= limit) break;
  }
  return result;
}

/// Why an app is in a list. Only the Rofi list shows it.
enum EntrySection { favorite, recent, match, result }

/// One line of the Rofi list or one tile of the grid.
final class LauncherItem {
  const LauncherItem(this.app, this.section);
  final AppEntry app;
  final EntrySection section;
}

/// What the grid shows: an optional top row (favorites, or recent apps when
/// there are no favorites) and the catalog below it.
final class GridContents {
  const GridContents({
    required this.topRow,
    required this.topRowSection,
    required this.catalog,
  });

  final List<AppEntry> topRow;
  final EntrySection? topRowSection;
  final List<AppEntry> catalog;

  /// Every tile in keyboard order: the top row, then the catalog.
  List<LauncherItem> get items => [
    for (final app in topRow) LauncherItem(app, topRowSection!),
    for (final app in catalog) LauncherItem(app, EntrySection.match),
  ];

  /// How many tiles each row holds, for arrow-key movement.
  List<int> rowLengths(int columns) {
    final rows = <int>[if (topRow.isNotEmpty) topRow.length];
    for (var start = 0; start < catalog.length; start += columns) {
      rows.add((catalog.length - start).clamp(0, columns));
    }
    return rows;
  }
}

/// Builds the grid for one state of the launcher.
GridContents gridContents({
  required List<AppEntry> apps,
  required List<String> favorites,
  required List<String> recent,
  required String query,
  required int columns,
  required bool showFavorites,
  required bool showRecent,
  bool favoritesOnly = false,
  List<String>? tab,
  List<AppEntry> pluginResults = const [],
  SearchOptions search = const SearchOptions(),
  AppCategory category = AppCategory.all,
}) {
  // A tab shows its own apps in its own order; Favorites is the tab of the
  // favorites list.
  final tabIds = tab ?? (favoritesOnly ? favorites : null);
  final matches = searchApps(apps, query, search);
  final searching = normalizeQuery(query).isNotEmpty;
  final catalog = _withResults(
    searching || category == AppCategory.all
        ? matches
        : [
            for (final app in matches)
              if (categoriesOf(app).contains(category)) app,
          ],
    pluginResults,
  );
  if (searching) {
    return GridContents(
      topRow: const [],
      topRowSection: null,
      catalog: catalog,
    );
  }
  final byId = {for (final app in apps) app.id: app};
  if (tabIds != null) {
    return GridContents(
      topRow: const [],
      topRowSection: null,
      catalog: resolveIds(tabIds, byId, limit: tabIds.length)
          .where(
            (app) =>
                category == AppCategory.all ||
                categoriesOf(app).contains(category),
          )
          .toList(),
    );
  }
  if (showFavorites) {
    final row = resolveIds(favorites, byId, limit: favorites.length);
    if (row.isNotEmpty) {
      return GridContents(
        topRow: row,
        topRowSection: EntrySection.favorite,
        catalog: catalog.where((app) => !favorites.contains(app.id)).toList(),
      );
    }
  }
  if (showRecent) {
    final row = resolveIds(recent, byId, limit: columns);
    if (row.isNotEmpty) {
      return GridContents(
        topRow: row,
        topRowSection: EntrySection.recent,
        catalog: catalog,
      );
    }
  }
  return GridContents(topRow: const [], topRowSection: null, catalog: catalog);
}

/// Builds the Rofi list for one state of the launcher. With no query it
/// shows favorites, then recent apps (at most [rofiSectionLimit] each); when
/// both are empty, every app.
List<LauncherItem> rofiItems({
  required List<AppEntry> apps,
  required List<String> favorites,
  required List<String> recent,
  required String query,
  required bool showFavorites,
  required bool showRecent,
  List<AppEntry> pluginResults = const [],
  SearchOptions search = const SearchOptions(),
}) {
  if (normalizeQuery(query).isNotEmpty) {
    final matches = searchApps(apps, query, search);
    return [
      for (final app in matches) LauncherItem(app, EntrySection.match),
      for (final app in _onlyNew(matches, pluginResults))
        LauncherItem(app, EntrySection.result),
    ];
  }
  final byId = {for (final app in apps) app.id: app};
  final favoriteApps = showFavorites
      ? resolveIds(favorites, byId, limit: rofiSectionLimit)
      : const <AppEntry>[];
  final recentApps = showRecent
      ? resolveIds(
          recent,
          byId,
          limit: rofiSectionLimit,
          exclude: {for (final app in favoriteApps) app.id},
        )
      : const <AppEntry>[];
  if (favoriteApps.isEmpty && recentApps.isEmpty) {
    return [
      for (final app in searchApps(apps, ''))
        LauncherItem(app, EntrySection.match),
    ];
  }
  return [
    for (final app in favoriteApps) LauncherItem(app, EntrySection.favorite),
    for (final app in recentApps) LauncherItem(app, EntrySection.recent),
    for (final app in searchApps(apps, '').where(
      (app) =>
          !favoriteApps.any((favorite) => favorite.id == app.id) &&
          !recentApps.any((recent) => recent.id == app.id),
    ))
      LauncherItem(app, EntrySection.match),
  ];
}

List<AppEntry> _withResults(List<AppEntry> matches, List<AppEntry> results) =>
    results.isEmpty ? matches : [...matches, ..._onlyNew(matches, results)];

List<AppEntry> _onlyNew(List<AppEntry> matches, List<AppEntry> results) {
  final ids = {for (final app in matches) app.id};
  return [
    for (final app in results)
      if (ids.add(app.id)) app,
  ];
}

/// Moves a grid selection one row up ([direction] -1) or down (+1), keeping
/// the column when the next row is long enough. Wraps around.
int moveVertically(List<int> rowLengths, int index, int direction) {
  if (rowLengths.isEmpty) return 0;
  var row = 0;
  var start = 0;
  while (row < rowLengths.length && index >= start + rowLengths[row]) {
    start += rowLengths[row];
    row += 1;
  }
  if (row >= rowLengths.length) return 0;
  final column = index - start;
  final targetRow = (row + direction) % rowLengths.length;
  var targetStart = 0;
  for (var i = 0; i < targetRow; i += 1) {
    targetStart += rowLengths[i];
  }
  return targetStart + column.clamp(0, rowLengths[targetRow] - 1);
}

/// Moves a selection by [delta] in a list of [count] items, wrapping.
int moveBy(int count, int index, int delta) =>
    count == 0 ? 0 : (index + delta) % count;

/// Moves a selection to the first or last of [count] items.
int edgeOf(int count, {required bool end}) =>
    count == 0 ? 0 : (end ? count - 1 : 0);

/// Moves a selection by a page of [pageSize] items without wrapping.
int moveByPage(int count, int index, int pageSize, int direction) =>
    count == 0 ? 0 : (index + direction * pageSize).clamp(0, count - 1);

// ---- Categories -----------------------------------------------------------

/// The grid's category chips. An app belongs to a category when its
/// searchable text holds one of the category's desktop-entry words. The host
/// mixes categories with keywords in that text, so this is a best guess.
enum AppCategory {
  all({}),
  internet({'network', 'webbrowser', 'email', 'chat', 'instantmessaging'}),
  development({'development', 'ide', 'debugger', 'revisioncontrol'}),
  media({'audiovideo', 'audio', 'video', 'player', 'music'}),
  graphics({'graphics', '2dgraphics', '3dgraphics', 'photography'}),
  games({'game'}),
  office({'office', 'wordprocessor', 'spreadsheet', 'presentation'}),
  education({'education', 'science'}),
  system({'system', 'settings', 'monitor', 'terminalemulator'}),
  utilities({'utility', 'accessories', 'archiving', 'texteditor'});

  const AppCategory(this.words);

  /// Lowercase desktop-entry category names that put an app here.
  final Set<String> words;
}

final RegExp _wordSplit = RegExp(r'[\s;,]+');

/// The categories [app] belongs to, never [AppCategory.all].
Set<AppCategory> categoriesOf(AppEntry app) {
  final words = app.searchableText.toLowerCase().split(_wordSplit).toSet();
  return {
    for (final category in AppCategory.values)
      if (category != AppCategory.all && category.words.any(words.contains))
        category,
  };
}

/// [AppCategory.all], then each category that has at least one of [apps],
/// in a fixed order.
List<AppCategory> availableCategories(Iterable<AppEntry> apps) {
  final found = <AppCategory>{};
  for (final app in apps) {
    found.addAll(categoriesOf(app));
  }
  return [
    AppCategory.all,
    for (final category in AppCategory.values)
      if (found.contains(category)) category,
  ];
}

// ---- Pages ----------------------------------------------------------------

/// How many grid rows of [rowExtent] fit in [height], with [spacing] between
/// them. At least one.
int rowsThatFit(double height, double rowExtent, double spacing) {
  if (!height.isFinite || rowExtent <= 0) return 1;
  return ((height + spacing) / (rowExtent + spacing)).floor().clamp(1, 1000);
}

/// The page that holds catalog item [index], with [perPage] items a page.
int pageOf(int index, int perPage) => perPage <= 0 ? 0 : index ~/ perPage;

/// How many pages [count] items fill.
int pageCount(int count, int perPage) =>
    perPage <= 0 || count == 0 ? 1 : (count + perPage - 1) ~/ perPage;
