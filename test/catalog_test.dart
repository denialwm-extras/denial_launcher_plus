import 'package:licorice_launcher_plus/src/model/catalog.dart';
import 'package:test/test.dart';

AppEntry app(String id, String name, [String extra = '']) => AppEntry(
  id: id,
  name: name,
  searchableText: '${name.toLowerCase()} $extra'.trim(),
);

final apps = [
  app('firefox.desktop', 'Firefox', 'web browser internet'),
  app('files.desktop', 'Files', 'file manager'),
  app('terminal.desktop', 'Terminal', 'console shell'),
  app('gimp.desktop', 'GNU Image Manipulation Program', 'gimp paint'),
  app('settings.desktop', 'System Settings', 'preferences'),
  app('profiler.desktop', 'Profiler'),
];

List<String> ids(Iterable<AppEntry> entries) => [for (final e in entries) e.id];

void main() {
  group('searchApps', () {
    test('an empty query lists every app by name', () {
      expect(ids(searchApps(apps, '  ')), [
        'files.desktop',
        'firefox.desktop',
        'gimp.desktop',
        'profiler.desktop',
        'settings.desktop',
        'terminal.desktop',
      ]);
    });

    test('a name prefix ranks before a word prefix and a substring', () {
      // "Profiler" starts with "pro"; "GNU Image Manipulation Program" has a
      // word that starts with it.
      expect(ids(searchApps(apps, 'pro')), [
        'profiler.desktop',
        'gimp.desktop',
      ]);
    });

    test('matches metadata and ignores case and spaces', () {
      expect(ids(searchApps(apps, '  BROWSER ')), ['firefox.desktop']);
    });

    test('every word must match', () {
      expect(ids(searchApps(apps, 'file manager')), ['files.desktop']);
      expect(searchApps(apps, 'file browser'), isEmpty);
    });

    test('no match gives an empty list', () {
      expect(searchApps(apps, 'zzz'), isEmpty);
    });
  });

  test('matchRange finds the query in the name', () {
    expect(matchRange('Firefox', 'FOX'), (start: 4, end: 7));
    expect(matchRange('Firefox', 'chrome'), isNull);
    expect(matchRange('Firefox', ' '), isNull);
  });

  group('FavoritesCodec', () {
    test('round-trips through one string', () {
      final stored = FavoritesCodec.encode(['b.desktop', 'a.desktop']);
      expect(stored, '["b.desktop","a.desktop"]');
      expect(FavoritesCodec.decode(stored), ['b.desktop', 'a.desktop']);
    });

    test('drops damaged values, empties and duplicates', () {
      expect(FavoritesCodec.decode(''), isEmpty);
      expect(FavoritesCodec.decode('not json'), isEmpty);
      expect(FavoritesCodec.decode('{"a":1}'), isEmpty);
      expect(FavoritesCodec.decode('["a", 3, "", null, "a", "b"]'), ['a', 'b']);
    });

    test('keeps at most $maximumFavorites', () {
      final many = [for (var i = 0; i < 30; i += 1) 'app$i'];
      expect(FavoritesCodec.decode(FavoritesCodec.encode(many)), hasLength(20));
      expect(
        FavoritesCodec.encode(many),
        FavoritesCodec.encode(many.take(20).toList()),
      );
    });

    test('toggle adds at the end, removes, and ignores a full list', () {
      expect(FavoritesCodec.toggle(['a'], 'b'), ['a', 'b']);
      expect(FavoritesCodec.toggle(['a', 'b'], 'a'), ['b']);
      final full = [for (var i = 0; i < maximumFavorites; i += 1) 'app$i'];
      expect(FavoritesCodec.toggle(full, 'new'), full);
      expect(FavoritesCodec.toggle(full, 'app3'), isNot(contains('app3')));
    });

    test('move stays inside the list', () {
      expect(FavoritesCodec.move(['a', 'b', 'c'], 0, 1), ['b', 'a', 'c']);
      expect(FavoritesCodec.move(['a', 'b', 'c'], 2, 1), ['a', 'b', 'c']);
      expect(FavoritesCodec.move(['a', 'b', 'c'], 1, -1), ['b', 'a', 'c']);
      expect(FavoritesCodec.move(['a'], 5, 1), ['a']);
    });
  });

  group('gridContents', () {
    GridContents grid({
      List<String> favorites = const [],
      List<String> recent = const [],
      String query = '',
      bool showFavorites = true,
      bool showRecent = true,
      List<AppEntry> results = const [],
    }) => gridContents(
      apps: apps,
      favorites: favorites,
      recent: recent,
      query: query,
      columns: 4,
      showFavorites: showFavorites,
      showRecent: showRecent,
      pluginResults: results,
    );

    test('favorites fill the top row, skipping apps not installed', () {
      final contents = grid(
        favorites: ['terminal.desktop', 'gone.desktop', 'files.desktop'],
        recent: ['firefox.desktop'],
      );
      expect(contents.topRowSection, EntrySection.favorite);
      expect(ids(contents.topRow), ['terminal.desktop', 'files.desktop']);
      expect(contents.catalog, hasLength(apps.length - 2));
      expect(contents.rowLengths(4), [2, 4]);
    });

    test('recent apps fill the top row when there are no favorites', () {
      final contents = grid(recent: ['firefox.desktop']);
      expect(contents.topRowSection, EntrySection.recent);
      expect(ids(contents.topRow), ['firefox.desktop']);
    });

    test('hidden sections leave no top row', () {
      final contents = grid(
        favorites: ['files.desktop'],
        recent: ['firefox.desktop'],
        showFavorites: false,
        showRecent: false,
      );
      expect(contents.topRow, isEmpty);
    });

    test('a query hides the top row and adds new plugin results', () {
      final contents = grid(
        favorites: ['files.desktop'],
        query: 'fi',
        results: [app('files.desktop', 'Files'), app('calc:2+2', '2 + 2 = 4')],
      );
      expect(contents.topRow, isEmpty);
      expect(ids(contents.catalog), [
        'files.desktop',
        'firefox.desktop',
        'profiler.desktop',
        'calc:2+2',
      ]);
    });
  });

  group('rofiItems', () {
    List<LauncherItem> rofi({
      List<String> favorites = const [],
      List<String> recent = const [],
      String query = '',
    }) => rofiItems(
      apps: apps,
      favorites: favorites,
      recent: recent,
      query: query,
      showFavorites: true,
      showRecent: true,
    );

    test('favorites, then recent apps that are not favorites', () {
      final items = rofi(
        favorites: ['files.desktop'],
        recent: ['files.desktop', 'terminal.desktop'],
      );
      expect(
        [for (final i in items) (i.app.id, i.section)],
        [
          ('files.desktop', EntrySection.favorite),
          ('terminal.desktop', EntrySection.recent),
          ('firefox.desktop', EntrySection.match),
          ('gimp.desktop', EntrySection.match),
          ('profiler.desktop', EntrySection.match),
          ('settings.desktop', EntrySection.match),
        ],
      );
    });

    test('every app when there are no favorites or recent apps', () {
      expect(rofi(), hasLength(apps.length));
    });

    test('a query lists the matches', () {
      expect(
        [for (final i in rofi(query: 'term')) i.app.id],
        ['terminal.desktop'],
      );
    });

    test('each section shows at most $rofiSectionLimit', () {
      final many = [for (var i = 0; i < 12; i += 1) app('a$i', 'App $i')];
      final items = rofiItems(
        apps: many,
        favorites: [for (final a in many) a.id],
        recent: const [],
        query: '',
        showFavorites: true,
        showRecent: true,
      );
      expect(
        items.where((i) => i.section == EntrySection.favorite),
        hasLength(rofiSectionLimit),
      );
      expect(items, hasLength(many.length));
    });
  });

  group('selection movement', () {
    test('moveBy wraps both ways', () {
      expect(moveBy(5, 4, 1), 0);
      expect(moveBy(5, 0, -1), 4);
      expect(moveBy(0, 3, 1), 0);
    });

    test('moveVertically keeps the column and wraps', () {
      // Top row of 2, then rows of 4, 4 and 1.
      const rows = [2, 4, 4, 1];
      expect(moveVertically(rows, 1, 1), 3); // top row column 1 -> row 1
      expect(moveVertically(rows, 5, -1), 1); // column 3 clamps to column 1
      expect(moveVertically(rows, 9, 1), 10); // column 3 clamps to last row
      expect(moveVertically(rows, 10, 1), 0); // last row wraps to the top
      expect(moveVertically(rows, 0, -1), 10);
      expect(moveVertically(const [], 3, 1), 0);
    });
  });
}
