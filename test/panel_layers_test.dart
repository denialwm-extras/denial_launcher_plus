// The material stays on the host box, the
// outline is its own still layer shown only when the opening ends, and the
// content moves inside the clipped material; tiles never travel on scroll
// or search; Follow keeps Denial's color.
import 'dart:io';

import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:licorice_launcher_plus/src/launcher_plus.dart';
import 'package:licorice_launcher_plus/src/model/motion.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

/// A rounded, translucent Denial theme, so the host clip has a real radius.
final theme = const ShellThemeData(
  transparencyMode: ShellTransparencyMode.off,
  cornerRadiusScale: 1.5,
);

/// The frames we measure in a 250 ms open at 1x: start, first visible frame,
/// 25 %, middle, 75 % and end. Each step is pumped after the previous one,
/// so the times add up to 0, 16, 62, 125, 188 ms and settled.
const frames = <(String, Duration)>[
  ('f0', Duration.zero),
  ('f1', Duration(milliseconds: 16)),
  ('p25', Duration(milliseconds: 46)),
  ('mid', Duration(milliseconds: 63)),
  ('p75', Duration(milliseconds: 63)),
  ('end', Duration(seconds: 2)),
];

/// The panel's pose at the current frame, read from the widgets.
({Offset offset, double scale, double angle, double alpha}) pose(
  WidgetTester tester,
) {
  final translate = tester.widget<Transform>(keyed('panel-translate'));
  final scale = tester.widget<Transform>(keyed('panel-scale'));
  final rotate = tester.widget<Transform>(keyed('panel-rotate'));
  return (
    offset: Offset(
      translate.transform.storage[12],
      translate.transform.storage[13],
    ),
    scale: scale.transform.storage[0],
    angle: rotate.transform.storage[1],
    alpha: tester.widget<ShellFadeScale>(keyed('panel-fade')).opacity,
  );
}

Rect hostRect(WidgetTester tester) => tester.getRect(
  find
      .descendant(of: keyed('host-box'), matching: find.byType(ClipRRect))
      .first,
);

double hostRadius(WidgetTester tester) => tester
    .widget<ClipRRect>(
      find
          .descendant(of: keyed('host-box'), matching: find.byType(ClipRRect))
          .first,
    )
    .borderRadius
    .resolve(TextDirection.ltr)
    .topLeft
    .x;

bool atRest(({Offset offset, double scale, double angle, double alpha}) p) =>
    p.offset == Offset.zero && p.scale == 1 && p.angle == 0 && p.alpha == 1;

double outlineAlpha(WidgetTester tester) =>
    tester.widget<Opacity>(keyed('panel-outline-fade')).opacity;

double materialRadius(WidgetTester tester) =>
    ((tester.widget<DecoratedBox>(keyed('panel-material')).decoration
                    as BoxDecoration)
                .borderRadius!
            as BorderRadius)
        .topLeft
        .x;

/// Every Transform under the panel content that moves, turns or resizes
/// something. A scale of exactly 0 is a hidden badge (the favorite star on a
/// tile that is not a favorite), not motion, so only it is allowed besides
/// the identity.
List<List<double>> movedTransforms(WidgetTester tester) => [
  for (final t in tester.widgetList<Transform>(
    find.descendant(
      of: find.byKey(LauncherPlusKeys.content),
      matching: find.byType(Transform),
    ),
  ))
    if (!t.transform.isIdentity() && !_hiddenBadge(t.transform))
      t.transform.storage.toList(),
];

bool _hiddenBadge(Matrix4 m) {
  final s = m.storage;
  return s[0] == 0 &&
      s[5] == 0 &&
      s[1] == 0 &&
      s[4] == 0 &&
      s[12] == 0 &&
      s[13] == 0;
}

/// Tiles showing the hover wash (text color at 8%, no selection ring).
int hoveredTiles(WidgetTester tester) => tester
    .widgetList<AnimatedContainer>(
      find.descendant(
        of: find.byKey(LauncherPlusKeys.content),
        matching: find.byType(AnimatedContainer),
      ),
    )
    .where((c) {
      final d = c.decoration;
      return d is BoxDecoration &&
          d.color != null &&
          (d.color!.a - .08).abs() < .001 &&
          (d.border as Border?)?.top.color.a == 0;
    })
    .length;

/// Lift targets in use: a raised offset or a scale above 1.
int liftedIcons(WidgetTester tester) {
  final content = find.byKey(LauncherPlusKeys.content);
  final slides = tester
      .widgetList<AnimatedSlide>(
        find.descendant(of: content, matching: find.byType(AnimatedSlide)),
      )
      .where((w) => w.offset != Offset.zero);
  final scales = tester
      .widgetList<AnimatedScale>(
        find.descendant(of: content, matching: find.byType(AnimatedScale)),
      )
      .where((w) => w.scale > 1);
  return slides.length + scales.length;
}

/// Icons of the grid whose open effect is moving (a rotation, for Shake).
Set<String> shakingIcons(WidgetTester tester) => {
  for (final element
      in find
          .byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_AnimatedAppIcon',
          )
          .evaluate())
    if (find
        .descendant(
          of: find.byWidget(element.widget),
          matching: find.byType(Transform),
        )
        .evaluate()
        .any(
          (e) => (e.widget as Transform).transform.storage[1].abs() > 0.00001,
        ))
      (element.widget as dynamic).id as String,
};

void main() {
  final positions = ['layout', 'center', 'topCenter', 'bottomCenter'];
  for (final mode in ['grid', 'rofi']) {
    for (final position in positions) {
      for (final style in OpenStyle.values) {
        testWidgets(
          'boxed $mode $position ${style.value}: material and outline stay '
          'on the host box, the outline shows only at the end and the '
          'content moves inside, at frames 0, 1, 25%, mid, 75% and end',
          (tester) async {
            final panel = mode == 'grid'
                ? const Size(920, 640)
                : const Size(640, 420);
            await pumpLauncher(
              tester,
              systemReducedMotion: false,
              hostBox: true,
              theme: theme,
              panel: panel,
              options: {
                LauncherOptions.mode.id: mode,
                LauncherOptions.position.id: position,
                LauncherOptions.openStyle.id: style.value,
              },
            );
            final host = hostRect(tester);
            final lines = <String>[];
            final animated = style != OpenStyle.none;
            for (final (name, step) in frames) {
              await tester.pump(step);
              final p = pose(tester);
              final material = tester.getRect(keyed('panel-material'));
              final outline = tester.getRect(keyed('panel-outline'));
              final clip = tester.getRect(keyed('panel-clip'));
              final alpha = outlineAlpha(tester);
              // Same place, same size, same corners as the host box.
              expect(material, host, reason: '$name material vs host');
              expect(outline, host, reason: '$name outline vs host');
              expect(clip, host, reason: '$name content clip vs host');
              if (name == 'end' || !animated) {
                expect(atRest(p), isTrue, reason: '$name content at rest');
                expect(alpha, 1, reason: '$name outline shown');
              } else {
                expect(atRest(p), isFalse, reason: '$name content moves');
                expect(alpha, 0, reason: '$name outline hidden');
                // Travel never leaves more than the panel's own size.
                expect(p.offset.dx.abs(), lessThanOrEqualTo(host.width));
                expect(p.offset.dy.abs(), lessThanOrEqualTo(host.height));
              }
              lines.add(
                '$name host=${host.topLeft}/${host.size} '
                'material=${material.topLeft} outline=${outline.topLeft} '
                'outlineAlpha=$alpha $p',
              );
            }
            expect(materialRadius(tester), theme.panelRadius);
            expect(hostRadius(tester), theme.panelRadius);
            debugPrint('boxed $mode $position ${style.value}: $lines');
          },
        );
      }
    }
  }

  // Rise: see open_close_motion_test.dart.

  // Bottom anchor: Denial slides the whole host box up from below the
  // output; the material and the outline ride on it by exactly the same
  // amount, the outline hidden until the end, and the content settles
  // inside the material.
  // Frames of the 300 ms host slide: 0, 16 ms, 25 %, middle, 75 %, end.
  const slideFrames = <(String, Duration)>[
    ('f0', Duration.zero),
    ('f1', Duration(milliseconds: 16)),
    ('p25', Duration(milliseconds: 59)),
    ('mid', Duration(milliseconds: 75)),
    ('p75', Duration(milliseconds: 75)),
    ('end', Duration(seconds: 2)),
  ];
  for (final mode in ['grid', 'rofi']) {
    testWidgets('bottom slide $mode: material and outline ride on the host '
        'box from the bottom edge to the destination', (tester) async {
      final panel = mode == 'grid'
          ? const Size(920, 640)
          : const Size(640, 420);
      await pumpLauncher(
        tester,
        systemReducedMotion: false,
        hostBox: true,
        hostSlideUp: true,
        theme: theme,
        panel: panel,
        options: {
          LauncherOptions.mode.id: mode,
          LauncherOptions.position.id: 'bottomCenter',
        },
      );
      final screen = tester.view.physicalSize;
      final lines = <String>[];
      final tops = <double>[];
      Offset? inset;
      for (final (name, step) in slideFrames) {
        await tester.pump(step);
        // The visible border is the host clip, read where it is painted.
        final border = tester.getRect(
          find
              .descendant(
                of: keyed('host-box'),
                matching: find.byType(ClipRRect),
              )
              .first,
        );
        final material = tester.getRect(keyed('panel-material'));
        final content = tester.getRect(find.byKey(LauncherPlusKeys.content));
        inset ??= material.topLeft - border.topLeft;
        final delta = (material.topLeft - border.topLeft) - inset;
        final contentDelta = content.topLeft - material.topLeft;
        final outline = tester.getRect(keyed('panel-outline'));
        expect(delta, Offset.zero, reason: '$name material vs border');
        expect(outline, border, reason: '$name outline vs border');
        expect(material.size, border.size, reason: name);
        expect(
          outlineAlpha(tester),
          name == 'end' ? 1 : 0,
          reason: '$name outline only at the end',
        );
        if (name == 'end') {
          expect(atRest(pose(tester)), isTrue);
          expect(content, material, reason: 'content back in place');
        }
        expect(border.center.dx, closeTo(screen.width / 2, .01));
        tops.add(border.top);
        lines.add(
          '$name border.top=${border.top.toStringAsFixed(1)} '
          'material.top=${material.top.toStringAsFixed(1)} '
          'content.top=${content.top.toStringAsFixed(1)} '
          'centerX=${border.center.dx} '
          'material-delta=${delta.distance.toStringAsFixed(1)}px '
          'content-delta=${contentDelta.distance.toStringAsFixed(1)}px',
        );
      }
      // Starts below the output (top edge on the bottom edge) and ends at the
      // bottom-center destination, moving up on every frame.
      expect(tops.first, closeTo(screen.height, .01));
      expect(tops.last, closeTo(screen.height - 14 - panel.height, .01));
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], lessThanOrEqualTo(tops[i - 1]));
      }
      debugPrint('bottom-slide $mode: $lines');
    });
  }

  testWidgets('scrolling the grid never moves a tile by a transform', (
    tester,
  ) async {
    await pumpLauncher(
      tester,
      systemReducedMotion: false,
      panel: const Size(640, 420),
      apps: manyApps(80),
      options: {
        LauncherOptions.paging.id: 'scroll',
        LauncherOptions.showRecent.id: false,
      },
    );
    await tester.pumpAndSettle();
    expect(movedTransforms(tester), isEmpty);
    final scroll = find
        .descendant(
          of: find.byKey(LauncherPlusKeys.content),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final delta in [-300.0, -600.0, 400.0, -900.0]) {
      await tester.drag(scroll, Offset(0, delta));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(movedTransforms(tester), isEmpty, reason: 'scroll $delta f$i');
      }
    }
  });

  for (final mode in ['grid', 'rofi']) {
    testWidgets('$mode: hover stays still while scrolling, back 150 ms later', (
      tester,
    ) async {
      await pumpLauncher(
        tester,
        systemReducedMotion: false,
        panel: const Size(640, 420),
        apps: manyApps(80),
        options: {
          LauncherOptions.paging.id: 'scroll',
          LauncherOptions.showRecent.id: false,
          LauncherOptions.hover.id: 'lift',
          LauncherOptions.mode.id: mode,
        },
      );
      await tester.pumpAndSettle();
      final tile = tester.getCenter(
        find.byKey(
          LauncherPlusKeys.item(
            mode == 'grid' ? 'all:app5.desktop' : 'app5.desktop',
          ),
        ),
      );
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(tile));
      await tester.pumpAndSettle();
      expect(hoveredTiles(tester), 1, reason: 'hover before the scroll');
      // Rofi rows never lift; grid tiles do.
      expect(liftedIcons(tester), mode == 'grid' ? greaterThan(0) : 0);

      // Rows pass under a still pointer: the wheel scrolls, nothing reacts.
      for (var i = 0; i < 8; i++) {
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 60)));
        for (var f = 0; f < 3; f++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(launcherState(tester).scrolling, isTrue);
          expect(hoveredTiles(tester), 0, reason: 'wheel $i f$f');
          expect(liftedIcons(tester), 0, reason: 'wheel $i f$f');
          expect(movedTransforms(tester), isEmpty, reason: 'wheel $i f$f');
        }
      }
      // 48 ms after the last event, then up to 144 ms: still paused.
      await tester.pump(const Duration(milliseconds: 96));
      expect(launcherState(tester).scrolling, isTrue);
      expect(hoveredTiles(tester), 0);
      // Past 150 ms: the tile now under the pointer shows its hover again.
      await tester.pump(const Duration(milliseconds: 10));
      expect(launcherState(tester).scrolling, isFalse);
      await tester.pumpAndSettle();
      expect(hoveredTiles(tester), 1, reason: 'hover after the scroll');
      // Rofi rows never lift; grid tiles do.
      expect(liftedIcons(tester), mode == 'grid' ? greaterThan(0) : 0);
    });
  }

  testWidgets('the icon open effect plays only for icons of the first frame', (
    tester,
  ) async {
    await pumpLauncher(
      tester,
      systemReducedMotion: false,
      panel: const Size(640, 420),
      apps: manyApps(80),
      options: {
        LauncherOptions.paging.id: 'scroll',
        LauncherOptions.showRecent.id: false,
        LauncherOptions.openStyle.id: 'none',
        LauncherOptions.iconAnimation.id: 'Shake',
        LauncherOptions.animateIcons.id: true,
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final first = shakingIcons(tester);
    expect(first, isNotEmpty);
    // Scroll while the open still runs: rows built now appear static.
    final scroll = find
        .descendant(
          of: find.byKey(LauncherPlusKeys.content),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(scroll, const Offset(0, -900));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final late = shakingIcons(tester).difference(first);
      expect(late, isEmpty, reason: 'f$i');
    }
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('search swaps results in place, without a translate', (
    tester,
  ) async {
    await pumpLauncher(tester, systemReducedMotion: false, apps: manyApps(40));
    await tester.pumpAndSettle();
    for (final query in ['1', '12', '', '3']) {
      await tester.enterText(find.byKey(LauncherPlusKeys.searchField), query);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(movedTransforms(tester), isEmpty, reason: '"$query" f$i');
      }
    }
  });

  test('Shuffle is gone: only the one-time migration still reads it', () {
    expect(OpenStyle.values.map((s) => s.value), isNot(contains('Shuffle')));
    final hits = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('Shuffle')) hits.add('${file.path}:${i + 1}');
      }
    }
    expect(hits, hasLength(1));
    expect(hits.single, startsWith('lib/src/options.dart'));
    expect(File('lib/src/reflow.dart').existsSync(), isFalse);
  });

  test('the corner radius slider is gone: Denial decides the radius', () {
    expect(
      LauncherOptions.lookSection.map((o) => o.id),
      isNot(contains('$optionPrefix.radius')),
    );
  });

  for (final opacity in [.3, .55, .8]) {
    testWidgets('Follow keeps Denial color and opacity $opacity, no floor', (
      tester,
    ) async {
      final rice = ShellThemeData(
        transparencyMode: ShellTransparencyMode.blur,
        panelOpacity: opacity,
      );
      await pumpLauncher(
        tester,
        theme: rice,
        options: {LauncherOptions.theme.id: 'follow'},
      );
      await tester.pumpAndSettle();
      final color =
          (tester.widget<DecoratedBox>(keyed('panel-material')).decoration
                  as BoxDecoration)
              .color!;
      expect(color, rice.panelColor(rice.colors.panelBackground));
    });
  }
}
