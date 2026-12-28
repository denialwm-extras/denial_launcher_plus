import 'package:licorice_launcher_plus/src/model/tabs.dart';
import 'package:licorice_launcher_plus/src/model/tab_journal.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MemoryStore implements SettingsStore {
  MemoryStore(this.saved);
  ShellSettings saved;
  int writes = 0;
  @override
  Future<ShellSettings?> read() async => saved;
  @override
  Future<void> write(ShellSettings s) async {
    writes++;
    saved = s;
  }
}

Finder k(String s) => find.byKey(ValueKey(s));
TabJournal journal(Harness h) => TabJournal.read(
  h.settings.option(LauncherOptions.tabJournal.id) as String? ?? '[]',
);
List<LauncherTab> tabs(Harness h) => TabsCodec.decode(
  h.settings.option(LauncherOptions.tabs.id) as String? ?? '',
);
Future<void> background(WidgetTester t) async {
  await t.tapAt(
    t.getTopLeft(k('panel-material')) + const Offset(5, 5),
    buttons: kSecondaryButton,
  );
  await t.pump();
}

Future<void> recovery(WidgetTester t) async {
  await background(t);
  expect(k('menu-restoreFavorites'), findsOneWidget);
}

Future<void> delete(WidgetTester t, String id) async {
  await t.tap(k('tab-chip-$id'), buttons: kSecondaryButton);
  await t.pump();
  await t.tap(k('menu-deleteTab'));
  await t.pump();
}

Future<void> section(WidgetTester t, String id) async {
  if (k('tab-$id').evaluate().isEmpty) {
    await t.tap(k('settings-section-selector'));
    await t.pump();
  }
  await t.ensureVisible(k('tab-$id'));
  await t.tap(k('tab-$id'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('settings preserves focused control and draft on resize', (
    t,
  ) async {
    final h = await pumpLauncher(
      t,
      followPlacement: true,
      options: {LauncherOptions.accent.id: 'custom'},
    );
    await pressKey(t, LogicalKeyboardKey.comma, control: true);
    await t.pumpAndSettle();
    await selectConfigSection(t, 'look');
    await t.ensureVisible(k('accent-hex'));
    await t.tap(k('accent-hex'));
    await t.enterText(k('accent-hex'), '#123456');
    await t.pump();
    final before = t.widget<EditableText>(k('accent-hex'));
    h.settings.setOverlayPlacement(
      ShellOverlaySurface.launcher,
      const ShellPopupPlacement(
        anchor: ShellPopupAnchor.center,
        width: 640,
        height: 420,
        margin: 8,
      ),
    );
    await t.pumpAndSettle();
    final after = t.widget<EditableText>(k('accent-hex'));
    expect(identical(before.focusNode, after.focusNode), true);
    expect(after.focusNode.hasFocus, true);
    expect(after.controller.text, '#123456');
    expect(t.takeException(), isNull);
  });
  test('malformed read is non-destructive and reserved IDs are not reused', () {
    expect(TabsCodec.canEdit('[{}]'), false);
    expect(TabsCodec.canEdit('[{"id":"t1","name":"Work","apps":[7]}]'), false);
    final deleted = const LauncherTab(
      id: 't9',
      name: 'Deleted',
      kind: TabKind.custom,
    );
    expect(TabEdits.create([], 'New', reserved: [deleted])!.$2.id, 't10');
  });

  testWidgets(
    'durable journal and active tabs persist in one save and reload',
    (t) async {
      final store = MemoryStore(const ShellSettings());
      var c = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      c.read(shellSettingsProvider);
      await t.pump();
      await t.pump();
      final controller = c.read(shellSettingsProvider.notifier);
      final j = const TabJournal([])
          .delete(const LauncherTab.favorites(), 0, 1);
      controller.setPluginOption(LauncherOptions.tabJournal.id, j.encode());
      controller.setPluginOption(LauncherOptions.tabs.id, '[]');
      await controller.flush();
      expect(store.writes, 1);
      c.dispose();
      c = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      c.read(shellSettingsProvider);
      await t.pump();
      await t.pump();
      expect(LauncherOptions.tabs.read(c.read(shellSettingsProvider)), '[]');
      expect(
        TabJournal.read(
          LauncherOptions.tabJournal.read(c.read(shellSettingsProvider)),
        ).records.single.tab.isFavorites,
        true,
      );
    },
  );
  testWidgets(
    'full active list disables recovery and active ID is ineligible',
    (t) async {
      final active = [
        for (var i = 0; i < 30; i++)
          LauncherTab(id: 't$i', name: 'Tab$i', kind: TabKind.custom),
      ];
      final j = const TabJournal([])
          .delete(const LauncherTab.favorites(), 2, 1);
      final h = await pumpLauncher(
        t,
        options: {
          LauncherOptions.tabs.id: TabsCodec.encode(active),
          LauncherOptions.tabJournal.id: j.encode(),
        },
      );
      await recovery(t);
      expect(find.textContaining('Remove a tab to restore'), findsOneWidget);
      await t.tap(k('menu-restoreFavorites'));
      await t.pump();
      expect(tabs(h).length, 30);
      expect(journal(h).records.length, 1);
      expect(j.eligible([j.records.single.tab]), isEmpty);
    },
  );
  testWidgets('keyboard context on zero tabs can restore', (t) async {
    final j = const TabJournal([]).delete(const LauncherTab.favorites(), 0, 1);
    final h = await pumpLauncher(
      t,
      apps: [],
      options: {
        LauncherOptions.tabs.id: '[]',
        LauncherOptions.tabJournal.id: j.encode(),
      },
    );
    await pressKey(t, LogicalKeyboardKey.contextMenu);
    await t.pump();
    expect(k('menu-restoreFavorites'), findsOneWidget);
    await t.tap(k('menu-restoreFavorites'));
    await t.pump();
    expect(tabs(h).single.isFavorites, true);
    expect(journal(h).records, isEmpty);
  });
  testWidgets('settings deletion uses shared Undo record', (t) async {
    final h = await pumpLauncher(t);
    await pressKey(t, LogicalKeyboardKey.comma, control: true);
    await t.pumpAndSettle();
    await section(t, 'tabs');
    await t.tap(k('tab-delete-favorites'));
    await t.pump();
    expect(journal(h).records.length, 1);
    await t.tap(k('tab-undo'));
    await t.pump();
    expect(journal(h).records, isEmpty);
    expect(tabs(h).single.isFavorites, true);
  });
  testWidgets('failed persistence status has Retry and no saved claim', (
    t,
  ) async {
    await pumpLauncher(t, sync: ShellSettingsSyncPhase.failed);
    await pressKey(t, LogicalKeyboardKey.comma, control: true);
    await t.pumpAndSettle();
    expect(find.textContaining("Couldn't save settings"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Changes saved'), findsNothing);
  });

  test('journal explicit records roundtrip, order/index/content and limit', () {
    var j = const TabJournal([]);
    for (var n = 0; n < 31; n++) {
      j = j.delete(
        LauncherTab(
          id: 't$n',
          name: 'Name$n',
          kind: TabKind.custom,
          apps: ['missing', 'b', 'a'],
        ),
        n,
        n,
      );
    }
    final read = TabJournal.read(j.encode());
    expect(read.valid, true);
    expect(read.records.length, 30);
    expect(read.records.first.tab.id, 't1');
    expect(read.records.last.index, 30);
    expect(read.records.last.tab.apps, ['missing', 'b', 'a']);
    expect(read.eligible([read.records.last.tab]).length, 29);
    expect(read.consume(read.records.last.key).records.length, 29);
  });
  test('invalid journal never invents history', () {
    for (final raw in [
      '{bad',
      '{}',
      '[{}]',
      '[{"sequence":1,"timestamp":1,"index":-1,"tab":{}}]',
    ]) {
      final j = TabJournal.read(raw);
      expect(j.valid, false);
      expect(j.records, isEmpty);
    }
    expect(TabJournal.read('[]').records, isEmpty);
  });
  for (final others in [false, true]) {
    testWidgets('Favorites delete expire reopen restore $others', (t) async {
      final h = await pumpLauncher(
        t,
        options: {
          LauncherOptions.favorites.id: '["terminal.desktop"]',
          LauncherOptions.tabs.id: TabsCodec.encode([
            const LauncherTab.favorites(),
            if (others)
              const LauncherTab(
                id: 't1',
                name: 'Work',
                kind: TabKind.custom,
                apps: ['files.desktop'],
              ),
          ]),
        },
      );
      await background(t);
      expect(k('menu-restoreFavorites'), findsNothing);
      await t.tap(k('menu-barrier'));
      await t.pump();
      await delete(t, 'favorites');
      final key = journal(h).records.single.key;
      await t.pump(const Duration(seconds: 7));
      await h.setVisible(t, false);
      await t.pump();
      await h.setVisible(t, true);
      await t.pump();
      expect(key, isNotEmpty);
      await recovery(t);
      await t.tap(k('menu-restoreFavorites'));
      await t.pump();
      expect(tabs(h).first.id, 'favorites');
      expect(journal(h).records, isEmpty);
      expect(
        h.settings.option(LauncherOptions.favorites.id),
        '["terminal.desktop"]',
      );
      await background(t);
      expect(k('menu-restoreFavorites'), findsNothing);
    });
  }
  testWidgets('legacy absence has no recovery, invalid journal is preserved', (
    t,
  ) async {
    final h = await pumpLauncher(
      t,
      options: {
        LauncherOptions.tabs.id: '[]',
        LauncherOptions.tabJournal.id: '{broken',
      },
    );
    await background(t);
    expect(k('menu-restoreFavorites'), findsNothing);
    expect(h.settings.option(LauncherOptions.tabJournal.id), '{broken');
  });
  testWidgets('Rofi offers only Restore Favorites and keeps custom records', (
    t,
  ) async {
    final saved = const TabJournal([])
        .delete(
          const LauncherTab(
            id: 't9',
            name: 'Tools',
            kind: TabKind.custom,
            apps: ['missing', 'files.desktop', 'terminal.desktop'],
          ),
          0,
          1,
        )
        .delete(const LauncherTab.favorites(), 0, 2);
    final h = await pumpLauncher(
      t,
      options: {
        LauncherOptions.mode.id: 'rofi',
        LauncherOptions.tabs.id: '[]',
        LauncherOptions.favorites.id: '["terminal.desktop"]',
        LauncherOptions.tabJournal.id: saved.encode(),
      },
    );
    await recovery(t);
    expect(find.text('Tools'), findsNothing);
    expect(find.textContaining('Restore tabs'), findsNothing);
    await t.tap(k('menu-restoreFavorites'));
    await t.pump();
    expect(tabs(h).single.isFavorites, true);
    expect(journal(h).records.single.tab.id, 't9');
    expect(
      h.settings.option(LauncherOptions.favorites.id),
      '["terminal.desktop"]',
    );
    await background(t);
    expect(k('menu-restoreFavorites'), findsNothing);
  });
  testWidgets('Undo consumes journal and prevents later recovery', (t) async {
    final h = await pumpLauncher(t);
    await delete(t, 'favorites');
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(journal(h).records, isEmpty);
    expect(tabs(h).where((x) => x.isFavorites).length, 1);
    await background(t);
    expect(k('menu-restoreFavorites'), findsNothing);
  });
  testWidgets('conflicting name offers rename without overwrite', (t) async {
    final saved = const TabJournal([])
        .delete(const LauncherTab.favorites(), 0, 1);
    final h = await pumpLauncher(
      t,
      options: {
        LauncherOptions.tabs.id: TabsCodec.encode([
          const LauncherTab(id: 'new', name: 'Favorites', kind: TabKind.custom),
        ]),
        LauncherOptions.tabJournal.id: saved.encode(),
      },
    );
    await recovery(t);
    await t.tap(k('menu-restoreFavorites'));
    await t.pump();
    expect(k('tab-name-input'), findsOneWidget);
    expect(journal(h).records.length, 1);
    await t.enterText(k('tab-name-input'), 'Recovered');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(tabs(h).map((x) => x.name), ['Recovered', 'Favorites']);
    expect(tabs(h).first.isFavorites, true);
    expect(journal(h).records, isEmpty);
  });
  for (final mode in ['grid', 'rofi']) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('settings single scroll responsive $mode $scale', (t) async {
        await pumpLauncher(
          t,
          panel: mode == 'grid' ? const Size(920, 640) : const Size(640, 420),
          textScale: scale,
          options: {LauncherOptions.mode.id: mode},
        );
        await pressKey(t, LogicalKeyboardKey.comma, control: true);
        await t.pumpAndSettle();
        expect(find.text('Changes saved'), findsNothing);
        expect(find.text('Done'), findsOneWidget);
        for (final id in ['layout', 'look', 'motion', 'tabs', 'behavior']) {
          await section(t, id);
          expect(t.takeException(), isNull);
        }
        await t.ensureVisible(find.text('Done'));
        await t.tap(find.text('Done'));
        await t.pumpAndSettle();
        expect(k('settings-section-selector'), findsNothing);
      });
    }
  }
}
