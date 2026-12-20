/// The person's own tabs: named, ordered lists of app IDs. Pure Dart, so
/// tests can check every rule without a widget.
///
/// Stored as one JSON string option, `[{id, name, kind, apps}]`. "All" is
/// not a tab: it is the whole list and always exists. The Favorites tab
/// (`kind: favorites`) shows the favorites list (the star); its own `apps`
/// field stays empty, so the star and the tab can never disagree.
library;

import 'dart:convert';

enum TabKind {
  favorites('favorites'),
  custom('custom');

  const TabKind(this.value);

  final String value;

  static TabKind? parse(Object? value) {
    for (final kind in values) {
      if (kind.value == value) return kind;
    }
    return null;
  }
}

/// The most tabs kept; more are dropped on read.
const int maximumTabs = 30;

/// The most apps one custom tab keeps.
const int maximumTabApps = 500;

/// The longest tab name, in characters.
const int maximumTabName = 40;

/// Custom tabs shown inline in the app menu; from this many on, they move
/// into a "Tabs" submenu.
const int inlineTabRows = 6;

/// The ID of the Favorites tab.
const String favoritesTabId = 'favorites';

final class LauncherTab {
  const LauncherTab({
    required this.id,
    required this.name,
    required this.kind,
    this.apps = const [],
  });

  const LauncherTab.favorites({this.name = 'Favorites'})
    : id = favoritesTabId,
      kind = TabKind.favorites,
      apps = const [];

  final String id;
  final String name;
  final TabKind kind;

  /// App IDs in the tab's order. Always empty for the Favorites tab.
  final List<String> apps;

  bool get isFavorites => kind == TabKind.favorites;

  LauncherTab copyWith({String? name, List<String>? apps}) => LauncherTab(
    id: id,
    name: name ?? this.name,
    kind: kind,
    apps: isFavorites ? const [] : List.unmodifiable(apps ?? this.apps),
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.value,
    'apps': apps,
  };

  @override
  bool operator ==(Object other) =>
      other is LauncherTab &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      _sameList(other.apps, apps);

  @override
  int get hashCode => Object.hash(id, name, kind, Object.hashAll(apps));

  @override
  String toString() => 'LauncherTab($id, $name, ${kind.value}, $apps)';
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// What a read of the stored text found.
final class TabsRead {
  const TabsRead(this.tabs, {required this.fallback});

  final List<LauncherTab> tabs;

  /// The stored text was empty (first run) or not a JSON list: [tabs] is the
  /// default. Nothing is written back until the person changes a tab, so a
  /// broken value is never overwritten by a read.
  final bool fallback;
}

abstract final class TabsCodec {
  /// First run: one Favorites tab. The favorites list itself is untouched,
  /// so settings saved by older versions lose nothing.
  static const List<LauncherTab> defaults = [LauncherTab.favorites()];

  /// Reads the stored text, tolerating errors: an empty or broken value
  /// gives [defaults]; inside a valid list, broken entries are skipped,
  /// names are trimmed and cut, duplicate IDs keep their first place, a
  /// second Favorites tab is dropped, and app lists are cleaned. `[]` is
  /// valid: zero tabs.
  static TabsRead read(String stored) {
    if (stored.trim().isEmpty) {
      return const TabsRead(defaults, fallback: true);
    }
    Object? parsed;
    try {
      parsed = jsonDecode(stored);
    } on FormatException {
      return const TabsRead(defaults, fallback: true);
    }
    if (parsed is! List) return const TabsRead(defaults, fallback: true);
    final tabs = <LauncherTab>[];
    final ids = <String>{};
    var favorites = false;
    for (final entry in parsed) {
      if (tabs.length == maximumTabs) break;
      if (entry is! Map) continue;
      final kind = TabKind.parse(entry['kind']) ?? TabKind.custom;
      final rawName = entry['name'];
      final name = rawName is String ? cleanName(rawName) : '';
      if (kind == TabKind.favorites) {
        if (favorites) continue;
        favorites = true;
        ids.add(favoritesTabId);
        tabs.add(
          LauncherTab.favorites(name: name.isEmpty ? 'Favorites' : name),
        );
        continue;
      }
      final id = entry['id'];
      if (id is! String || id.isEmpty || id == favoritesTabId) continue;
      if (name.isEmpty || !ids.add(id)) continue;
      final rawApps = entry['apps'];
      final seen = <String>{};
      final apps = <String>[
        if (rawApps is List)
          for (final app in rawApps)
            if (app is String && app.isNotEmpty && seen.add(app)) app,
      ];
      tabs.add(
        LauncherTab(
          id: id,
          name: name,
          kind: TabKind.custom,
          apps: List.unmodifiable(apps.take(maximumTabApps)),
        ),
      );
    }
    return TabsRead(List.unmodifiable(tabs), fallback: false);
  }

  /// Avoid discarding malformed entries that tolerant display reads omitted.
  static bool canEdit(String stored) {
    if (stored.trim().isEmpty) return true;
    try {
      final rows = jsonDecode(stored);
      final parsed = read(stored);
      if (rows is! List ||
          parsed.fallback ||
          rows.length != parsed.tabs.length) {
        return false;
      }
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        final tab = parsed.tabs[i];
        if (row is! Map ||
            row.keys.any((k) => !['id', 'kind', 'name', 'apps'].contains(k))) {
          return false;
        }
        if (row['id'] != tab.id ||
            row['name'] != tab.name ||
            (row.containsKey('kind') && row['kind'] != tab.kind.value)) {
          return false;
        }
        final apps = row['apps'];
        if (apps is! List || apps.length != tab.apps.length) return false;
        for (var j = 0; j < apps.length; j++) {
          if (apps[j] != tab.apps[j]) return false;
        }
      }
      return true;
    } on FormatException {
      return false;
    }
  }

  static List<LauncherTab> decode(String stored) => read(stored).tabs;

  static String encode(List<LauncherTab> tabs) =>
      jsonEncode([for (final tab in tabs) tab.toJson()]);

  /// A name as it is saved: one line, trimmed, at most [maximumTabName].
  static String cleanName(String name) {
    final line = name.replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ').trim();
    return line.length <= maximumTabName
        ? line
        : line.substring(0, maximumTabName).trimRight();
  }
}

/// Why a name cannot be saved, or null when it can.
enum TabNameProblem { empty, duplicate }

TabNameProblem? checkTabName(
  List<LauncherTab> tabs,
  String name, {
  String? exceptId,
}) {
  final clean = TabsCodec.cleanName(name);
  if (clean.isEmpty) return TabNameProblem.empty;
  final lower = clean.toLowerCase();
  final taken = tabs.any(
    (tab) => tab.id != exceptId && tab.name.toLowerCase() == lower,
  );
  return taken ? TabNameProblem.duplicate : null;
}

/// A new custom tab's ID: `t1`, `t2`… one past the highest in use.
String nextTabId(List<LauncherTab> tabs) {
  var highest = 0;
  for (final tab in tabs) {
    final match = RegExp(r'^t(\d+)$').firstMatch(tab.id);
    if (match != null) {
      highest = highest > int.parse(match[1]!) ? highest : int.parse(match[1]!);
    }
  }
  return 't${highest + 1}';
}

/// Every change to the tabs, as pure functions over the list.
abstract final class TabEdits {
  /// Adds an empty custom tab at the end; null when the name is not valid
  /// or the list is full.
  static (List<LauncherTab>, LauncherTab)? create(
    List<LauncherTab> tabs,
    String name, {
    List<String> apps = const [],
    List<LauncherTab> reserved = const [],
  }) {
    if (tabs.length >= maximumTabs || checkTabName(tabs, name) != null) {
      return null;
    }
    final tab = LauncherTab(
      id: nextTabId([...tabs, ...reserved]),
      name: TabsCodec.cleanName(name),
      kind: TabKind.custom,
      apps: List.unmodifiable(apps.take(maximumTabApps)),
    );
    return ([...tabs, tab], tab);
  }

  static List<LauncherTab>? rename(
    List<LauncherTab> tabs,
    String id,
    String name,
  ) {
    if (checkTabName(tabs, name, exceptId: id) != null) return null;
    return [
      for (final tab in tabs)
        tab.id == id ? tab.copyWith(name: TabsCodec.cleanName(name)) : tab,
    ];
  }

  /// Moves the tab [id] by [delta] places, within the list.
  static List<LauncherTab> move(List<LauncherTab> tabs, String id, int delta) {
    final index = tabs.indexWhere((tab) => tab.id == id);
    if (index < 0) return tabs;
    return moveTo(tabs, index, index + delta);
  }

  /// Moves the tab at [from] to [to] (both indexes in the current list).
  static List<LauncherTab> moveTo(List<LauncherTab> tabs, int from, int to) {
    if (from < 0 || from >= tabs.length) return tabs;
    final next = [...tabs];
    final tab = next.removeAt(from);
    next.insert(to.clamp(0, next.length), tab);
    return next;
  }

  /// Removes the tab [id]. Returns the tab and where it was, for Undo; the
  /// apps themselves are never touched.
  static (List<LauncherTab>, LauncherTab, int)? delete(
    List<LauncherTab> tabs,
    String id,
  ) {
    final index = tabs.indexWhere((tab) => tab.id == id);
    if (index < 0) return null;
    return ([...tabs]..removeAt(index), tabs[index], index);
  }

  /// Puts a deleted tab back where it was. A tab with the same ID or name
  /// created meanwhile wins, so Undo never makes duplicates.
  static List<LauncherTab> restore(
    List<LauncherTab> tabs,
    LauncherTab tab,
    int index,
  ) {
    if (tabs.any((other) => other.id == tab.id)) return tabs;
    if (checkTabName(tabs, tab.name) == TabNameProblem.duplicate) return tabs;
    return [...tabs]..insert(index.clamp(0, tabs.length), tab);
  }

  /// Brings the Favorites tab back at the start; it shows the same
  /// favorites as before, since they never left.
  static List<LauncherTab> restoreFavorites(List<LauncherTab> tabs) {
    if (tabs.any((tab) => tab.isFavorites)) return tabs;
    return [const LauncherTab.favorites(), ...tabs];
  }

  /// Adds [app] to the custom tab [id], or removes it when it is there.
  static List<LauncherTab> toggleApp(
    List<LauncherTab> tabs,
    String id,
    String app,
  ) => [
    for (final tab in tabs)
      if (tab.id != id || tab.isFavorites)
        tab
      else if (tab.apps.contains(app))
        tab.copyWith(apps: [...tab.apps]..remove(app))
      else if (tab.apps.length < maximumTabApps)
        tab.copyWith(apps: [...tab.apps, app])
      else
        tab,
  ];

  static bool hasFavorites(List<LauncherTab> tabs) =>
      tabs.any((tab) => tab.isFavorites);
}
