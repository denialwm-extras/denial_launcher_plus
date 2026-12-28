import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/plugin_settings.dart';
import 'package:licorice_launcher_plus/src/launcher_plus.dart';
import 'package:licorice_launcher_plus/src/options.dart';

import 'support/preset_maps.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'icons_and_sizes_test.dart' show expectCompleteLines;
import 'support/harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));
Future<void> config(WidgetTester tester, [String tab = 'layout']) async {
  await pressKey(tester, LogicalKeyboardKey.comma, control: true);
  await tester.pumpAndSettle();
  await selectConfigSection(tester, tab);
  await tester.pumpAndSettle();
}

Future<void> reach(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    // Real SDK font, loaded without copying or changing the SDK's assets.
    final loader = FontLoader('TestFont')
      ..addFont(
        rootBundle.load(
          'packages/denial_flutter_sdk/assets/fonts/roboto_flex/RobotoFlex.ttf',
        ),
      );
    await loader.load();
  });

  test('safe defaults and function-specific domains', () {
    expect(LauncherOptions.iconAnimation.initial, 'None');
    expect(LauncherOptions.animateIcons.initial, false);
    expect(LauncherOptions.stagger.initial, false);
    expect(iconStyles, isNot(contains('Shuffle')));
    for (final options in [
      LauncherOptions.layoutSection,
      LauncherOptions.lookSection,
      LauncherOptions.motionSection,
    ]) {
      for (final option in options.whereType<SliderOption>()) {
        final values = sliderValues(option);
        expect(values.first, option.min);
        expect(values.last, option.max);
        expect(values.toSet().length, values.length);
        for (final value in values) {
          expect(value.isFinite, true);
        }
        for (final forbidden in ['Super small', 'Very large', 'Hyper']) {
          expect(
            sliderMajorLabels(option).values.join(' '),
            isNot(contains(forbidden)),
          );
        }
      }
    }
    expect(sliderValueLabel(LauncherOptions.speed, 1), contains('Normal'));
    expect(sliderValueLabel(LauncherOptions.opacity, .40), contains('Clear'));
    expect(LauncherOptions.opacity.min, .40);
    expect(sliderValues(LauncherOptions.opacity), contains(.85));
    expect(sliderValueLabel(LauncherOptions.blur, 1), contains('Strong'));
  });

  for (final saved in ['Shake', 'Shuffle', 'Grow', 'None']) {
    testWidgets('migration $saved is ready-only and one-time', (tester) async {
      final h = await pumpLauncher(
        tester,
        options: {LauncherOptions.iconAnimation.id: saved},
      );
      expect(h.settings.option(LauncherOptions.motionMigration.id), null);
      h.markReady();
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.motionMigration.id), 1);
      expect(
        h.settings.option(LauncherOptions.iconAnimation.id),
        ['Shake', 'Shuffle'].contains(saved) ? 'None' : saved,
      );
      final writes = h.settings.writes.length;
      await h.setVisible(tester, false);
      await tester.pumpAndSettle();
      await h.setVisible(tester, true);
      await tester.pumpAndSettle();
      expect(h.settings.writes.length, writes);
      h.settings.setPluginOption(LauncherOptions.iconAnimation.id, 'Shake');
      await h.setVisible(tester, false);
      await tester.pumpAndSettle();
      await h.setVisible(tester, true);
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.iconAnimation.id), 'Shake');
    });
  }

  // The entrance frame matrix moved to panel_layers_test.dart: the host box and
  // the panel now share one transform, measured frame by frame there.

  testWidgets(
    'slider drag changes live sample, commits actual host bounds exactly once',
    (tester) async {
      final h = await pumpLauncher(tester, followPlacement: true);
      await config(tester);
      final slider = keyed('preset-grid Width');
      await reach(tester, slider);
      final beforeSample = LauncherOptions.gridWidth.initial;
      final beforePanel = tester.getSize(keyed('panel-material'));
      final writes = h.settings.writes.length;
      final placements = h.settings.placements.length;
      final rect = tester.getRect(slider);
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.right - 20, rect.center.dy));
      await tester.pump();
      expect(h.settings.writes.length, writes);
      expect(h.settings.placements.length, placements);
      expect(
        h.container.read(launcherPreviewProvider)[LauncherOptions.gridWidth.id],
        greaterThan(beforeSample),
      );
      expect(tester.getSize(keyed('panel-material')), beforePanel);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 1440);
      expect(h.settings.placements.length, placements + 1);
      expect(
        h.settings.writes.where((w) => w.$1 == LauncherOptions.gridWidth.id),
        hasLength(1),
      );
      expect(tester.getSize(keyed('panel-material')).width, 1440);
      await pressKey(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await config(tester);
      await reach(tester, slider);
      expect(h.settings.option(LauncherOptions.gridWidth.id), 1440);
      expect(h.container.read(launcherPreviewProvider), isEmpty);
    },
  );

  testWidgets(
    'slider track click, arrows Home End PageDown, cancel and scroll',
    (tester) async {
      final h = await pumpLauncher(tester);
      await config(tester);
      final slider = keyed('preset-grid Width');
      await reach(tester, slider);
      final rect = tester.getRect(slider);
      await tester.tapAt(Offset(rect.left + 20, rect.center.dy));
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 480);
      await pressKey(tester, LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 1440);
      await pressKey(tester, LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 1240);
      await pressKey(tester, LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 1200);
      await pressKey(tester, LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(h.settings.option(LauncherOptions.gridWidth.id), 480);
      final writes = h.settings.writes.length;
      final before = tester.getSize(keyed('panel-material'));
      final gesture = await tester.startGesture(
        Offset(rect.left + 20, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.right - 20, rect.center.dy));
      await tester.pump();
      expect(h.container.read(launcherPreviewProvider), isNotEmpty);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(h.container.read(launcherPreviewProvider), isEmpty);
      expect(h.settings.writes.length, writes);
      expect(tester.getSize(keyed('panel-material')), before);
      final scrollView = find.byKey(const PageStorageKey('config-0'));
      final scrollable = find
          .descendant(of: scrollView, matching: find.byType(Scrollable))
          .first;
      final state = tester.state<ScrollableState>(scrollable);
      state.position.jumpTo(0);
      await tester.pumpAndSettle();
      final rectBody = tester.getRect(scrollView);
      await tester.dragFrom(
        Offset(rectBody.right - 8, rectBody.center.dy),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      expect(state.position.pixels, greaterThan(0));
    },
  );

  for (final theme in [ShellColorScheme.light, ShellColorScheme.dark]) {
    testWidgets(
      'contrast ${theme.brightness.name}, black accent, Clear stays readable',
      (tester) async {
        await pumpLauncher(
          tester,
          theme: ShellThemeData(
            colors: theme,
            accent: const Color(0xff000000),
            transparencyMode: ShellTransparencyMode.off,
          ),
          options: {
            LauncherOptions.theme.id: theme.brightness.name,
            // Legacy value below Clear: read as 0.40, never rewritten.
            LauncherOptions.opacity.id: 0.1,
            LauncherOptions.accent.id: 'custom',
            LauncherOptions.accentHex.id: '#000000',
          },
        );
        // The body adds no opaque layer: the material alone carries opacity.
        expect(tester.widget<ColoredBox>(keyed('content-backing')).color.a, 0);
        final material =
            (tester.widget<DecoratedBox>(keyed('panel-material')).decoration
                    as BoxDecoration)
                .color!;
        expect(material.a, lessThan(1), reason: 'Clear is translucent');
        final colors = ShellTheme.of(tester.element(keyed('panel-material')))
            .colors;
        final icons = find
            .byType(Icon)
            .evaluate()
            .where((e) => (e.widget as Icon).size == 18)
            .toList();
        expect(icons, isNotEmpty);
        for (final wallpaper in const [Color(0xff000000), Color(0xffffffff)]) {
          final fill = Color.alphaBlend(material, wallpaper);
          expect(
            contrastRatio(colors.textPrimary, fill),
            greaterThanOrEqualTo(4.5),
          );
          for (final e in icons) {
            final icon = e.widget as Icon;
            // Never the Material default: every icon carries a theme token.
            final foreground = icon.color ?? IconTheme.of(e).color!;
            expect(contrastRatio(foreground, fill), greaterThanOrEqualTo(3));
          }
        }
        await config(tester, 'motion');
        final accent = controlAccent(tester.element(keyed('preset-Speed')));
        expect(
          contrastRatio(accent, theme.surfaceContainer.withValues(alpha: 1)),
          greaterThanOrEqualTo(3),
        );
        for (final wallpaper in [
          theme.background,
          theme.textPrimary,
          theme.surfaceContainerHigh,
        ]) {
          final fill = Color.alphaBlend(
            theme.surfaceContainer.withValues(alpha: .96),
            wallpaper,
          );
          expect(
            contrastRatio(theme.textPrimary, fill),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('opacity Clear, Balanced and Solid change the material alpha', (
    tester,
  ) async {
    double alphaAt(WidgetTester tester) =>
        (tester.widget<DecoratedBox>(keyed('panel-material')).decoration
                as BoxDecoration)
            .color!
            .a;
    final h = await pumpLauncher(
      tester,
      options: {
        LauncherOptions.theme.id: 'dark',
        LauncherOptions.opacity.id: 0.40,
      },
    );
    final clear = alphaAt(tester);
    h.settings.setPluginOption(LauncherOptions.opacity.id, 0.85);
    await tester.pumpAndSettle();
    final balanced = alphaAt(tester);
    h.settings.setPluginOption(LauncherOptions.opacity.id, 1.0);
    await tester.pumpAndSettle();
    final solid = alphaAt(tester);
    expect(clear, lessThan(balanced));
    expect(balanced, lessThan(solid));
    expect(solid, 1);
    debugPrint('opacity alpha clear=$clear balanced=$balanced solid=1');

    // Follow keeps Denial's own alpha: the slider would do nothing, so the
    // Look tab hides it.
    h.settings.setPluginOption(LauncherOptions.theme.id, 'follow');
    await tester.pumpAndSettle();
    await config(tester, 'look');
    expect(keyed('preset-Panel opacity'), findsNothing);
  });

  for (final panel in [const Size(640, 420), const Size(920, 640)]) {
    for (var i = 0; i < 8; i++) {
      testWidgets(
        'Rofi $panel legacy/new extreme $i real font lines and final row',
        (tester) async {
          final max = i == 7;
          final icon = i < 6
              ? presetMaps['iconSize']![i]
              : max
              ? 80.0
              : 24.0;
          final text = i < 6
              ? presetMaps['textSize']![i]
              : max
              ? 20.0
              : 12.0;
          final h = await pumpLauncher(
            tester,
            panel: panel,
            textScale: 2,
            theme: const ShellThemeData(
              fontFamily: 'TestFont',
              transparencyMode: ShellTransparencyMode.off,
            ),
            apps: manyApps(60),
            options: {
              LauncherOptions.mode.id: 'rofi',
              LauncherOptions.iconSize.id: icon,
              LauncherOptions.textSize.id: text,
              LauncherOptions.rofiRows.id: max ? 15 : 4,
              LauncherOptions.favorites.id: '["app0.desktop"]',
            },
          );
          await tester.pumpAndSettle();
          final material = tester.getRect(keyed('panel-material'));
          expect(material.center, const Offset(800, 600));
          final list = find.byType(ListView);
          final viewport = tester.getRect(list);
          for (final e
              in find
                  .byWidgetPredicate(
                    (w) => w.runtimeType.toString() == '_RofiRow',
                  )
                  .evaluate()) {
            final row = find.byWidget(e.widget);
            final rect = tester.getRect(row);
            expect(rect.left, greaterThanOrEqualTo(material.left));
            expect(rect.right, lessThanOrEqualTo(material.right));
            for (final label
                in find
                    .descendant(of: row, matching: find.byType(Text))
                    .evaluate()) {
              expectCompleteLines(
                tester,
                find.byWidget(label.widget),
                container: rect,
              );
            }
          }
          final last = find.byKey(LauncherPlusKeys.item('app59.desktop'));
          await tester.scrollUntilVisible(
            last,
            200,
            scrollable: find.descendant(
              of: list,
              matching: find.byType(Scrollable),
            ),
          );
          await tester.ensureVisible(last);
          await tester.pumpAndSettle();
          final lastRect = tester.getRect(last);
          expect(lastRect.top, greaterThanOrEqualTo(viewport.top - .1));
          expect(lastRect.bottom, lessThanOrEqualTo(viewport.bottom + .1));
          for (final label
              in find
                  .descendant(of: last, matching: find.byType(Text))
                  .evaluate()) {
            expectCompleteLines(
              tester,
              find.byWidget(label.widget),
              container: viewport,
            );
          }
          expect(tester.takeException(), isNull);
          expect(h.launched, isEmpty);
        },
      );
    }
  }

  testWidgets(
    'Rofi selection hover favorites and right click retain stable targets',
    (tester) async {
      final h = await pumpLauncher(
        tester,
        panel: const Size(640, 420),
        options: {LauncherOptions.mode.id: 'rofi'},
      );
      final first = find.byKey(LauncherPlusKeys.item('files.desktop'));
      final before = tester.getRect(first);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(first));
      await tester.pumpAndSettle();
      expect(tester.getRect(first), before);
      await pressKey(tester, LogicalKeyboardKey.keyD, control: true);
      await tester.pumpAndSettle();
      expect(
        h.settings.option(LauncherOptions.favorites.id),
        '["files.desktop"]',
      );
      await tester.tap(first, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(find.byKey(LauncherPlusKeys.itemMenu), findsOneWidget);
      await pressKey(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(launcherState(tester).selectedId, isNot('files.desktop'));
      expect(h.launched, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
