// The only restore action in any menu or in Settings is
// "Restore Favorites" / "Restaurar favoritos". It shows only while the
// deleted Favorites tab is recoverable, even with zero tabs, and leaves once
// restored. Deleted custom tabs keep their saved recovery data but are not
// offered; the 6 s Undo of any deletion still works.
import 'package:denial_launcher_plus/src/launcher_plus.dart';
import 'package:denial_launcher_plus/src/model/tab_journal.dart';
import 'package:denial_launcher_plus/src/model/tabs.dart';
import 'package:denial_launcher_plus/src/options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'saved_data_and_undo_test.dart' as r;
import 'support/harness.dart';

const work = LauncherTab(
  id: 't1',
  name: 'Work',
  kind: TabKind.custom,
  apps: ['files.desktop'],
);

/// Menu rows whose key starts with `menu-restore`.
Finder restoreRows() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('menu-restore'),
);

Finder settingsRestoreRows() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('config-restore-'),
);

Future<void> closeMenu(WidgetTester t) async {
  await t.tap(r.k('menu-barrier'));
  await t.pump();
}

Future<void> openAppMenu(WidgetTester t, String app) async {
  await t.tap(
    find.byKey(LauncherPlusKeys.item('all:$app')),
    buttons: kSecondaryButton,
  );
  await t.pump();
}

void main() {
  test('journal offers only the newest recoverable Favorites record', () {
    var j = const TabJournal([]);
    expect(j.favorites([]), isNull);
    j = j.delete(work, 1, 1);
    expect(j.favorites([]), isNull);
    j = j.delete(const LauncherTab.favorites(), 0, 2);
    expect(j.favorites([])!.tab.isFavorites, true);
    expect(j.favorites([const LauncherTab.favorites()]), isNull);
    j = j.delete(const LauncherTab.favorites(name: 'Fav'), 0, 3);
    expect(j.favorites([])!.tab.name, 'Fav');
    expect(j.records.length, 3);
  });

  for (final language in ['en', 'pt']) {
    final pt = language == 'pt';
    final label = pt ? 'Restaurar favoritos' : 'Restore Favorites';
    final old = pt ? 'Restaurar abas' : 'Restore tabs';

    for (final mode in ['grid', 'rofi']) {
      testWidgets('no deletion: no restore row anywhere $mode $language', (
        t,
      ) async {
        await pumpLauncher(
          t,
          locale: Locale(language),
          options: {
            LauncherOptions.mode.id: mode,
            LauncherOptions.tabs.id: TabsCodec.encode([
              const LauncherTab.favorites(),
              work,
            ]),
          },
        );
        await r.background(t);
        expect(restoreRows(), findsNothing);
        expect(find.text(old), findsNothing);
        await closeMenu(t);
        if (mode == 'grid') {
          await t.tap(r.k('tab-chip-t1'), buttons: kSecondaryButton);
          await t.pump();
          expect(restoreRows(), findsNothing);
          await closeMenu(t);
          await openAppMenu(t, 'files.desktop');
          expect(r.k('menu-tabs'), findsNothing);
          expect(restoreRows(), findsNothing);
        }
        expect(t.takeException(), isNull);
      });

      testWidgets(
        'custom deletion is not offered, record kept $mode $language',
        (t) async {
          final saved = const TabJournal([]).delete(work, 1, 1);
          final h = await pumpLauncher(
            t,
            locale: Locale(language),
            options: {
              LauncherOptions.mode.id: mode,
              LauncherOptions.tabs.id: TabsCodec.encode([
                const LauncherTab.favorites(),
              ]),
              LauncherOptions.tabJournal.id: saved.encode(),
            },
          );
          await r.background(t);
          expect(restoreRows(), findsNothing);
          expect(find.text(old), findsNothing);
          expect(find.text('Work'), findsNothing);
          await closeMenu(t);
          await pressKey(t, LogicalKeyboardKey.comma, control: true);
          await t.pumpAndSettle();
          await selectConfigSection(t, 'tabs');
          expect(settingsRestoreRows(), findsNothing);
          expect(r.k('settings-recovery-list'), findsNothing);
          expect(r.journal(h).encode(), saved.encode());
          expect(t.takeException(), isNull);
        },
      );

      testWidgets(
        'Favorites deletion offers one row, restores, then leaves $mode $language',
        (t) async {
          final saved = const TabJournal([])
              .delete(work, 1, 1)
              .delete(const LauncherTab.favorites(), 0, 2);
          final h = await pumpLauncher(
            t,
            locale: Locale(language),
            options: {
              LauncherOptions.mode.id: mode,
              LauncherOptions.tabs.id: '[]',
              LauncherOptions.favorites.id: '["terminal.desktop"]',
              LauncherOptions.tabJournal.id: saved.encode(),
            },
          );
          await r.background(t);
          expect(restoreRows(), findsOneWidget);
          expect(find.text(label), findsOneWidget);
          expect(find.text(old), findsNothing);
          expect(r.k('menu-back'), findsNothing);
          await t.tap(r.k('menu-restoreFavorites'));
          await t.pump();
          expect(r.tabs(h).single.isFavorites, true);
          expect(r.journal(h).records.single.tab.id, 't1');
          expect(
            h.settings.option(LauncherOptions.favorites.id),
            '["terminal.desktop"]',
          );
          await r.background(t);
          expect(restoreRows(), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('tab, strip and app menus share the one row $language', (
      t,
    ) async {
      final saved = const TabJournal([])
          .delete(const LauncherTab.favorites(), 0, 1)
          .delete(
            const LauncherTab(id: 't2', name: 'Old', kind: TabKind.custom),
            1,
            2,
          );
      await pumpLauncher(
        t,
        locale: Locale(language),
        options: {
          LauncherOptions.tabs.id: TabsCodec.encode([work]),
          LauncherOptions.tabJournal.id: saved.encode(),
        },
      );
      await t.tap(r.k('tab-chip-t1'), buttons: kSecondaryButton);
      await t.pump();
      expect(restoreRows(), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      await closeMenu(t);
      await r.background(t);
      expect(restoreRows(), findsOneWidget);
      await closeMenu(t);
      await openAppMenu(t, 'files.desktop');
      expect(restoreRows(), findsNothing);
      await t.tap(r.k('menu-tabs'));
      await t.pump();
      expect(restoreRows(), findsOneWidget);
      expect(find.text('Old'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('Settings has one Restore Favorites button $language', (
      t,
    ) async {
      final saved = const TabJournal([])
          .delete(work, 1, 1)
          .delete(const LauncherTab.favorites(), 0, 2);
      final h = await pumpLauncher(
        t,
        locale: Locale(language),
        options: {
          LauncherOptions.tabs.id: '[]',
          LauncherOptions.favorites.id: '["files.desktop"]',
          LauncherOptions.tabJournal.id: saved.encode(),
        },
      );
      await pressKey(t, LogicalKeyboardKey.comma, control: true);
      await t.pumpAndSettle();
      await selectConfigSection(t, 'tabs');
      expect(settingsRestoreRows(), findsOneWidget);
      final button = r.k('config-restore-favorites');
      expect(
        find.descendant(of: button, matching: find.text(label)),
        findsOneWidget,
      );
      expect(find.text(old), findsNothing);
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pump();
      expect(r.tabs(h).single.isFavorites, true);
      expect(r.journal(h).records.single.tab.id, 't1');
      expect(
        h.settings.option(LauncherOptions.favorites.id),
        '["files.desktop"]',
      );
      await t.pumpAndSettle();
      expect(settingsRestoreRows(), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('zero tabs grid: keyboard menu still restores Favorites', (
    t,
  ) async {
    final saved = const TabJournal([])
        .delete(const LauncherTab.favorites(), 0, 1);
    final h = await pumpLauncher(
      t,
      apps: [],
      options: {
        LauncherOptions.tabs.id: '[]',
        LauncherOptions.tabJournal.id: saved.encode(),
      },
    );
    expect(r.k('tab-chip-favorites'), findsNothing);
    await pressKey(t, LogicalKeyboardKey.contextMenu);
    await t.pump();
    expect(restoreRows(), findsOneWidget);
    await t.tap(r.k('menu-restoreFavorites'));
    await t.pump();
    expect(r.tabs(h).single.isFavorites, true);
    expect(r.journal(h).records, isEmpty);
  });

  testWidgets('custom delete keeps 6 s Undo and is not offered after', (
    t,
  ) async {
    final h = await pumpLauncher(
      t,
      options: {
        LauncherOptions.tabs.id: TabsCodec.encode([
          const LauncherTab.favorites(),
          work,
        ]),
      },
    );
    await r.delete(t, 't1');
    expect(r.journal(h).records.single.tab.id, 't1');
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(r.tabs(h).map((x) => x.id), ['favorites', 't1']);
    expect(r.tabs(h).last.apps, ['files.desktop']);
    expect(r.journal(h).records, isEmpty);
    await r.delete(t, 't1');
    await t.pump(const Duration(seconds: 7));
    expect(find.text('Undo'), findsNothing);
    await r.background(t);
    expect(restoreRows(), findsNothing);
    expect(r.journal(h).records.single.tab.id, 't1');
  });

  testWidgets('Favorites delete keeps 6 s Undo and the favorites list', (
    t,
  ) async {
    final h = await pumpLauncher(
      t,
      options: {
        LauncherOptions.favorites.id: '["terminal.desktop","files.desktop"]',
      },
    );
    await r.delete(t, 'favorites');
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(r.tabs(h).single.isFavorites, true);
    expect(r.journal(h).records, isEmpty);
    expect(
      h.settings.option(LauncherOptions.favorites.id),
      '["terminal.desktop","files.desktop"]',
    );
  });
}
