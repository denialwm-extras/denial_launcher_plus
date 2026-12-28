// Tabs. The stored JSON is read tolerantly and never
// rewritten by a read; tabs are created, renamed, moved and deleted from the
// strip with a 6 s Undo; the app menu grows into a submenu past six tabs;
// Rofi has no strip; an empty search says what did not match.
import 'dart:convert';

import 'package:licorice_launcher_plus/src/launcher_plus.dart';
import 'package:licorice_launcher_plus/src/model/tabs.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

String tabsJson(List<(String, String, List<String>)> custom) => jsonEncode([
  {'id': 'favorites', 'name': 'Favorites', 'kind': 'favorites', 'apps': []},
  for (final (id, name, apps) in custom)
    {'id': id, 'name': name, 'kind': 'custom', 'apps': apps},
]);

List<LauncherTab> storedTabs(Harness harness) => TabsCodec.decode(
  harness.settings.option(LauncherOptions.tabs.id)! as String,
);

int tabWrites(Harness harness) => harness.settings.writes
    .where((w) => w.$1 == LauncherOptions.tabs.id)
    .length;

Future<void> typeName(WidgetTester tester, String name) async {
  await tester.enterText(keyed('tab-name-input'), name);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump();
}

Future<void> openTabMenu(WidgetTester tester, String id) async {
  await tester.tap(keyed('tab-chip-$id'), buttons: kSecondaryButton);
  await tester.pump();
}

Future<void> openAppMenu(WidgetTester tester, String app) async {
  await tester.tap(
    find.byKey(LauncherPlusKeys.item('all:$app')),
    buttons: kSecondaryButton,
  );
  await tester.pump();
}

void main() {
  group('stored tabs', () {
    test('a missing or broken value falls back to one Favorites tab', () {
      for (final stored in ['', '  ', '{broken', '{"a":1}', '42']) {
        final read = TabsCodec.read(stored);
        expect(read.fallback, isTrue, reason: stored);
        expect(read.tabs, [const LauncherTab.favorites()], reason: stored);
      }
    });

    test('[] is valid: zero tabs', () {
      final read = TabsCodec.read('[]');
      expect(read.fallback, isFalse);
      expect(read.tabs, isEmpty);
    });

    test('broken entries are skipped, the rest is kept', () {
      final tabs = TabsCodec.decode(
        jsonEncode([
          'text',
          {
            'id': 't1',
            'name': '  Work\n',
            'apps': ['a', 'a', 3, ''],
          },
          {'id': 't1', 'name': 'Copy', 'apps': []},
          {'id': 't2', 'name': '', 'apps': []},
          {'kind': 'favorites', 'name': 'Faves'},
          {'kind': 'favorites', 'name': 'Second'},
          {'id': 't3', 'name': 'Games'},
        ]),
      );
      expect(tabs.map((t) => t.id), ['t1', 'favorites', 't3']);
      expect(tabs.first.name, 'Work');
      expect(tabs.first.apps, ['a']);
      expect(tabs[1].name, 'Faves');
      expect(tabs.last.apps, isEmpty);
    });

    test('names are checked case-insensitively and must not be empty', () {
      final tabs = TabsCodec.defaults;
      expect(checkTabName(tabs, '   '), TabNameProblem.empty);
      expect(checkTabName(tabs, 'favorites'), TabNameProblem.duplicate);
      expect(checkTabName(tabs, 'Work'), isNull);
    });

    test('undo puts a tab back where it was, never as a duplicate', () {
      final (tabs, _) = TabEdits.create(TabsCodec.defaults, 'Work')!;
      final (left, tab, index) = TabEdits.delete(tabs, 't1')!;
      expect(TabEdits.restore(left, tab, index), tabs);
      final (again, _) = TabEdits.create(left, 'work')!;
      expect(TabEdits.restore(again, tab, index), again);
    });

    testWidgets('a broken stored value shows the default and writes nothing', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        options: {LauncherOptions.tabs.id: '{broken'},
      );
      expect(keyed('tab-chip-favorites'), findsOne);
      expect(tabWrites(harness), 0);
      expect(harness.settings.option(LauncherOptions.tabs.id), '{broken');
    });

    testWidgets('zero tabs hide the strip in the grid', (tester) async {
      await pumpLauncher(tester, options: {LauncherOptions.tabs.id: '[]'});
      expect(keyed('tab-strip'), findsNothing);
    });
  });

  group('tab lifecycle', () {
    testWidgets('zero tabs shows favorites across rows before other apps', (
      tester,
    ) async {
      final ids = [
        for (final i in [8, 7, 6, 5, 4, 3, 2]) 'app$i.desktop',
      ];
      await pumpLauncher(
        tester,
        apps: manyApps(10),
        options: {
          LauncherOptions.tabs.id: '[]',
          LauncherOptions.columns.id: 3.0,
          LauncherOptions.favorites.id: jsonEncode(ids),
        },
      );
      final first = find.byKey(LauncherPlusKeys.item('top:${ids.first}'));
      final fourth = find.byKey(LauncherPlusKeys.item('top:${ids[3]}'));
      expect(first, findsOne);
      expect(fourth, findsOne);
      expect(
        tester.getTopLeft(fourth).dy,
        greaterThan(tester.getTopLeft(first).dy),
      );
    });

    testWidgets('strip drag saves once and short drag saves nothing', (
      tester,
    ) async {
      final h = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([
            ('t1', 'One', []),
            ('t2', 'Two', []),
            ('t3', 'Three', []),
          ]),
        },
      );
      final chip = keyed('tab-chip-t1');
      final width = tester.getSize(chip).width;
      await tester.drag(chip, Offset((width + 4) * 2 + 20, 0));
      await tester.pump();
      expect(storedTabs(h).map((t) => t.id), ['favorites', 't2', 't3', 't1']);
      expect(tabWrites(h), 1);
      await tester.drag(keyed('tab-chip-t2'), const Offset(8, 0));
      await tester.pump();
      expect(tabWrites(h), 1);
      expect(storedTabs(h).map((t) => t.id), ['favorites', 't2', 't3', 't1']);
    });

    testWidgets('+ creates a tab with Enter and selects it', (tester) async {
      final harness = await pumpLauncher(tester);
      await selectConfigSection(tester, 'new');
      await tester.pump();
      await tester.pump();
      expect(keyed('tab-name-input'), findsOne);
      await typeName(tester, 'Work');

      expect(storedTabs(harness).map((t) => t.name), ['Favorites', 'Work']);
      expect(keyed('tab-name-input'), findsNothing);
      expect(keyed('tab-chip-t1'), findsOne);
      expect(keyed('empty-tab'), findsOne);
    });

    testWidgets('a duplicate name shows an error and saves nothing', (
      tester,
    ) async {
      final harness = await pumpLauncher(tester);
      await selectConfigSection(tester, 'new');
      await tester.pump();
      await tester.pump();
      await typeName(tester, 'favorites');
      expect(keyed('tab-name-error'), findsOne);
      expect(keyed('tab-name-input'), findsOne);
      expect(tabWrites(harness), 0);
    });

    testWidgets('an empty name saves nothing and closes the field', (
      tester,
    ) async {
      final harness = await pumpLauncher(tester);
      await selectConfigSection(tester, 'new');
      await tester.pump();
      await tester.pump();
      await typeName(tester, '   ');
      expect(keyed('tab-name-input'), findsNothing);
      expect(tabWrites(harness), 0);
    });

    testWidgets('a double click renames a tab', (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([('t1', 'Work', [])]),
        },
      );
      await selectConfigSection(tester, 'chip-t1');
      await tester.pump(const Duration(milliseconds: 80));
      await selectConfigSection(tester, 'chip-t1');
      await tester.pump();
      await tester.pump();
      expect(keyed('tab-name-input'), findsOne);
      await typeName(tester, 'Games');
      expect(storedTabs(harness).map((t) => t.name), ['Favorites', 'Games']);
    });

    testWidgets('the tab menu moves a tab', (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([
            ('t1', 'Work', []),
            ('t2', 'Games', []),
          ]),
        },
      );
      await openTabMenu(tester, 't2');
      expect(keyed('menu-moveRight'), findsNothing);
      await tester.tap(keyed('menu-moveLeft'));
      await tester.pump();
      expect(storedTabs(harness).map((t) => t.id), ['favorites', 't2', 't1']);
    });

    testWidgets('delete shows a 6 s Undo that puts the tab back', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([
            ('t1', 'Work', ['files.desktop']),
          ]),
        },
      );
      await openTabMenu(tester, 't1');
      await tester.tap(keyed('menu-deleteTab'));
      await tester.pump();
      expect(storedTabs(harness).map((t) => t.id), ['favorites']);
      expect(find.text('Work deleted. Apps were not removed.'), findsOne);

      await tester.pump(const Duration(seconds: 5));
      expect(keyed('tab-undo'), findsOne);
      await selectConfigSection(tester, 'undo');
      await tester.pump();
      final back = storedTabs(harness);
      expect(back.map((t) => t.id), ['favorites', 't1']);
      expect(back.last.apps, ['files.desktop']);
      expect(keyed('tab-notice'), findsNothing);
    });

    testWidgets('the Undo notice goes away after 6 s', (tester) async {
      await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([('t1', 'Work', [])]),
        },
      );
      await openTabMenu(tester, 't1');
      await tester.tap(keyed('menu-deleteTab'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 5900));
      expect(keyed('tab-notice'), findsOne);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(seconds: 1));
      expect(keyed('tab-notice'), findsNothing);
    });

    testWidgets('deleting Favorites puts favorites first in All', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.favorites.id: '["terminal.desktop"]',
          LauncherOptions.tabs.id: tabsJson([('t1', 'Work', [])]),
        },
      );
      expect(
        find.byKey(LauncherPlusKeys.item('top:terminal.desktop')),
        findsNothing,
      );
      await openTabMenu(tester, 'favorites');
      await tester.tap(keyed('menu-deleteTab'));
      await tester.pump();
      expect(
        find.text('Favorites tab deleted. Favorites now appear first in All.'),
        findsOne,
      );
      expect(
        find.byKey(LauncherPlusKeys.item('top:terminal.desktop')),
        findsOne,
      );
      expect(
        harness.settings.option(LauncherOptions.favorites.id),
        '["terminal.desktop"]',
      );
    });

    testWidgets('the selected tab has no border', (tester) async {
      await pumpLauncher(
        tester,
        options: {
          LauncherOptions.tabs.id: tabsJson([('t1', 'Work', [])]),
        },
      );
      await selectConfigSection(tester, 'chip-t1');
      await tester.pump(const Duration(seconds: 1));
      final chip = tester.widget<AnimatedContainer>(
        find.descendant(
          of: keyed('tab-chip-t1'),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final border = (chip.decoration! as BoxDecoration).border! as Border;
      expect(border.top.color.a, 0);
    });
  });

  group('app menu growth', () {
    for (final count in [0, 3, 7]) {
      testWidgets('$count custom tabs', (tester) async {
        final harness = await pumpLauncher(
          tester,
          options: {
            LauncherOptions.tabs.id: tabsJson([
              for (var i = 1; i <= count; i += 1) ('t$i', 'Tab $i', []),
            ]),
          },
        );
        await openAppMenu(tester, 'files.desktop');
        expect(keyed('menu-newTabWith'), findsOne);
        if (count == 0) {
          expect(keyed('menu-tabs'), findsNothing);
          expect(keyed('menu-tab-t1'), findsNothing);
        } else if (count <= inlineTabRows) {
          expect(keyed('menu-tabs'), findsNothing);
          for (var i = 1; i <= count; i += 1) {
            expect(keyed('menu-tab-t$i'), findsOne);
          }
        } else {
          expect(keyed('menu-tab-t1'), findsNothing);
          await tester.tap(keyed('menu-tabs'));
          await tester.pump();
          expect(find.byKey(LauncherPlusKeys.itemMenu), findsOne);
          expect(keyed('menu-back'), findsOne);
          await tester.tap(keyed('menu-tab-t7'));
          await tester.pump();
          expect(storedTabs(harness).firstWhere((t) => t.id == 't7').apps, [
            'files.desktop',
          ]);
        }
      });
    }
  });

  testWidgets('Rofi has no tab strip', (tester) async {
    await pumpLauncher(
      tester,
      options: {
        LauncherOptions.mode.id: 'rofi',
        LauncherOptions.tabs.id: tabsJson([('t1', 'Work', [])]),
      },
    );
    expect(keyed('tab-strip'), findsNothing);
    expect(keyed('tab-chip-t1'), findsNothing);
  });

  testWidgets('an empty search names the query and offers Clear search', (
    tester,
  ) async {
    await pumpLauncher(tester);
    await tester.enterText(find.byKey(LauncherPlusKeys.searchField), 'zzz');
    await tester.pump();
    expect(find.text('No apps found for "zzz".'), findsOne);
    await tester.tap(keyed('empty-clear-search'));
    await tester.pump();
    expect(keyed('empty-matches'), findsNothing);
    expect(find.byKey(LauncherPlusKeys.item('all:files.desktop')), findsOne);
  });
}
