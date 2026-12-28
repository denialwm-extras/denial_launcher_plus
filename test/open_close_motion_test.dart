// The motion runs in Launcher+ only, on Denial 0.7.5's own host
// (see OfficialHost). The material stays on the host box, the content
// moves inside it clipped by the radius, and the outline is a still layer
// shown only when the opening ends. Rise is Launcher+'s stage again: a
// center box of the output up to 1400x1200, with the plugin's dim and the
// panel rising inside it. The close never outlasts the host's own close.
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:licorice_launcher_plus/src/launcher_plus.dart';
import 'package:licorice_launcher_plus/src/model/layout.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:licorice_launcher_plus/src/placement.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

const theme = ShellThemeData(
  transparencyMode: ShellTransparencyMode.off,
  cornerRadiusScale: 1.5,
);

/// Denial's own launcher placement before Launcher+ changes it.
const denialPlacement = ShellPopupPlacement(
  anchor: ShellPopupAnchor.bottomLeft,
  width: 560,
  height: 480,
  margin: 14,
);

const modes = {'grid': Size(920, 640), 'rofi': Size(640, 420)};

/// f0, 25 %, 50 %, 75 % of Launcher+'s 250 ms open, and the end.
const openFrames = <(String, Duration)>[
  ('f0', Duration.zero),
  ('p25', Duration(milliseconds: 62)),
  ('p50', Duration(milliseconds: 63)),
  ('p75', Duration(milliseconds: 62)),
  ('end', Duration(seconds: 2)),
];

typedef Pose = ({Offset offset, double scale, double angle, double alpha});

/// The pose of the `panel` (content) or `stage` (Rise panel) transforms.
Pose poseOf(WidgetTester tester, String name) {
  final translate = tester.widget<Transform>(keyed('$name-translate'));
  final scale = tester.widget<Transform>(keyed('$name-scale'));
  final rotate = tester.widget<Transform>(keyed('$name-rotate'));
  return (
    offset: Offset(
      translate.transform.storage[12],
      translate.transform.storage[13],
    ),
    scale: scale.transform.storage[0],
    angle: rotate.transform.storage[1],
    alpha: tester.widget<ShellFadeScale>(keyed('$name-fade')).opacity,
  );
}

bool atRest(Pose p) =>
    p.offset == Offset.zero && p.scale == 1 && p.angle == 0 && p.alpha == 1;

double outlineAlpha(WidgetTester tester) =>
    tester.widget<Opacity>(keyed('panel-outline-fade')).opacity;

Rect hostBox(WidgetTester tester) => tester.getRect(keyed('host-box'));

double dimAlpha(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find.descendant(
        of: find.byKey(LauncherPlusKeys.stageBackdrop),
        matching: find.byType(ColoredBox),
      ),
    )
    .color
    .a;

/// Hosts Launcher+ on the official host, lets the first fit write the
/// placement, and leaves it closed and settled.
Future<Harness> pumpHosted(
  WidgetTester tester, {
  required String mode,
  required String position,
  Size output = const Size(1920, 1080),
  String openStyle = 'auto',
  String closeStyle = 'auto',
  bool reduceMotion = false,
  double textScale = 1,
  double durationScale = 1,
  double dim = .25,
  ShellPopupPlacement initial = denialPlacement,
}) async {
  final h = await pumpLauncher(
    tester,
    host: true,
    output: output,
    theme: theme,
    textScale: textScale,
    durationScale: durationScale,
    systemReducedMotion: reduceMotion,
    sync: ShellSettingsSyncPhase.ready,
    initialPlacement: initial,
    options: {
      LauncherOptions.mode.id: mode,
      LauncherOptions.position.id: position,
      LauncherOptions.openStyle.id: openStyle,
      LauncherOptions.closeStyle.id: closeStyle,
      LauncherOptions.dim.id: dim,
    },
  );
  await tester.pumpAndSettle();
  await h.setVisible(tester, false);
  await tester.pumpAndSettle();
  return h;
}

/// Closes the open launcher and returns, in ms after the close started,
/// when [hidden] first held and when the host box finished closing.
Future<({int plugin, int host})> closeTimes(
  WidgetTester tester,
  Harness h,
  bool Function() hidden,
) async {
  await h.setVisible(tester, false);
  expect(outlineAlpha(tester), 0, reason: 'outline gone on the first frame');
  int? plugin;
  int? host;
  for (var ms = 0; ms <= 1500; ms += 2) {
    if (plugin == null && hidden()) plugin = ms;
    if (host == null && h.host!.value == 0) host = ms;
    if (plugin != null && host != null) break;
    await tester.pump(const Duration(milliseconds: 2));
  }
  return (plugin: plugin!, host: host!);
}

void main() {
  group('layers on the official host', () {
    const styles = ['fade', 'scale', 'slideUp', 'Glide', 'Pop', 'Twist'];
    for (final mode in modes.keys) {
      for (final position in ['center', 'bottomCenter']) {
        for (final textScale in [1.0, 2.0]) {
          for (final style in styles) {
            final label =
                '$mode $position $style ${(textScale * 100).round()}%';
            testWidgets('$label: material and outline still, outline only at '
                'the end, content moves by style', (tester) async {
              final h = await pumpHosted(
                tester,
                mode: mode,
                position: position,
                openStyle: style,
                textScale: textScale,
              );
              await h.setVisible(tester, true);
              final lines = <String>[];
              Rect? firstMaterial;
              for (final (name, step) in openFrames) {
                await tester.pump(step);
                final host = hostBox(tester);
                final material = tester.getRect(keyed('panel-material'));
                final outline = tester.getRect(keyed('panel-outline'));
                final clip = tester.getRect(keyed('panel-clip'));
                final p = poseOf(tester, 'panel');
                final alpha = outlineAlpha(tester);
                expect(material, host, reason: '$name material on host box');
                expect(outline, host, reason: '$name outline on host box');
                expect(clip, host, reason: '$name content clip');
                if (position == 'center') {
                  // The fading host box does not move: neither does the
                  // material, on any frame.
                  firstMaterial ??= material;
                  expect(material, firstMaterial, reason: name);
                }
                if (name == 'end') {
                  expect(alpha, 1, reason: 'outline shown at the end');
                  expect(atRest(p), isTrue, reason: 'content at rest');
                } else {
                  expect(alpha, 0, reason: '$name outline hidden');
                  expect(atRest(p), isFalse, reason: '$name content moves');
                  switch (style) {
                    case 'fade':
                      expect(p.offset, Offset.zero);
                      expect(p.scale, 1);
                      expect(p.alpha, lessThan(1));
                    case 'scale':
                      expect(p.scale, lessThan(1));
                      expect(p.alpha, lessThan(1));
                    case 'slideUp':
                      expect(p.offset.dx, 0);
                      expect(p.offset.dy, greaterThan(0));
                      expect(p.offset.dy, lessThanOrEqualTo(material.height));
                    case 'Glide':
                      expect(p.offset.dy, 0);
                      expect(p.offset.dx, greaterThan(0));
                      expect(p.offset.dx, lessThanOrEqualTo(material.width));
                    case 'Pop':
                      expect(p.scale, isNot(1));
                    case 'Twist':
                      expect(p.angle, isNot(0));
                  }
                }
                lines.add('$name host=$host alpha=$alpha $p');
              }
              expect(tester.takeException(), isNull);
              debugPrint('layers $label: $lines');
            });
          }
        }
      }
    }
  });

  group('close ends before the host box', () {
    for (final position in ['center', 'bottomCenter']) {
      for (final scale in [.5, 1.0, 2.0]) {
        for (final style in ['fade', 'slideUp']) {
          testWidgets('$position x$scale $style', (tester) async {
            final h = await pumpHosted(
              tester,
              mode: 'grid',
              position: position,
              closeStyle: style,
              durationScale: scale,
            );
            await h.setVisible(tester, true);
            await tester.pumpAndSettle();
            expect(outlineAlpha(tester), 1);
            final panel = tester.getRect(keyed('panel-material'));
            final times = await closeTimes(tester, h, () {
              final p = poseOf(tester, 'panel');
              return style == 'fade'
                  ? p.alpha == 0
                  : p.offset.dy >= panel.height - .01;
            });
            final hostBase = position == 'center' ? 150 : 320;
            final cap = (hostBase * scale).floor();
            final own = (200 * scale).round();
            expect(times.plugin, lessThanOrEqualTo(times.host));
            expect(
              times.plugin,
              lessThanOrEqualTo((own < cap ? own : cap) + 2),
              reason: 'Launcher+ close capped at the host time',
            );
            debugPrint(
              'close $position x$scale $style: plugin=${times.plugin} '
              'ms host=${times.host} ms cap=$cap own=$own',
            );
          });
        }
      }
    }
  });

  group('reduce motion', () {
    for (final mode in modes.keys) {
      testWidgets('$mode: outline and content at once', (tester) async {
        final h = await pumpHosted(
          tester,
          mode: mode,
          position: 'center',
          openStyle: 'slideUp',
          reduceMotion: true,
        );
        await h.setVisible(tester, true);
        expect(outlineAlpha(tester), 1);
        expect(atRest(poseOf(tester, 'panel')), isTrue);
        await h.setVisible(tester, false);
        expect(outlineAlpha(tester), 0);
        expect(h.host!.value, 0, reason: 'the host is instant too');
      });
    }
  });

  group('turning around midway does not jump', () {
    for (final style in ['fade', 'slideUp']) {
      double probe(WidgetTester tester) {
        final p = poseOf(tester, 'panel');
        return style == 'fade' ? p.alpha : p.offset.dy;
      }

      testWidgets('$style: reopening during the close', (tester) async {
        final h = await pumpHosted(
          tester,
          mode: 'grid',
          position: 'bottomCenter',
          openStyle: style,
          closeStyle: style,
        );
        await h.setVisible(tester, true);
        await tester.pumpAndSettle();
        await h.setVisible(tester, false);
        await tester.pump(const Duration(milliseconds: 80));
        final before = probe(tester);
        expect(atRest(poseOf(tester, 'panel')), isFalse);
        await h.setVisible(tester, true);
        final after = probe(tester);
        final tolerance = style == 'fade' ? .01 : 1.0;
        expect(after, closeTo(before, tolerance));
        expect(outlineAlpha(tester), 0);
        await tester.pump(const Duration(milliseconds: 16));
        final next = probe(tester);
        expect(
          style == 'fade' ? next > after : next < after,
          isTrue,
          reason: 'continues towards rest: $after -> $next',
        );
        await tester.pumpAndSettle();
        expect(atRest(poseOf(tester, 'panel')), isTrue);
        expect(outlineAlpha(tester), 1);
      });

      testWidgets('$style: closing during the opening', (tester) async {
        final h = await pumpHosted(
          tester,
          mode: 'rofi',
          position: 'center',
          openStyle: style,
          closeStyle: style,
        );
        await h.setVisible(tester, true);
        await tester.pump(const Duration(milliseconds: 100));
        final before = probe(tester);
        await h.setVisible(tester, false);
        final after = probe(tester);
        final tolerance = style == 'fade' ? .01 : 1.0;
        expect(after, closeTo(before, tolerance));
        await tester.pump(const Duration(milliseconds: 16));
        final next = probe(tester);
        expect(
          style == 'fade' ? next < after : next > after,
          isTrue,
          reason: 'continues towards hidden: $after -> $next',
        );
      });
    }
  });

  group('Rise stage', () {
    const outputs = [Size(1920, 1080), Size(1400, 1200), Size(1280, 800)];
    for (final output in outputs) {
      for (final mode in modes.keys) {
        for (final textScale in [1.0, 2.0]) {
          final label =
              '${output.width.toInt()}x${output.height.toInt()} $mode '
              '${(textScale * 100).round()}%';
          testWidgets('$label: dim on the stage, the panel rises inside, '
              'outline only at the end', (tester) async {
            final h = await pumpHosted(
              tester,
              mode: mode,
              position: 'rise',
              output: output,
              textScale: textScale,
            );
            final placement = h.container
                .read(shellSettingsProvider)
                .overlays
                .placementFor(ShellOverlaySurface.launcher);
            expect(
              placement,
              const ShellPopupPlacement(
                anchor: ShellPopupAnchor.center,
                width: stageMaxWidth,
                height: stageMaxHeight,
                margin: 0,
              ),
            );
            await h.setVisible(tester, true);
            final stage = Size(
              output.width < stageMaxWidth ? output.width : stageMaxWidth,
              output.height < stageMaxHeight ? output.height : stageMaxHeight,
            );
            final panel = stagePanelSize(stage, modes[mode]!);
            final lines = <String>[];
            final tops = <double>[];
            final dims = <double>[];
            for (final (name, step) in openFrames) {
              await tester.pump(step);
              final host = hostBox(tester);
              expect(host.size, stage, reason: '$name stage = host box');
              expect(host.center, Offset(output.width, output.height) / 2);
              expect(
                tester.getRect(find.byKey(LauncherPlusKeys.stageBackdrop)),
                host,
                reason: '$name dim covers the stage',
              );
              final material = tester.getRect(keyed('panel-material'));
              final outline = tester.getRect(keyed('panel-outline'));
              final rest = Rect.fromCenter(
                center: host.center,
                width: panel.width,
                height: panel.height,
              );
              expect(material.size, panel, reason: name);
              expect(outline, rest, reason: '$name outline never moves');
              expect(atRest(poseOf(tester, 'panel')), isTrue);
              tops.add(material.top);
              dims.add(dimAlpha(tester));
              if (name == 'end') {
                expect(material, rest);
                expect(outlineAlpha(tester), 1);
              } else {
                expect(outlineAlpha(tester), 0, reason: name);
              }
              lines.add(
                '$name material.top=${material.top.toStringAsFixed(1)} '
                'dim=${dims.last.toStringAsFixed(3)}',
              );
            }
            // Starts with its top on the stage's bottom edge and rises.
            expect(tops.first, closeTo(hostBox(tester).bottom, .01));
            for (var i = 1; i < tops.length; i++) {
              expect(tops[i], lessThan(tops[i - 1]));
              expect(dims[i], greaterThan(dims[i - 1]));
            }
            expect(dims.first, 0);
            expect(dims.last, closeTo(.25, .002));
            expect(tester.takeException(), isNull);
            debugPrint('rise $label: $lines');
          });
        }

        testWidgets('${output.width.toInt()}x${output.height.toInt()} $mode: '
            'a click on the dim closes once, a click on the panel does not', (
          tester,
        ) async {
          final h = await pumpHosted(
            tester,
            mode: mode,
            position: 'rise',
            output: output,
          );
          await h.setVisible(tester, true);
          await tester.pumpAndSettle();
          final material = tester.getRect(keyed('panel-material'));
          await tester.tapAt(material.bottomRight + const Offset(-8, -8));
          await tester.pump();
          expect(h.dismissed, 0);
          await tester.tapAt(hostBox(tester).topLeft + const Offset(6, 6));
          await tester.pump();
          expect(h.dismissed, 1);
        });
      }
    }

    testWidgets('the close ends before the host fades the stage', (
      tester,
    ) async {
      final h = await pumpHosted(tester, mode: 'grid', position: 'rise');
      await h.setVisible(tester, true);
      await tester.pumpAndSettle();
      final stage = hostBox(tester);
      final times = await closeTimes(
        tester,
        h,
        () => tester.getRect(keyed('panel-material')).top >= stage.bottom - .01,
      );
      expect(times.plugin, lessThanOrEqualTo(times.host));
      expect(times.plugin, lessThanOrEqualTo(152));
      debugPrint('rise close: $times');
    });

    for (final initial in [
      denialPlacement,
      denialPlacement.copyWith(anchor: ShellPopupAnchor.topCenter),
    ]) {
      testWidgets('leaving Rise brings back ${initial.anchor.name}', (
        tester,
      ) async {
        await pumpHosted(
          tester,
          mode: 'grid',
          position: 'rise',
          initial: initial,
        );
        final h = launcherState(tester);
        applyLayoutChange(h.ref, {LauncherOptions.position.id: 'follow'});
        expect(h.ref.read(shellSettingsProvider).overlays.launcher, initial);
        applyLayoutChange(h.ref, {LauncherOptions.position.id: 'rise'});
        applyLayoutChange(h.ref, {LauncherOptions.position.id: 'center'});
        expect(
          h.ref.read(shellSettingsProvider).overlays.launcher,
          ShellPopupPlacement(
            anchor: ShellPopupAnchor.center,
            width: 920,
            height: 640,
            margin: initial.margin,
          ),
        );
        await tester.pump();
        expect(find.byKey(LauncherPlusKeys.stageBackdrop), findsNothing);
      });
    }
  });

  group('saved values', () {
    test('an older original placement with entry side and dim reads '
        'without loss and is written back without them', () {
      final spec = decodeOriginal(
        '{"anchor":"bottomLeft","width":560,"height":480,"margin":14,'
        '"hoverTriggerEnabled":true,"entryFrom":"bottom","scrim":0.3}',
      )!;
      expect(
        spec,
        const PlacementSpec(
          anchor: 'bottomLeft',
          width: 560,
          height: 480,
          margin: 14,
        ),
      );
      expect(spec.encode(), isNot(contains('entryFrom')));
      expect(spec.encode(), isNot(contains('scrim')));
      expect(placementOf(spec), denialPlacement);
    });
  });
}
