import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:licorice_launcher_plus/licorice_launcher_plus.dart';
import 'package:licorice_launcher_plus/src/model/layout.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// Basic launcher tests. The harness turns system reduced motion on by default, so
// a launch happens at once, as before the launch pulse.
const _pump = pumpLauncher;
const _state = launcherState;
const _key = pressKey;

void main() {
  testWidgets('search filters, the keyboard selects, Enter launches', (
    tester,
  ) async {
    final harness = await _pump(tester);
    expect(harness.focus.hasFocus, isTrue);
    expect(_state(tester).selectedId, 'files.desktop');

    await tester.enterText(find.byKey(LauncherPlusKeys.searchField), 'fi');
    await tester.pump();
    expect(find.byKey(LauncherPlusKeys.item('all:files.desktop')), findsOne);
    expect(find.byKey(LauncherPlusKeys.item('all:firefox.desktop')), findsOne);
    expect(
      find.byKey(LauncherPlusKeys.item('all:terminal.desktop')),
      findsNothing,
    );

    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_state(tester).selectedId, 'firefox.desktop');
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_state(tester).selectedId, 'files.desktop', reason: 'wraps');
    await _key(tester, LogicalKeyboardKey.tab, shift: true);
    expect(_state(tester).selectedId, 'firefox.desktop');

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(harness.launched, ['firefox.desktop']);
    expect(harness.settings.placements, isEmpty);
  });

  testWidgets('Esc clears the query first, then closes', (tester) async {
    final harness = await _pump(tester);
    await tester.enterText(find.byKey(LauncherPlusKeys.searchField), 'term');
    await tester.pump();

    await _key(tester, LogicalKeyboardKey.escape);
    expect(find.text('term'), findsNothing);
    expect(harness.dismissed, 0);
    expect(harness.focus.hasFocus, isTrue);

    await _key(tester, LogicalKeyboardKey.escape);
    expect(harness.dismissed, 1);
  });

  testWidgets('Ctrl+D saves favorites as one JSON string', (tester) async {
    final harness = await _pump(tester);
    expect(_state(tester).selectedId, 'files.desktop');

    await _key(tester, LogicalKeyboardKey.keyD, control: true);
    expect(
      harness.settings.option(LauncherOptions.favorites.id),
      '["files.desktop"]',
    );
    // The favorite now leads the grid in its own top row.
    expect(find.byKey(LauncherPlusKeys.item('all:files.desktop')), findsOne);

    await _key(tester, LogicalKeyboardKey.keyD, control: true);
    expect(harness.settings.option(LauncherOptions.favorites.id), '[]');
    expect(harness.settings.placements, isEmpty);
  });

  testWidgets('Ctrl+M switches mode and writes the placement once', (
    tester,
  ) async {
    final harness = await _pump(tester);
    final settings = harness.settings;
    final denial = settings.state.overlays.placementFor(
      ShellOverlaySurface.launcher,
    );

    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    expect(settings.option(LauncherOptions.mode.id), 'rofi');
    expect(settings.placements, hasLength(1));
    final rofi = settings.placements.single;
    expect(rofi.anchor, ShellPopupAnchor.center);
    expect(rofi.width, 640);
    expect(rofi.height, rofiHeightFor(8));
    expect(rofi.margin, denial.margin);
    // Denial's own placement was kept before the first write.
    expect(
      settings.option(LauncherOptions.originalPlacement.id),
      isA<String>().having((text) => text, 'text', contains('"center"')),
    );
    expect(find.byKey(LauncherPlusKeys.matchCount), findsNothing);
    expect(find.text('3/3'), findsNothing);

    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    expect(settings.placements, hasLength(2));
    expect(settings.placements.last.anchor, ShellPopupAnchor.center);
    expect(settings.placements.last.width, 920);
    final saved = settings.option(LauncherOptions.originalPlacement.id);

    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    expect(settings.placements, hasLength(3));
    expect(
      settings.option(LauncherOptions.originalPlacement.id),
      saved,
      reason: 'the original placement is saved only once',
    );
  });

  testWidgets('follow mode restores Denial placement, then writes nothing', (
    tester,
  ) async {
    final harness = await _pump(tester);
    final settings = harness.settings;
    final denial = settings.state.overlays.placementFor(
      ShellOverlaySurface.launcher,
    );
    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    expect(settings.placements, hasLength(1));

    await _key(tester, LogicalKeyboardKey.comma, control: true);
    await tester.tap(find.byKey(const ValueKey('choice-menu-Position')));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('choice-Position-follow')),
    );
    await tester.tap(find.byKey(const ValueKey('choice-Position-follow')));
    await tester.pump();
    expect(settings.placements, hasLength(2));
    expect(settings.placements.last, denial);

    await _key(tester, LogicalKeyboardKey.escape);
    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    expect(settings.option(LauncherOptions.mode.id), 'grid');
    expect(settings.placements, hasLength(2), reason: 'follow never moves');
  });

  testWidgets('a mode already in place writes nothing', (tester) async {
    final harness = await _pump(
      tester,
      options: {LauncherOptions.position.id: 'center'},
    );
    final settings = harness.settings;
    // Denial's default placement is already centered; only the size moves.
    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    await _key(tester, LogicalKeyboardKey.keyM, control: true);
    final writes = settings.placements.length;
    expect(writes, 2);

    // Picking the position the panel already has writes nothing.
    await _key(tester, LogicalKeyboardKey.comma, control: true);
    await tester.tap(find.byKey(const ValueKey('choice-menu-Position')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('choice-Position-layout')));
    await tester.pump();
    expect(settings.placements, hasLength(writes));
  });

  testWidgets('Ctrl+, opens the settings card and Esc closes it', (
    tester,
  ) async {
    final harness = await _pump(tester);
    await _key(tester, LogicalKeyboardKey.comma, control: true);
    expect(find.byKey(LauncherPlusKeys.configCard), findsOne);
    expect(_state(tester).configOpen, isTrue);

    await _key(tester, LogicalKeyboardKey.escape);
    expect(find.byKey(LauncherPlusKeys.configCard), findsNothing);
    expect(harness.dismissed, 0);
    expect(harness.focus.hasFocus, isTrue);

    await tester.tap(find.byKey(LauncherPlusKeys.gear));
    await tester.pump();
    expect(find.byKey(LauncherPlusKeys.configCard), findsOne);
    expect(harness.settings.placements, isEmpty);
  });

  testWidgets('the tabs page shows favorites and its reset keeps them', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      options: {
        LauncherOptions.favorites.id: '["terminal.desktop","gone.desktop"]',
      },
    );
    await _key(tester, LogicalKeyboardKey.comma, control: true);
    await selectConfigSection(tester, 'tabs');
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('favorite-terminal.desktop')),
    );
    expect(find.byKey(const ValueKey('favorite-terminal.desktop')), findsOne);
    expect(find.text('gone.desktop (not installed)'), findsOne);

    await tester.ensureVisible(find.byKey(const ValueKey('reset-tabs')));
    await tester.tap(find.byKey(const ValueKey('reset-tabs')));
    await tester.pump();
    expect(
      harness.settings.option(LauncherOptions.favorites.id),
      '["terminal.desktop","gone.desktop"]',
    );
  });

  for (final mode in LauncherMode.values) {
    testWidgets('the smallest ${mode.value} panel lays out cleanly', (
      tester,
    ) async {
      await _pump(
        tester,
        panel: mode == LauncherMode.grid
            ? const Size(560, 360)
            : Size(400, rofiHeightFor(5)),
        textScale: 1.5,
        options: {
          LauncherOptions.mode.id: mode.value,
          LauncherOptions.columns.id: 10,
          LauncherOptions.iconSize.id: 64,
          LauncherOptions.favorites.id: '["files.desktop"]',
        },
      );
      await _key(tester, LogicalKeyboardKey.comma, control: true);
      await selectConfigSection(tester, 'tabs');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
