import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:licorice_launcher_plus/src/model/presets.dart';

import 'support/preset_maps.dart';

import 'package:licorice_launcher_plus/src/launcher_plus.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  testWidgets(
    'Favorites tab follows saved order and preserves selection on reorder',
    (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {
          LauncherOptions.favorites.id: '["terminal.desktop","files.desktop"]',
        },
      );
      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(launcherState(tester).selectedId, 'terminal.desktop');
      await pressKey(
        tester,
        LogicalKeyboardKey.arrowRight,
        control: true,
        shift: true,
      );
      await tester.pumpAndSettle();
      expect(
        harness.settings.option(LauncherOptions.favorites.id),
        '["files.desktop","terminal.desktop"]',
      );
      expect(launcherState(tester).selectedId, 'terminal.desktop');
    },
  );

  testWidgets('icons animate independently when panel opening is None', (
    tester,
  ) async {
    await pumpLauncher(
      tester,
      systemReducedMotion: false,
      options: {
        LauncherOptions.openStyle.id: 'none',
        LauncherOptions.iconAnimation.id: 'Shake',
        LauncherOptions.animateIcons.id: true,
      },
    );
    // The icon checks it is on screen after the first layout, so
    // its effect starts one frame after the open.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final icons = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_AnimatedAppIcon',
    );
    final transforms = find
        .descendant(of: icons.first, matching: find.byType(Transform))
        .evaluate()
        .map((e) => e.widget as Transform);
    expect(
      transforms.any((t) => t.transform.storage[1].abs() > 0.00001),
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
  });

  for (final mode in ['grid', 'rofi']) {
    for (final style in ['None', 'Shake', 'Grow', 'Bounce', 'Spin']) {
      testWidgets('$mode $style settles on two openings and hover', (
        tester,
      ) async {
        final harness = await pumpLauncher(
          tester,
          systemReducedMotion: false,
          options: {
            LauncherOptions.mode.id: mode,
            LauncherOptions.iconAnimation.id: style,
            LauncherOptions.animateIcons.id: true,
            LauncherOptions.tooltips.id: true,
          },
        );
        await tester.pumpAndSettle();
        await harness.setVisible(tester, false);
        await tester.pumpAndSettle();
        await harness.setVisible(tester, true);
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        final icon = find
            .byWidgetPredicate((w) => w.runtimeType.toString() == '_AppIcon')
            .first;
        await mouse.moveTo(tester.getCenter(icon));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
      });
    }
  }

  for (final mode in ['grid', 'rofi']) {
    for (final style in ['Grow']) {
      testWidgets(
        '$mode $style has a finite non-hover transform on every trigger',
        (tester) async {
          final harness = await pumpLauncher(
            tester,

            systemReducedMotion: false,
            options: {
              LauncherOptions.mode.id: mode,
              LauncherOptions.openStyle.id: 'none',
              LauncherOptions.iconAnimation.id: style,
              LauncherOptions.animateIcons.id: true,
            },
          );
          final icon = find
              .byWidgetPredicate(
                (w) => w.runtimeType.toString() == '_AnimatedAppIcon',
              )
              .first;
          Future<void> pulseIsVisible() async {
            await tester.pump(); // establish the ticker timestamp after rebuild
            await tester.pump(const Duration(milliseconds: 120));
            final scales = find
                .descendant(of: icon, matching: find.byType(Transform))
                .evaluate()
                .map((e) => (e.widget as Transform).transform.storage[0]);
            expect(
              scales.any((v) => v > 1.01),
              isTrue,
              reason:
                  'selected=${launcherState(tester).selectedId} favorites=${harness.settings.option(LauncherOptions.favorites.id)} scales=${scales.toList()}',
            );
            await tester.pumpAndSettle();
            final settled = find
                .descendant(of: icon, matching: find.byType(Transform))
                .evaluate()
                .map((e) => (e.widget as Transform).transform.storage[0]);
            expect(settled.every((v) => (v - 1).abs() < .0001), isTrue);
          }

          await pulseIsVisible(); // initial open without any pointer
          await harness.setVisible(tester, false);
          await tester.pumpAndSettle();
          await harness.setVisible(tester, true);
          await pulseIsVisible();
          harness.focus.requestFocus();
          await tester.pump();
          await pressKey(tester, LogicalKeyboardKey.keyD, control: true);
          await pulseIsVisible(); // favorite trigger, pointer still absent
          if (style == 'Grow') {
            await pressKey(tester, LogicalKeyboardKey.keyD, control: true);
            await pulseIsVisible(); // un-favorite restores full Rofi catalog
            final selected = launcherState(tester).selectedId;
            await pressKey(tester, LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(launcherState(tester).selectedId, isNot(selected));
            await pressKey(tester, LogicalKeyboardKey.tab, shift: true);
            expect(launcherState(tester).selectedId, selected);
            await pulseIsVisible(); // selection trigger
          }
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.moveTo(tester.getCenter(icon));
          await tester.pumpAndSettle();
          final hoverScales = find
              .descendant(of: icon, matching: find.byType(Transform))
              .evaluate()
              .map((e) => (e.widget as Transform).transform.storage[0]);
          expect(hoverScales.any((v) => (v - 1.06).abs() < .001), isTrue);
          await mouse.moveTo(Offset.zero);
          await tester.pumpAndSettle();
          expect(tester.binding.transientCallbackCount, 0);
        },
      );
    }
    testWidgets(
      '$mode config traps Tab and ShiftTab, Esc restores query focus',
      (tester) async {
        final harness = await pumpLauncher(
          tester,
          options: {LauncherOptions.mode.id: mode},
        );
        await tester.enterText(
          find.byKey(LauncherPlusKeys.searchField),
          'Files',
        );
        await tester.pumpAndSettle();
        await pressKey(tester, LogicalKeyboardKey.comma, control: true);
        await tester.pumpAndSettle();
        final card = tester.element(find.byKey(LauncherPlusKeys.configCard));
        final visited = <FocusNode>{};
        for (final reverse in [false, true]) {
          for (var i = 0; i < 35; i++) {
            await pressKey(tester, LogicalKeyboardKey.tab, shift: reverse);
            await tester.pump();
            final focus = FocusManager.instance.primaryFocus!;
            visited.add(focus);
            expect(
              focus.nearestScope!.traversalEdgeBehavior,
              TraversalEdgeBehavior.closedLoop,
            );
            expect(focus.context, isNotNull);
            expect(
              focus.context!.findAncestorWidgetOfExactType<LauncherPlus>(),
              isNotNull,
            );
            var inCard = identical(focus.context, card);
            focus.context!.visitAncestorElements((e) {
              if (e == card) inCard = true;
              return true;
            });
            expect(inCard, isTrue, reason: focus.debugLabel);
            expect(harness.focus.hasFocus, isFalse);
          }
        }
        expect(visited.length, greaterThan(2));
        await pressKey(tester, LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(harness.focus.hasFocus, isTrue);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText).first)
              .controller
              .text,
          'Files',
        );
        expect(harness.launched, isEmpty);
      },
    );
    testWidgets(
      '$mode confirmation excludes search focus and cannot launch on Enter',
      (tester) async {
        final harness = await pumpLauncher(
          tester,
          options: {
            LauncherOptions.mode.id: mode,
            LauncherOptions.powerButtons.id: '["logout"]',
          },
        );
        final fake =
            harness.container.read(sessionPowerProvider.notifier) as TestPower;
        await tester.tap(find.bySemanticsLabel('Log out').first);
        await tester.pumpAndSettle();
        for (final reverse in [false, true]) {
          for (var i = 0; i < 8; i++) {
            await pressKey(tester, LogicalKeyboardKey.tab, shift: reverse);
            await tester.pump();
            expect(harness.focus.hasFocus, isFalse);
            expect(
              FocusManager.instance.primaryFocus!.nearestScope!.debugLabel,
              'launcher-power-scope',
            );
          }
        }
        harness.focus
            .requestFocus(); // even a stale host request cannot focus behind it
        await tester.pump();
        expect(harness.focus.hasFocus, isFalse);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.enter);
        await tester.pump();
        tester
            .widget<EditableText>(find.byType(EditableText).first)
            .onSubmitted
            ?.call('');
        await tester.pump();
        expect(harness.launched, isEmpty);
        expect(fake.confirmations, 0);
        // Restore focus to a confirm control to exercise Esc through the scope.
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Log out').first);
        await tester.pumpAndSettle();
        await pressKey(tester, LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          harness.container.read(sessionPowerProvider).confirmationAction,
          isNull,
        );
        expect(harness.focus.hasFocus, isTrue);
      },
    );
  }
  testWidgets(
    'small grid with Hyper typography scrolls full last lines into view',
    (tester) async {
      final apps = manyApps(35)
          .map(
            (a) => LauncherApplication(
              id: a.id,
              name: 'Long application name with complete second line ${a.id}',
              searchableText: 'utility',
            ),
          )
          .toList();
      await pumpLauncher(
        tester,
        panel: const Size(480, 360),
        apps: apps,
        textScale: 1.5,
        options: {
          LauncherOptions.iconSize.id: 80.0,
          LauncherOptions.textSize.id: 20.0,
          LauncherOptions.spacing.id: 32.0,
          LauncherOptions.labelLines.id: '2',
          LauncherOptions.paging.id: 'scroll',
          LauncherOptions.showRecent.id: false,
        },
      );
      await tester.pumpAndSettle();
      for (final id in [apps.first.id, apps.last.id]) {
        final tile = find.byKey(LauncherPlusKeys.item('all:$id'));
        final scroll = find
            .descendant(
              of: find.byType(LauncherPlus),
              matching: find.byType(CustomScrollView),
            )
            .first;
        await tester.scrollUntilVisible(
          tile,
          100,
          scrollable: find
              .descendant(of: scroll, matching: find.byType(Scrollable))
              .first,
        );
        final label = find
            .descendant(of: tile, matching: find.byType(Text))
            .first;
        await Scrollable.ensureVisible(tester.element(label), alignment: 1);
        await tester.pumpAndSettle();
        expectCompleteLines(tester, label, expectedLines: 2);
        final viewport = tester.getRect(scroll);
        final painted = tester.getRect(label);
        expect(viewport.inflate(.1).contains(painted.topLeft), isTrue);
        expect(viewport.inflate(.1).contains(painted.bottomRight), isTrue);
        expect(tester.takeException(), isNull);
      }
    },
  );
  test('all checkpoint maps have six strictly increasing finite values', () {
    for (final map in presetMaps.values) {
      expect(map.length, 6);
      for (var i = 1; i < 6; i++) {
        expect(map[i].isFinite, isTrue);
        expect(map[i], greaterThan(map[i - 1]));
      }
    }
    expect(nearestPreset([0, 2, 4, 6, 8, 10], 3), 1);
  });
  for (final mode in ['grid', 'rofi']) {
    for (var checkpoint = 0; checkpoint < 6; checkpoint++) {
      testWidgets('$mode checkpoint $checkpoint: long labels and bounds', (
        tester,
      ) async {
        final width =
            presetMaps[mode == 'grid' ? 'gridWidth' : 'rofiWidth']![checkpoint];
        final height =
            presetMaps[mode == 'grid'
                ? 'gridHeight'
                : 'rofiHeight']![checkpoint];
        final apps = [
          for (var i = 0; i < 60; i++)
            LauncherApplication(
              id: 'app$i.desktop',
              name: 'A long unbroken title ${'LongWord' * 15} $i',
              searchableText: 'utility network',
            ),
        ];
        await pumpLauncher(
          tester,
          panel: Size(width, height),
          apps: apps,
          textScale: 1.25,
          options: {
            LauncherOptions.mode.id: mode,
            LauncherOptions.iconSize.id: 80.0,
            LauncherOptions.columns.id: 10.0,
            LauncherOptions.textSize.id: 20.0,
            LauncherOptions.spacing.id: 32.0,
            LauncherOptions.labelLines.id: '2',
            LauncherOptions.showCategories.id: true,
            LauncherOptions.paging.id: 'pages',
            LauncherOptions.favorites.id: '["app0.desktop"]',
          },
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final panel = tester.getRect(find.byType(LauncherPlus));
        final tiles = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith(
                'launcher-plus-item-',
              ),
        );
        var checked = 0;
        for (final element in tiles.evaluate()) {
          final tileFinder = find.byWidget(element.widget);
          final rect = tester.getRect(tileFinder);
          // Sliver caches may be offscreen. Validate their content too;
          // scrolling/painted viewport coverage is tested separately below.
          expect(rect.width, lessThanOrEqualTo(panel.width));
          for (final icon
              in find
                  .descendant(
                    of: tileFinder,
                    matching: find.byWidgetPredicate(
                      (w) => w.runtimeType.toString() == '_AppIcon',
                    ),
                  )
                  .evaluate()) {
            final bounds = tester.getRect(find.byWidget(icon.widget));
            expect(rect.inflate(.1).contains(bounds.topLeft), isTrue);
            expect(rect.inflate(.1).contains(bounds.bottomRight), isTrue);
            checked++;
          }
          for (final badge
              in find
                  .descendant(of: tileFinder, matching: find.byType(Icon))
                  .evaluate()) {
            final bounds = tester.getRect(find.byWidget(badge.widget));
            expect(rect.inflate(.1).contains(bounds.topLeft), isTrue);
            expect(rect.inflate(.1).contains(bounds.bottomRight), isTrue);
          }
          for (final text
              in find
                  .descendant(of: tileFinder, matching: find.byType(Text))
                  .evaluate()) {
            final label = find.byWidget(text.widget);
            final bounds = tester.getRect(label);
            expect(rect.inflate(.1).contains(bounds.bottomRight), isTrue);
            expectCompleteLines(tester, label, container: rect);
          }
        }
        expect(checked, greaterThan(0));
        await pressKey(tester, LogicalKeyboardKey.comma, control: true);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('no person button, even with older saved session settings', (
    tester,
  ) async {
    await pumpLauncher(tester);
    expect(find.byIcon(Icons.person_rounded), findsNothing);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    await pumpLauncher(
      tester,
      options: {
        LauncherOptions.powerButtons.id: '["session","lock","logout"]',
        LauncherOptions.powerMenu.id: '["logout"]',
      },
    );
    expect(find.byIcon(Icons.person_rounded), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
  });
  testWidgets(
    'session request, cancellation and confirmation use only the fake',
    (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {LauncherOptions.powerButtons.id: '["logout"]'},
      );
      final controller =
          harness.container.read(sessionPowerProvider.notifier) as TestPower;
      await tester.tap(find.bySemanticsLabel('Log out').first);
      await tester.pump();
      expect(controller.requested, [SessionPowerAction.logout]);
      expect(controller.confirmations, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(controller.confirmations, 0);
      await tester.tap(find.bySemanticsLabel('Log out').first);
      await tester.pump();
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      expect(controller.confirmations, 1);
    },
  );
  testWidgets(
    'busy, error and unavailable power states never execute real actions',
    (tester) async {
      final harness = await pumpLauncher(
        tester,
        options: {LauncherOptions.powerButtons.id: '["logout","suspend"]'},
      );
      final fake =
          harness.container.read(sessionPowerProvider.notifier) as TestPower;
      fake.simulate(
        busy: SessionPowerAction.logout,
        error: 'Fake service error',
      );
      await tester.pump();
      expect(find.text('Fake service error'), findsOne);
      await tester.tap(find.bySemanticsLabel('Log out').first);
      await tester.pump();
      expect(fake.requested, isEmpty);
      fake.simulate();
      await tester.pump();
      // Initial fake logind snapshot has no suspend service.
      await tester.tap(
        find.bySemanticsLabel('Session service unavailable').first,
      );
      expect(fake.requested, isEmpty);
    },
  );
  testWidgets('favorite badge leaves tile and label centers unchanged', (
    tester,
  ) async {
    final harness = await pumpLauncher(tester);
    final tile = find.byKey(LauncherPlusKeys.item('all:files.desktop'));
    final before = tester.getRect(tile);
    final label = find.descendant(of: tile, matching: find.text('Files'));
    final labelBefore = tester.getRect(label);
    await pressKey(tester, LogicalKeyboardKey.keyD, control: true);
    await tester.pumpAndSettle();
    expect(tester.getRect(tile), before);
    expect(tester.getRect(label), labelBefore);
    expect(
      harness.settings.option(LauncherOptions.favorites.id),
      '["files.desktop"]',
    );
  });
  testWidgets('500 apps stay virtualized at reference size', (tester) async {
    final watch = Stopwatch()..start();
    await pumpLauncher(tester, apps: manyApps(500));
    await tester.pumpAndSettle();
    final rendered = find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith(
                'launcher-plus-item-',
              ),
        )
        .evaluate()
        .length;
    expect(rendered, lessThan(100));
    // Test-runner wall time, not a production frame-rate measurement.
    debugPrint(
      '500 apps, $rendered retained tiles, ${watch.elapsedMilliseconds} ms test wall time',
    );
  });
  testWidgets('preset drag previews in memory and writes only at release', (
    tester,
  ) async {
    final harness = await pumpLauncher(tester, followPlacement: true);
    await pressKey(tester, LogicalKeyboardKey.comma, control: true);
    await tester.pumpAndSettle();
    final target = find.byKey(const ValueKey('preset-grid Width'));
    final panel = find.byKey(const ValueKey('panel-material'));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    final id = LauncherOptions.gridWidth.id;
    int widthWrites() =>
        harness.settings.writes.where((w) => w.$1 == id).length;
    final rect = tester.getRect(target);
    final left = Offset(rect.left + 20, rect.center.dy);
    final right = Offset(rect.right - 20, rect.center.dy);

    // Drag: preview in memory only, then exactly one write at release.
    final before =
        harness.settings.option(id) ?? LauncherOptions.gridWidth.initial;
    final panelBefore = tester.getSize(panel).width;
    final sampleBefore = LauncherOptions.gridWidth.initial;
    final gesture = await tester.startGesture(left);
    await gesture.moveTo(right);
    await tester.pump();
    expect(
      harness.settings.option(id),
      harness.settings.option(id) == null ? null : before,
    );
    expect(widthWrites(), 0);
    expect(
      harness.container.read(launcherPreviewProvider)[id],
      greaterThan(sampleBefore),
    );
    expect(
      tester.getSize(panel).width,
      panelBefore,
      reason: 'host moves only on commit',
    );
    await gesture.up();
    await tester.pumpAndSettle();
    final dragged = harness.settings.option(id);
    expect(dragged, isNot(before));
    expect(dragged, 1440);
    expect(widthWrites(), 1);
    expect(tester.getSize(panel).width, 1440);

    // Track click: nearest stop, one write, host follows.
    await tester.tapAt(left);
    await tester.pumpAndSettle();
    expect(harness.settings.option(id), 480);
    expect(widthWrites(), 2);
    expect(tester.getSize(panel).width, 480);

    // Keyboard: the focused slider steps once per arrow.
    await pressKey(tester, LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(harness.settings.option(id), 520);
    expect(widthWrites(), 3);
    expect(tester.getSize(panel).width, 520);

    // Cancel: a drag that returns to its origin writes nothing.
    await pressKey(tester, LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(harness.settings.option(id), 480);
    expect(widthWrites(), 4);
    final now = tester.getRect(target);
    final origin = Offset(now.left + 20, now.center.dy);
    final back = await tester.startGesture(origin);
    await back.moveTo(Offset(now.right - 20, now.center.dy));
    await tester.pump();
    expect(
      harness.container.read(launcherPreviewProvider)[id],
      greaterThan(sampleBefore),
    );
    await back.moveTo(origin);
    await tester.pump();
    await back.up();
    await tester.pumpAndSettle();
    expect(harness.settings.option(id), 480);
    expect(widthWrites(), 4, reason: 'returning to the origin writes nothing');
    expect(tester.getSize(panel).width, 480);
  });
}

/// Measure actual laid-out paragraph typography, not merely the flexible box.
void expectCompleteLines(
  WidgetTester tester,
  Finder label, {
  int? expectedLines,
  Rect? container,
}) {
  final paragraph = tester.renderObject<RenderParagraph>(label);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '…' : null,
    strutStyle: paragraph.strutStyle,
    textWidthBasis: paragraph.textWidthBasis,
    textHeightBehavior: paragraph.textHeightBehavior,
  )..layout(maxWidth: paragraph.size.width);
  final lines = painter.computeLineMetrics();
  if (expectedLines != null) expect(lines.length, expectedLines);
  expect(lines, isNotEmpty);
  expect(paragraph.size.height + .1, greaterThanOrEqualTo(painter.height));
  for (final line in lines) {
    final origin = paragraph.localToGlobal(Offset.zero);
    final bounds = container ?? tester.getRect(label).inflate(1);
    expect(
      origin.dy + line.baseline - line.ascent,
      greaterThanOrEqualTo(bounds.top - .1),
    );
    expect(
      origin.dy + line.baseline + line.descent,
      lessThanOrEqualTo(bounds.bottom + .1),
    );
  }
  painter.dispose();
}
