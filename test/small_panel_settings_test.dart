import 'package:licorice_launcher_plus/src/options.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder k(String s) => find.byKey(ValueKey(s));

void main() {
  for (final mode in ['grid', 'rofi']) {
    for (final panel in [const Size(1200, 220), const Size(400, 240)]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('all sections mouse + keyboard $mode $panel $scale', (
          t,
        ) async {
          final h = await pumpLauncher(
            t,
            panel: panel,
            textScale: scale,
            options: {LauncherOptions.mode.id: mode},
          );
          await pressKey(t, LogicalKeyboardKey.comma, control: true);
          await t.pumpAndSettle();
          final before = List.of(h.settings.writes);
          final placements = List.of(h.settings.placements);
          for (final id in ['layout', 'look', 'motion', 'tabs', 'behavior']) {
            var target = k('tab-$id');
            if (target.evaluate().isEmpty) {
              final picker = k('settings-section-selector');
              await t.ensureVisible(picker);
              await t.tap(picker);
              await t.pumpAndSettle();
            }
            await t.ensureVisible(target);
            await t.tap(target);
            await t.pumpAndSettle();
            expect(k('reset-$id'), findsOneWidget);
            // Return to the navigation, then activate a section by keyboard.
            if (target.evaluate().isEmpty) {
              final picker = k('settings-section-selector');
              await t.ensureVisible(picker);
              final detector = find
                  .descendant(
                    of: picker,
                    matching: find.byType(GestureDetector),
                  )
                  .first;
              Focus.of(t.element(detector)).requestFocus();
              await t.pumpAndSettle();
              await pressKey(t, LogicalKeyboardKey.enter);
              await t.pumpAndSettle();
            }
            target = k('tab-$id');
            final detector = find
                .descendant(of: target, matching: find.byType(GestureDetector))
                .first;
            Focus.of(t.element(detector)).requestFocus();
            await t.pumpAndSettle();
            expect(target.hitTestable(), findsOneWidget);
            await pressKey(t, LogicalKeyboardKey.enter);
            await t.pumpAndSettle();
            expect(k('reset-$id'), findsOneWidget);
            expect(t.takeException(), isNull);
          }
          expect(
            h.settings.writes,
            before,
            reason: 'navigation never rewrites saved values',
          );
          expect(h.settings.placements, placements);
          final done = find.text('Done');
          await t.ensureVisible(done);
          await t.tap(done);
          await t.pumpAndSettle();
          expect(k('tab-layout'), findsNothing);
          expect(k('settings-section-selector'), findsNothing);
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
