import 'package:denial_launcher_plus/src/model/tabs.dart';
import 'package:denial_launcher_plus/src/options.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

Finder _k(String id) => find.byKey(ValueKey(id));

/// The outline painted by a field frame: (color, width).
(Color, double) _outline(WidgetTester t, String id) {
  final frame = t.widget<Container>(_k('frame-$id'));
  final border =
      (frame.foregroundDecoration! as BoxDecoration).border! as Border;
  // Every side shares one stroke.
  expect(border.isUniform, true);
  return (border.top.color, border.top.width);
}

void main() {
  for (final mode in ['grid', 'rofi']) {
    for (final scale in [1.0, 2.0]) {
      for (final language in ['en', 'pt']) {
        testWidgets(
          'field focus ring follows FocusNode $mode ${(scale * 100).round()}% $language',
          (t) async {
            await pumpLauncher(
              t,
              panel: mode == 'grid'
                  ? const Size(920, 640)
                  : const Size(640, 420),
              textScale: scale,
              locale: Locale(language),
              options: {
                LauncherOptions.mode.id: mode,
                LauncherOptions.accent.id: 'custom',
                LauncherOptions.tabs.id: TabsCodec.encode([
                  const LauncherTab(
                    id: 'mine',
                    name: 'Minha aba',
                    kind: TabKind.custom,
                  ),
                ]),
              },
            );
            await pressKey(t, LogicalKeyboardKey.comma, control: true);
            await t.pumpAndSettle();
            final context = t.element(find.byType(EditableText).first);
            final colors = context.shellColors;
            final accent = ShellTheme.of(context).accentPalette.primary;

            Future<void> check(String id) async {
              await t.ensureVisible(_k('frame-$id'));
              await t.pumpAndSettle();
              final editor = t.widget<EditableText>(_k(id));
              final node = editor.focusNode;
              if (node.hasFocus) {
                node.unfocus();
                // The focus change lands after the frame that requested it.
                await t.pump();
                await t.pump();
              }
              // Unfocused: quiet hairline, never a permanent highlight.
              expect(_outline(t, id), (colors.hairline, 1.0), reason: id);
              final frame = t.getRect(_k('frame-$id'));
              final text = t.getRect(_k(id));
              expect(frame.height, greaterThanOrEqualTo(40));

              // Focus by pointer anywhere in the frame: accent 2px ring.
              await t.tapAt(frame.topLeft + const Offset(4, 4));
              await t.pump();
              expect(node.hasFocus, true, reason: id);
              expect(_outline(t, id), (accent, 2.0), reason: id);
              expect(t.getRect(_k('frame-$id')), frame, reason: id);
              expect(t.getRect(_k(id)), text, reason: id);

              // Keyboard: Tab leaves the field, Shift+Tab returns to it.
              await pressKey(t, LogicalKeyboardKey.tab);
              await t.pump();
              expect(node.hasFocus, false, reason: '$id tab away');
              expect(_outline(t, id), (colors.hairline, 1.0), reason: id);
              expect(t.getRect(_k('frame-$id')), frame, reason: id);
              expect(t.getRect(_k(id)), text, reason: id);
              await pressKey(t, LogicalKeyboardKey.tab, shift: true);
              await t.pump();
              expect(node.hasFocus, true, reason: '$id shift+tab back');
              expect(_outline(t, id), (accent, 2.0), reason: id);
              expect(t.getRect(_k('frame-$id')), frame, reason: id);
              expect(t.takeException(), isNull);
            }

            await selectConfigSection(t, 'look');
            await check('accent-hex');

            await selectConfigSection(t, 'tabs');
            await t.ensureVisible(_k('config-new-tab'));
            await t.tap(_k('config-new-tab'));
            await t.pump();
            await t.pump();
            await t.enterText(_k('config-tab-name'), 'Rascunho');
            await t.pump();
            await check('config-tab-name');
            // The draft survives focus changes.
            expect(
              t.widget<EditableText>(_k('config-tab-name')).controller.text,
              'Rascunho',
            );

            // Duplicate name: error token stays while focused or not, with
            // the words of the error next to it.
            await t.enterText(_k('config-tab-name'), 'Minha aba');
            await t.testTextInput.receiveAction(TextInputAction.done);
            await t.pump();
            expect(_k('config-tab-name-error'), findsOneWidget);
            expect(_outline(t, 'config-tab-name'), (
              colors.performanceBad,
              2.0,
            ));
            t.widget<EditableText>(_k('config-tab-name')).focusNode.unfocus();
            await t.pump();
            await t.pump();
            expect(_outline(t, 'config-tab-name'), (
              colors.performanceBad,
              2.0,
            ));
            // The personal tab name is untouched.
            expect(find.text('Minha aba'), findsWidgets);
            // Leave the rename with Escape from inside the field.
            await t.ensureVisible(_k('frame-config-tab-name'));
            await t.pumpAndSettle();
            await t.tap(_k('frame-config-tab-name'));
            await t.pump();
            expect(
              t.widget<EditableText>(_k('config-tab-name')).focusNode.hasFocus,
              true,
            );
            await pressKey(t, LogicalKeyboardKey.escape);
            await t.pump();

            await t.ensureVisible(_k('add-favorite'));
            await t.tap(_k('add-favorite'));
            await t.pump();
            await check('favorite-filter');
          },
        );
      }
    }
  }
}
