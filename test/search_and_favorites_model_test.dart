import 'package:licorice_launcher_plus/src/model/catalog.dart';
import 'package:licorice_launcher_plus/src/model/layout.dart';
import 'package:licorice_launcher_plus/src/model/motion.dart';
import 'package:test/test.dart';

AppEntry _app(String id, String name, [String extra = '']) => AppEntry(
  id: id,
  name: name,
  searchableText: '${name.toLowerCase()} $extra'.trim(),
);

final _firefox = _app('firefox.desktop', 'Firefox', 'network;webbrowser;');
final _files = _app('files.desktop', 'Files', 'system utility');
final _gimp = _app('gimp.desktop', 'GIMP', 'graphics 2dgraphics');
final _plain = _app('plain.desktop', 'Plain');

List<String> _ids(Iterable<AppEntry> apps) => [for (final a in apps) a.id];

void main() {
  test('all favorites precede other apps beyond one row', () {
    final apps = List.generate(12, (i) => _app('$i', 'App $i'));
    final favorites = ['9', '8', '7', '6', '5', '4', '3'];
    final contents = gridContents(
      apps: apps,
      favorites: favorites,
      recent: [],
      query: '',
      columns: 3,
      showFavorites: true,
      showRecent: false,
    );
    expect(_ids(contents.topRow), favorites);
    expect(contents.catalog.any((a) => favorites.contains(a.id)), isFalse);
    expect(contents.topRow.length + contents.catalog.length, apps.length);
  });
  group('fuzzy search', () {
    test('isSubsequence needs the letters in order', () {
      expect(isSubsequence('ffx', 'firefox'), isTrue);
      expect(isSubsequence('xff', 'firefox'), isFalse);
      expect(isSubsequence('', 'anything'), isTrue);
      expect(isSubsequence('a', ''), isFalse);
    });

    test('fuzzy matches come after real matches and only when on', () {
      final apps = [_firefox, _files, _gimp];
      expect(searchApps(apps, 'ffx'), isEmpty);
      expect(_ids(searchApps(apps, 'ffx', const SearchOptions(fuzzy: true))), [
        'firefox.desktop',
      ]);
      // "fi" is a real match for both; nothing fuzzy is added.
      expect(_ids(searchApps(apps, 'fi', const SearchOptions(fuzzy: true))), [
        'files.desktop',
        'firefox.desktop',
      ]);
    });

    test('name-only search ignores keywords', () {
      final apps = [_firefox, _files];
      expect(_ids(searchApps(apps, 'webbrowser')), ['firefox.desktop']);
      expect(
        searchApps(apps, 'webbrowser', const SearchOptions(nameOnly: true)),
        isEmpty,
      );
    });
  });

  group('IdListCodec', () {
    test('decode drops junk, duplicates and keeps the limit', () {
      const codec = IdListCodec(2);
      expect(codec.decode(''), isEmpty);
      expect(codec.decode('not json'), isEmpty);
      expect(codec.decode('{"a":1}'), isEmpty);
      expect(codec.decode('["a", 3, "", "a", "b", "c"]'), ['a', 'b']);
    });

    test('toggle, move and encode', () {
      expect(hiddenCodec.toggle(['a'], 'b'), ['a', 'b']);
      expect(hiddenCodec.toggle(['a', 'b'], 'a'), ['b']);
      expect(const IdListCodec(1).toggle(['a'], 'b'), ['a']);
      expect(hiddenCodec.move(['a', 'b', 'c'], 0, 1), ['b', 'a', 'c']);
      expect(hiddenCodec.move(['a', 'b'], 1, 5), ['a', 'b']);
      expect(hiddenCodec.encode(['a', 'a', '']), '["a"]');
    });

    test('withoutHidden removes only the hidden apps', () {
      final apps = [_firefox, _files];
      expect(identical(withoutHidden(apps, const []), apps), isTrue);
      expect(_ids(withoutHidden(apps, ['files.desktop'])), ['firefox.desktop']);
    });
  });

  group('categories', () {
    test('desktop categories map to launcher categories', () {
      expect(categoriesOf(_firefox), {AppCategory.internet});
      expect(categoriesOf(_files), {AppCategory.system, AppCategory.utilities});
      expect(categoriesOf(_plain), isEmpty);
    });

    test('only used categories are offered, all first', () {
      expect(availableCategories([_gimp, _firefox, _plain]), [
        AppCategory.all,
        AppCategory.internet,
        AppCategory.graphics,
      ]);
      expect(availableCategories(const []), [AppCategory.all]);
    });
  });

  group('pages and edges', () {
    test('rowsThatFit counts whole rows, at least one', () {
      expect(rowsThatFit(300, 100, 10), 2);
      expect(rowsThatFit(320, 100, 10), 3);
      expect(rowsThatFit(20, 100, 10), 1);
      expect(rowsThatFit(double.infinity, 100, 10), 1);
    });

    test('pageOf and pageCount', () {
      expect(pageOf(0, 12), 0);
      expect(pageOf(12, 12), 1);
      expect(pageOf(5, 0), 0);
      expect(pageCount(0, 12), 1);
      expect(pageCount(12, 12), 1);
      expect(pageCount(13, 12), 2);
    });

    test('edgeOf and moveByPage stay inside the list', () {
      expect(edgeOf(0, end: true), 0);
      expect(edgeOf(5, end: true), 4);
      expect(edgeOf(5, end: false), 0);
      expect(moveByPage(30, 5, 12, 1), 17);
      expect(moveByPage(30, 25, 12, 1), 29);
      expect(moveByPage(30, 5, 12, -1), 0);
      expect(moveByPage(0, 0, 12, 1), 0);
    });
  });

  group('MotionPlan', () {
    test('speed divides every duration and is clamped', () {
      final normal = MotionPlan(const MotionPrefs(), systemReduced: false);
      expect(normal.open, const Duration(milliseconds: 250));
      final fast = MotionPlan(
        const MotionPrefs(speed: 2),
        systemReduced: false,
      );
      expect(fast.open, const Duration(milliseconds: 125));
      final wild = MotionPlan(
        const MotionPrefs(speed: 10),
        systemReduced: false,
      );
      expect(wild.open, const Duration(milliseconds: 125));
      final broken = MotionPlan(
        const MotionPrefs(speed: double.nan),
        systemReduced: false,
      );
      expect(broken.open, const Duration(milliseconds: 250));
    });

    test('reduced motion from either side makes everything instant', () {
      for (final plan in [
        MotionPlan(const MotionPrefs(reduce: true), systemReduced: false),
        MotionPlan(const MotionPrefs(), systemReduced: true),
      ]) {
        expect(plan.reduced, isTrue);
        expect(plan.open, Duration.zero);
        expect(plan.pulse, Duration.zero);
        expect(plan.stagger, isFalse);
        expect(plan.openStyle(LauncherMode.grid), OpenStyle.none);
        expect(plan.hoverEffect, HoverEffect.wash);
      }
    });

    test("Denial's animation scale multiplies every duration", () {
      final slow = MotionPlan(
        const MotionPrefs(),
        systemReduced: false,
        hostScale: 2,
      );
      expect(slow.reduced, isFalse);
      expect(slow.open, const Duration(milliseconds: 500));
      expect(slow.pulse, const Duration(milliseconds: 240));
      expect(slow.staggerDelay(2), const Duration(milliseconds: 48));
      expect(
        slow.scaled(const Duration(milliseconds: 100)),
        const Duration(milliseconds: 200),
      );
      // With the user's speed too: 180 ms × 2 / 2.
      final both = MotionPlan(
        const MotionPrefs(speed: 2),
        systemReduced: false,
        hostScale: 2,
      );
      expect(both.open, const Duration(milliseconds: 250));

      for (final scale in [0.0, -1.0, double.nan]) {
        final off = MotionPlan(
          const MotionPrefs(),
          systemReduced: false,
          hostScale: scale,
        );
        expect(off.reduced, isTrue, reason: '$scale');
        expect(off.open, Duration.zero);
        expect(off.close, Duration.zero);
        expect(off.hover, Duration.zero);
        expect(off.search, Duration.zero);
        expect(off.modeSwitch, Duration.zero);
        expect(off.pulse, Duration.zero);
        expect(off.staggerDelay(3), Duration.zero);
        expect(off.scaled(const Duration(seconds: 1)), Duration.zero);
      }
    });

    test('switches turn single motions off', () {
      final plan = MotionPlan(
        const MotionPrefs(
          launchPulse: false,
          searchTween: false,
          modeCrossfade: false,
        ),
        systemReduced: false,
      );
      expect(plan.pulse, Duration.zero);
      expect(plan.search, Duration.zero);
      expect(plan.modeSwitch, Duration.zero);
      expect(plan.hover, isNot(Duration.zero));
      expect(plan.open, isNot(Duration.zero));
    });

    test('stagger is 12 ms a row up to 120 ms', () {
      final plan = MotionPlan(const MotionPrefs(), systemReduced: false);
      expect(plan.staggerDelay(0), Duration.zero);
      expect(plan.staggerDelay(2), const Duration(milliseconds: 24));
      expect(plan.staggerDelay(50), const Duration(milliseconds: 120));
      expect(plan.openTotal, const Duration(milliseconds: 370));
    });

    test('auto picks a style per mode', () {
      expect(OpenStyle.auto.resolve(LauncherMode.grid), OpenStyle.scale);
      expect(OpenStyle.auto.resolve(LauncherMode.rofi), OpenStyle.scale);
      expect(HoverEffect.parse('nope'), HoverEffect.wash);
      expect(HoverEffect.parse('none'), HoverEffect.wash);
      expect(HoverEffect.values.first, HoverEffect.wash);
      expect(const MotionPrefs().hover, HoverEffect.wash);
    });

    test('pulseScale and intervalOf', () {
      expect(pulseScale(0), 1);
      expect(pulseScale(0.5), closeTo(1.08, 1e-9));
      expect(pulseScale(1), closeTo(1, 1e-9));
      expect(
        intervalOf(
          const Duration(milliseconds: 100),
          const Duration(milliseconds: 100),
          const Duration(milliseconds: 400),
        ),
        (0.25, 0.5),
      );
      expect(intervalOf(Duration.zero, Duration.zero, Duration.zero), (0, 1));
      expect(
        intervalOf(
          const Duration(milliseconds: 300),
          const Duration(milliseconds: 300),
          const Duration(milliseconds: 400),
        ),
        (0.75, 1.0),
      );
    });
  });
}
