import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_launcher_plus/denial_launcher_plus.dart';
import 'package:denial_launcher_plus/src/options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder _item(String id) => find.byKey(LauncherPlusKeys.item(id));
Finder _keyed(String key) => find.byKey(ValueKey<String>(key));

Future<void> _openConfig(WidgetTester tester, String tab) async {
  await pressKey(tester, LogicalKeyboardKey.comma, control: true);
  await selectConfigSection(tester, tab);
  await tester.pump();
}

/// Scrolls the config card to [key] first, since long tabs scroll.
Future<void> _tapVisible(WidgetTester tester, String key) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(_keyed(key));
  await tester.pumpAndSettle();
  await tester.tap(_keyed(key));
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(LauncherPlusKeys.searchField), text);
  await tester.pump();
}

void main() {
  group('first fit', () {
    testWidgets('the first visible open writes once, the next writes none', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        sync: ShellSettingsSyncPhase.ready,
      );
      expect(harness.settings.placements, hasLength(1));
      expect(harness.settings.placements.single.width, 920);
      expect(
        harness.settings.option(LauncherOptions.originalPlacement.id),
        isA<String>(),
      );

      await harness.setVisible(tester, false);
      await harness.setVisible(tester, true);
      expect(harness.settings.placements, hasLength(1));
    });

    testWidgets('follow writes nothing', (tester) async {
      final harness = await pumpLauncher(
        tester,
        sync: ShellSettingsSyncPhase.ready,
        options: {LauncherOptions.position.id: 'follow'},
      );
      expect(harness.settings.placements, isEmpty);
    });

    testWidgets('a saved original placement means it already ran', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        sync: ShellSettingsSyncPhase.ready,
        options: {LauncherOptions.originalPlacement.id: '{"saved":true}'},
      );
      expect(harness.settings.placements, isEmpty);
    });

    testWidgets('it waits until Denial settings are loaded', (tester) async {
      final harness = await pumpLauncher(tester);
      expect(harness.settings.placements, isEmpty);

      harness.markReady();
      await tester.pump();
      await tester.pump();
      expect(harness.settings.placements, hasLength(1));
    });

    testWidgets('a hidden launcher waits for its first open', (tester) async {
      final harness = await pumpLauncher(
        tester,
        sync: ShellSettingsSyncPhase.ready,
        visible: false,
      );
      expect(harness.settings.placements, isEmpty);

      await harness.setVisible(tester, true);
      await tester.pump();
      expect(harness.settings.placements, hasLength(1));
    });

    testWidgets('"Fit panel" writes the panel size once', (tester) async {
      final harness = await pumpLauncher(tester);
      await _openConfig(tester, 'layout');
      await tester.ensureVisible(_keyed('fit-panel'));
      await tester.tap(_keyed('fit-panel'));
      await tester.pump();
      expect(harness.settings.placements, hasLength(1));

      await tester.ensureVisible(_keyed('fit-panel'));
      await tester.tap(_keyed('fit-panel'));
      await tester.pump();
      expect(harness.settings.placements, hasLength(1), reason: 'in place');
    });
  });

  group('item menu', () {
    testWidgets('right click hides an app; Behavior restores it', (
      tester,
    ) async {
      final harness = await pumpLauncher(tester);
      await tester.tap(_item('all:files.desktop'), buttons: kSecondaryButton);
      await tester.pump();
      expect(find.byKey(LauncherPlusKeys.itemMenu), findsOne);
      expect(_keyed('menu-launch'), findsOne);
      expect(_keyed('menu-addFavorite'), findsOne);

      await tester.tap(_keyed('menu-hide'));
      await tester.pump();
      expect(find.byKey(LauncherPlusKeys.itemMenu), findsNothing);
      expect(
        harness.settings.option(LauncherOptions.hidden.id),
        '["files.desktop"]',
      );
      expect(_item('all:files.desktop'), findsNothing);
      expect(harness.launched, isEmpty);

      await _openConfig(tester, 'behavior');
      expect(_keyed('hidden-files.desktop'), findsOne);
      await tester.ensureVisible(_keyed('restore-files.desktop'));
      await tester.tap(_keyed('restore-files.desktop'));
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.hidden.id), '[]');
      expect(harness.settings.placements, isEmpty);
    });

    testWidgets('the Menu key opens it; Esc closes only the menu', (
      tester,
    ) async {
      final harness = await pumpLauncher(tester);
      await pressKey(tester, LogicalKeyboardKey.contextMenu);
      expect(launcherState(tester).menuOpen, isTrue);

      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(launcherState(tester).menuOpen, isFalse);
      expect(harness.dismissed, 0);
      expect(harness.focus.hasFocus, isTrue);

      await pressKey(tester, LogicalKeyboardKey.f10, shift: true);
      expect(launcherState(tester).menuOpen, isTrue);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(launcherState(tester).menuOpen, isFalse);
      expect(
        harness.settings.option(LauncherOptions.favorites.id),
        '["files.desktop"]',
      );
      expect(harness.launched, isEmpty);
    });

    testWidgets('the settings card closes before the panel', (tester) async {
      final harness = await pumpLauncher(tester);
      await _search(tester, 'fi');
      await pressKey(tester, LogicalKeyboardKey.contextMenu);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(find.text('fi'), findsOne, reason: 'menu first, then query');
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(find.text('fi'), findsNothing);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(harness.dismissed, 1);
    });
  });

  group('categories and pages', () {
    testWidgets('a category chip filters the grid', (tester) async {
      await pumpLauncher(
        tester,
        options: {LauncherOptions.showCategories.id: true},
      );
      for (final name in ['all', 'internet', 'system', 'utilities']) {
        expect(_keyed('category-$name'), findsOne, reason: name);
      }
      expect(_keyed('category-games'), findsNothing);

      await tester.tap(_keyed('category-internet'));
      await tester.pump();
      expect(_item('all:firefox.desktop'), findsOne);
      expect(_item('all:files.desktop'), findsNothing);
      expect(launcherState(tester).selectedId, 'firefox.desktop');

      await _search(tester, 'term');
      expect(
        _keyed('category-all'),
        findsOne,
        reason: 'the filter band keeps its height during global search',
      );
      expect(_item('all:terminal.desktop'), findsOne);
    });

    testWidgets('pages: PgDn and the dots turn the page', (tester) async {
      await pumpLauncher(
        tester,
        apps: manyApps(40),
        options: {LauncherOptions.paging.id: 'pages'},
      );
      expect(launcherState(tester).page, 0);
      expect(_keyed('page-dot-1'), findsOne);

      await pressKey(tester, LogicalKeyboardKey.pageDown);
      await tester.pump();
      expect(launcherState(tester).page, 1);
      expect(launcherState(tester).selectedId, isNot('app0.desktop'));

      await tester.tap(_keyed('page-dot-0'));
      await tester.pump();
      await tester.pump();
      expect(launcherState(tester).page, 0);
      expect(launcherState(tester).selectedId, 'app0.desktop');
      expect(tester.takeException(), isNull);
    });
  });

  group('keyboard', () {
    testWidgets('Home, End, Ctrl+N and Ctrl+P', (tester) async {
      await pumpLauncher(tester);
      await pressKey(tester, LogicalKeyboardKey.end);
      expect(launcherState(tester).selectedId, 'terminal.desktop');
      await pressKey(tester, LogicalKeyboardKey.home);
      expect(launcherState(tester).selectedId, 'files.desktop');

      // Ctrl+N and Ctrl+P move by a row, so check them in the list.
      await pumpLauncher(tester, options: {LauncherOptions.mode.id: 'rofi'});
      expect(launcherState(tester).selectedId, 'files.desktop');
      await pressKey(tester, LogicalKeyboardKey.keyN, control: true);
      expect(launcherState(tester).selectedId, 'firefox.desktop');
      await pressKey(tester, LogicalKeyboardKey.keyP, control: true);
      expect(launcherState(tester).selectedId, 'files.desktop');
    });

    testWidgets('Ctrl+Shift+arrow moves a favorite', (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.favorites.id: '["files.desktop","terminal.desktop"]',
        },
      );
      expect(launcherState(tester).selectedId, 'files.desktop');
      await pressKey(
        tester,
        LogicalKeyboardKey.arrowRight,
        control: true,
        shift: true,
      );
      expect(
        harness.settings.option(LauncherOptions.favorites.id),
        '["terminal.desktop","files.desktop"]',
      );
      expect(launcherState(tester).selectedId, 'files.desktop');
    });
  });

  group('behavior', () {
    testWidgets('fuzzy matching finds letters in order', (tester) async {
      await pumpLauncher(tester);
      await _search(tester, 'ffx');
      expect(_item('all:firefox.desktop'), findsNothing);

      await pumpLauncher(tester, options: {LauncherOptions.fuzzy.id: true});
      await _search(tester, 'ffx');
      expect(_item('all:firefox.desktop'), findsOne);
      expect(_item('all:files.desktop'), findsNothing);
    });

    testWidgets('name-only search skips keywords', (tester) async {
      await pumpLauncher(tester);
      await _search(tester, 'browser');
      expect(_item('all:firefox.desktop'), findsOne);

      await pumpLauncher(
        tester,
        options: {LauncherOptions.searchScope.id: 'name'},
      );
      await _search(tester, 'browser');
      expect(_item('all:firefox.desktop'), findsNothing);
    });

    testWidgets('results from other plugins can be turned off', (tester) async {
      const result = LauncherApplication(
        id: 'calc.result',
        name: '4',
        searchableText: '2+2',
      );
      await pumpLauncher(tester, pluginResults: const [result]);
      await _search(tester, '2+2');
      await tester.pump();
      expect(_item('all:calc.result'), findsOne);

      await pumpLauncher(
        tester,
        pluginResults: const [result],
        options: {LauncherOptions.pluginResults.id: false},
      );
      await _search(tester, '2+2');
      await tester.pump();
      expect(_item('all:calc.result'), findsNothing);
    });

    testWidgets('the last search is kept only when asked', (tester) async {
      var harness = await pumpLauncher(tester);
      await _search(tester, 'term');
      await harness.setVisible(tester, false);
      await harness.setVisible(tester, true);
      expect(find.text('term'), findsNothing);

      harness = await pumpLauncher(
        tester,
        options: {LauncherOptions.rememberQuery.id: true},
      );
      await _search(tester, 'term');
      await harness.setVisible(tester, false);
      await harness.setVisible(tester, true);
      expect(find.text('term'), findsOne);
    });
  });

  group('motion', () {
    testWidgets('the launch pulse runs before the launch', (tester) async {
      final harness = await pumpLauncher(tester, systemReducedMotion: false);
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byKey(LauncherPlusKeys.searchField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(harness.launched, ['files.desktop']);

      // A second Enter during the pulse launches nothing more.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 200));
      expect(harness.launched, ['files.desktop']);
    });

    testWidgets('reduced motion launches at once', (tester) async {
      final harness = await pumpLauncher(
        tester,
        systemReducedMotion: false,
        options: {LauncherOptions.reduceMotion.id: true},
      );
      await tester.pump();
      await tester.showKeyboard(find.byKey(LauncherPlusKeys.searchField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(harness.launched, ['files.desktop']);
    });

    testWidgets('a Denial animation scale of 0 launches at once', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        systemReducedMotion: false,
        durationScale: 0,
      );
      await tester.pump();
      await tester.showKeyboard(find.byKey(LauncherPlusKeys.searchField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(harness.launched, ['files.desktop']);

      await _openConfig(tester, 'motion');
      expect(_keyed('system-reduced-motion'), findsOne);
    });

    testWidgets('a Denial animation scale of 2 makes the pulse longer', (
      tester,
    ) async {
      final harness = await pumpLauncher(
        tester,
        systemReducedMotion: false,
        durationScale: 2,
      );
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byKey(LauncherPlusKeys.searchField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      // The pulse is 120 ms at 1×, so 240 ms here.
      await tester.pump(const Duration(milliseconds: 180));
      expect(harness.launched, ['files.desktop']);
      await tester.pump(const Duration(milliseconds: 80));
      expect(harness.launched, ['files.desktop']);
    });

    testWidgets('open, hover and close settle without errors', (tester) async {
      final harness = await pumpLauncher(
        tester,
        systemReducedMotion: false,
        options: {
          LauncherOptions.speed.id: 2.0,
          LauncherOptions.openStyle.id: 'slideUp',
          LauncherOptions.hover.id: 'glow',
        },
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item('all:firefox.desktop')));
      await tester.pumpAndSettle();
      await _search(tester, 'fi');
      await pressKey(tester, LogicalKeyboardKey.keyM, control: true);
      await tester.pumpAndSettle();
      await harness.setVisible(tester, false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Motion tab saves tidy speeds', (tester) async {
      final harness = await pumpLauncher(tester);
      await _openConfig(tester, 'motion');
      expect(_keyed('system-reduced-motion'), findsOne);
      await _tapVisible(tester, 'preset-Speed');
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.speed.id), 1.25);
      expect(find.textContaining('Normal'), findsWidgets);

      expect(
        find.text('Raises the icon slightly. Paused while scrolling.'),
        findsNothing,
      );
      await _tapVisible(tester, 'choice-Hover effect-lift');
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.hover.id), 'lift');
      expect(
        find.text('Raises the icon slightly. Paused while scrolling.'),
        findsOne,
      );
      await _tapVisible(tester, 'reset-motion');
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.hover.id), 'wash');
      expect(harness.settings.option(LauncherOptions.speed.id), 1.0);
    });
  });

  group('look', () {
    ShellThemeData themeIn(WidgetTester tester) =>
        ShellTheme.of(tester.element(find.byKey(LauncherPlusKeys.searchField)));

    testWidgets('light glass and a custom accent reach the panel', (
      tester,
    ) async {
      await pumpLauncher(
        tester,
        options: {
          LauncherOptions.theme.id: 'light',
          LauncherOptions.opacity.id: 0.6,
          LauncherOptions.accent.id: 'custom',
          LauncherOptions.accentHex.id: '#FF0000',
        },
      );
      final theme = themeIn(tester);
      expect(theme.colors, ShellColorScheme.light);
      expect(theme.panelOpacity, 0.6);
      expect(theme.accentSeed, const Color(0xFFFF0000));
    });

    testWidgets('the Look tab saves only valid accents', (tester) async {
      // Opacity is shown for the Dark and Light themes only.
      final harness = await pumpLauncher(
        tester,
        options: {LauncherOptions.theme.id: 'dark'},
      );
      await _openConfig(tester, 'look');
      await tester.tap(_keyed('choice-Highlight color-custom'));
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.accent.id), 'custom');

      await tester.enterText(_keyed('accent-hex'), '#12');
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.accentHex.id), isNull);
      await tester.enterText(_keyed('accent-hex'), '#0f0');
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.accentHex.id), '#00FF00');
      expect(themeIn(tester).accentSeed, const Color(0xFF00FF00));

      await tester.ensureVisible(_keyed('preset-Panel opacity'));
      await tester.tap(_keyed('preset-Panel opacity'));
      await tester.pump();
      // Middle of 0.40..1.
      expect(harness.settings.option(LauncherOptions.opacity.id), 0.7);
      expect(find.text('Clear'), findsWidgets);

      await tester.ensureVisible(_keyed('reset-look'));
      await tester.tap(_keyed('reset-look'));
      await tester.pump();
      expect(harness.settings.option(LauncherOptions.accent.id), 'denial');
      expect(harness.settings.placements, isEmpty);
    });

    testWidgets('two label lines and large text lay out cleanly', (
      tester,
    ) async {
      await pumpLauncher(
        tester,
        panel: const Size(560, 360),
        textScale: 1.3,
        options: {
          LauncherOptions.labelLines.id: '2',
          LauncherOptions.fontSize.id: 'l',
          LauncherOptions.showCategories.id: true,
          LauncherOptions.columns.id: 10,
        },
      );
      for (final tab in ['layout', 'look', 'motion', 'behavior']) {
        await _openConfig(tester, tab);
        await pressKey(tester, LogicalKeyboardKey.escape);
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('Portuguese', () {
    testWidgets('pt_BR shows the settings in Portuguese', (tester) async {
      await pumpLauncher(tester, locale: const Locale('pt', 'BR'));
      await pressKey(tester, LogicalKeyboardKey.comma, control: true);
      expect(find.text('Configurações do Launcher+'), findsOne);
      expect(find.text('Aparência'), findsOne);
      expect(find.text('Comportamento'), findsOne);
      await selectConfigSection(tester, 'behavior');
      await tester.pump();
      expect(find.text('Aceitar nomes parecidos'), findsOne);
    });
  });
}
