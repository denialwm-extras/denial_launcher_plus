import 'dart:math' as math;

import 'package:denial_launcher_plus/src/model/tabs.dart';
import 'package:denial_launcher_plus/src/model/tab_journal.dart';
import 'package:denial_launcher_plus/src/options.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';
import 'saved_data_and_undo_test.dart' as r;

void main() {
  for (final language in ['en', 'pt']) {
    final pt = language == 'pt';
    testWidgets('localized Retry failure path $language', (t) async {
      await pumpLauncher(
        t,
        locale: Locale(language),
        sync: ShellSettingsSyncPhase.failed,
      );
      await pressKey(t, LogicalKeyboardKey.comma, control: true);
      await t.pumpAndSettle();
      final retry = find.text(pt ? 'Tentar novamente' : 'Retry');
      expect(retry, findsOneWidget);
      expect(
        find.text(
          pt
              ? 'Não foi possível salvar. Suas mudanças continuam aqui.'
              : "Couldn't save settings. Your changes are still here.",
        ),
        findsOneWidget,
      );
      await t.tap(retry);
      await t.pumpAndSettle();
      expect(find.text('Changes saved'), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets(
      'localized restore conflict preserves personal names $language',
      (t) async {
        final saved = const TabJournal([])
            .delete(const LauncherTab.favorites(name: 'Work Á'), 0, 1);
        final h = await pumpLauncher(
          t,
          locale: Locale(language),
          options: {
            LauncherOptions.tabs.id: TabsCodec.encode([
              const LauncherTab(
                id: 'new',
                name: 'Work Á',
                kind: TabKind.custom,
              ),
            ]),
            LauncherOptions.tabJournal.id: saved.encode(),
          },
        );
        await r.background(t);
        expect(
          find.text(pt ? 'Restaurar favoritos' : 'Restore Favorites'),
          findsOneWidget,
        );
        await t.tap(r.k('menu-restoreFavorites'));
        await t.pump();
        expect(
          find.text(
            pt
                ? 'Já existe uma aba chamada Work Á. Renomeie para restaurar.'
                : 'A tab named Work Á already exists. Rename to restore.',
          ),
          findsOneWidget,
        );
        expect(r.journal(h).records.length, 1);
        expect(r.tabs(h).single.name, 'Work Á');
        await t.enterText(r.k('tab-name-input'), 'Recovered Á');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pump();
        expect(r.tabs(h).map((tab) => tab.name), ['Recovered Á', 'Work Á']);
        expect(r.tabs(h).first.isFavorites, true);
        expect(r.journal(h).records, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }

  test('unknown tab kind stays read-only and creates no recovery history', () {
    const stored =
        '[{"id":"future","kind":"future-kind","name":"Future","apps":[]}]';
    expect(TabsCodec.canEdit(stored), false);
    final journal = TabJournal.read(
      '[{"sequence":1,"timestamp":1,"index":0,"tab":{"id":"future","kind":"future-kind","name":"Future","apps":[]}}]',
    );
    expect(journal.valid, false);
    expect(journal.records, isEmpty);
  });
  for (final mode in ['grid', 'rofi']) {
    for (final language in ['en', 'pt']) {
      testWidgets('three fields full target/focus at 200% $mode $language', (
        t,
      ) async {
        final h = await pumpLauncher(
          t,
          panel: mode == 'grid' ? const Size(920, 640) : const Size(640, 420),
          textScale: 2,
          locale: Locale(language),
          options: {
            LauncherOptions.mode.id: mode,
            LauncherOptions.accent.id: 'custom',
            LauncherOptions.tabs.id: '[]',
            LauncherOptions.iconAnimation.id: 'grow',
          },
        );
        await pressKey(t, LogicalKeyboardKey.comma, control: true);
        await t.pumpAndSettle();
        await selectConfigSection(t, 'look');
        Future<void> check(String id) async {
          await t.ensureVisible(r.k('frame-$id'));
          await t.pumpAndSettle();
          final frame = t.getRect(r.k('frame-$id'));
          expect(frame.height, greaterThanOrEqualTo(40));
          final editor = t.widget<EditableText>(r.k(id));
          final painter = TextPainter(
            text: TextSpan(text: 'Ágj', style: editor.style),
            textDirection: TextDirection.ltr,
            textScaler: const TextScaler.linear(2),
          )..layout();
          expect(frame.height, greaterThanOrEqualTo(painter.height + 8));
          painter.dispose();
          await t.tapAt(frame.topLeft + const Offset(4, 4));
          await t.pump();
          expect(editor.focusNode.hasFocus, true, reason: id);
          expect(t.takeException(), null);
        }

        await check('accent-hex');
        await selectConfigSection(t, 'tabs');
        await t.ensureVisible(r.k('config-new-tab'));
        await t.tap(r.k('config-new-tab'));
        await t.pump();
        await check('config-tab-name');
        await t.enterText(r.k('config-tab-name'), 'Draft');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pump();
        await t.ensureVisible(r.k('add-favorite'));
        await t.tap(r.k('add-favorite'));
        await t.pump();
        await check('favorite-filter');
        expect(
          find.text(language == 'pt' ? 'Concluir' : 'Done'),
          findsOneWidget,
        );
        // Merely opening/focusing fields never changes saved icon motion.
        expect(h.settings.option(LauncherOptions.iconAnimation.id), 'grow');
      });
    }
  }
  testWidgets(
    'full list keeps Settings Restore Favorites disabled with a separate reason',
    (t) async {
      var j = const TabJournal([]);
      for (var i = 0; i < 29; i++) {
        j = j.delete(
          LauncherTab(
            id: 'd$i',
            name: 'Deleted name $i very long tab name',
            kind: TabKind.custom,
          ),
          i,
          i + 1,
        );
      }
      j = j.delete(const LauncherTab.favorites(), 0, 99);
      final active = List.generate(
        30,
        (i) => LauncherTab(id: 'a$i', name: 'Active $i', kind: TabKind.custom),
      );
      final h = await pumpLauncher(
        t,
        textScale: 2,
        options: {
          LauncherOptions.tabs.id: TabsCodec.encode(active),
          LauncherOptions.tabJournal.id: j.encode(),
        },
      );
      await pressKey(t, LogicalKeyboardKey.comma, control: true);
      await t.pumpAndSettle();
      await selectConfigSection(t, 'tabs');
      final button = r.k('config-restore-favorites');
      await t.scrollUntilVisible(
        button,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(r.k('settings-recovery-list'), findsNothing);
      expect(find.textContaining('Deleted name'), findsNothing);
      final semantics = t.ensureSemantics();
      expect(t.getSemantics(button).label, contains('Restore Favorites'));
      expect(t.getSemantics(button).label, contains('Remove a tab'));
      expect(find.text('Remove a tab to restore this one.'), findsOneWidget);
      await t.tap(button, warnIfMissed: false);
      await t.pump();
      expect(r.journal(h).records.length, 30);
      expect(r.tabs(h).length, 30);
      expect(t.takeException(), null);
      semantics.dispose();
    },
  );
  testWidgets(
    'Portuguese zero tabs recovery uses translated menu and consumes one record',
    (t) async {
      final j = const TabJournal([])
          .delete(const LauncherTab.favorites(), 0, 1);
      final h = await pumpLauncher(
        t,
        locale: const Locale('pt', 'BR'),
        options: {
          LauncherOptions.tabs.id: '[]',
          LauncherOptions.tabJournal.id: j.encode(),
          LauncherOptions.favorites.id: '["terminal.desktop"]',
        },
      );
      await r.background(t);
      expect(find.text('Restaurar favoritos'), findsOneWidget);
      expect(find.text('Restaurar abas'), findsNothing);
      await t.tap(r.k('menu-restoreFavorites'));
      await t.pump();
      expect(r.journal(h).records, isEmpty);
      expect(
        h.settings.option(LauncherOptions.favorites.id),
        '["terminal.desktop"]',
      );
    },
  );
  test('semantic disabled/error palette contrast against isolated solid surfaces', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return (math.max(x, y) + .05) / (math.min(x, y) + .05);
    }

    for (final colors in [ShellColorScheme.dark, ShellColorScheme.light]) {
      final surface = colors.surfaceContainer.withValues(alpha: 1);
      expect(
        contrast(colors.textSecondary, surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(colors.performanceBad, surface),
        greaterThanOrEqualTo(4.5),
      );
      // ignore: avoid_print
      print(
        '${colors.brightness} disabled=${contrast(colors.textSecondary, surface).toStringAsFixed(2)} error=${contrast(colors.performanceBad, surface).toStringAsFixed(2)}',
      );
    }
  });
}
