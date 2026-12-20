import 'package:denial_launcher_plus/src/options.dart';
import 'package:denial_launcher_plus/src/strings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// The Motion section labels and note describe Launcher+'s own motion.
const _copy = {
  'en': (
    auto: 'Scale (auto)',
    scale: 'Scale',
    note: 'Choose how Launcher+ opens and closes. Denial may add its own effect too.',
  ),
  'pt': (
    auto: 'Escala (auto)',
    scale: 'Escala',
    note: 'Escolha como o Launcher+ abre e fecha. O Denial também pode somar um efeito próprio.',
  ),
};

/// Older labels for Denial's launcherMotion option, which Denial 0.7.5 lacks.
const _oldLabels = [
  'Denial default',
  'Padrão do Denial',
  'Scale (experimental)',
  'Escala (experimental)',
];

Future<Harness> _openMotion(
  WidgetTester t, {
  required String language,
  double textScale = 1,
  Size panel = const Size(920, 640),
  String openStyle = 'auto',
  String closeStyle = 'scale',
}) async {
  final h = await pumpLauncher(
    t,
    panel: panel,
    textScale: textScale,
    locale: Locale(language),
    options: {
      LauncherOptions.openStyle.id: openStyle,
      LauncherOptions.closeStyle.id: closeStyle,
    },
  );
  await pressKey(t, LogicalKeyboardKey.comma, control: true);
  await t.pumpAndSettle();
  await selectConfigSection(t, 'motion');
  return h;
}

void main() {
  test('copy constants match the simplified note', () {
    expect(launcherMotionAutoLabel, _copy['en']!.auto);
    expect(launcherMotionScaleLabel, _copy['en']!.scale);
    expect(launcherMotionNote, _copy['en']!.note);
    // Keep the note short in both languages.
    expect(RegExp(r'\.( |$)').allMatches(launcherMotionNote).length, 2);
    expect(RegExp(r'\.( |$)').allMatches(_copy['pt']!.note).length, 2);
  });

  for (final language in ['en', 'pt']) {
    final copy = _copy[language]!;
    testWidgets('motion tab labels and note in $language', (t) async {
      final h = await _openMotion(t, language: language);
      expect(find.text(copy.auto), findsOneWidget);
      expect(find.text(copy.scale), findsOneWidget);
      expect(find.text(copy.note), findsOneWidget);
      for (final old in _oldLabels) {
        expect(find.text(old), findsNothing);
        expect(find.textContaining(old), findsNothing);
      }
      expect(find.textContaining('are run by Denial'), findsNothing);
      expect(find.textContaining('executados pelo Denial'), findsNothing);
      // Only the label changed: the saved values stay as written.
      expect(h.settings.option(LauncherOptions.openStyle.id), 'auto');
      expect(h.settings.option(LauncherOptions.closeStyle.id), 'scale');
      expect(t.takeException(), null);
    });

    testWidgets('expanded style list names auto and scale in $language', (
      t,
    ) async {
      final h = await _openMotion(t, language: language, closeStyle: 'fade');
      final strings = PlusStrings.of(t.element(find.text(copy.note)));
      final menu = find.byKey(ValueKey('choice-menu-${strings.openStyle}'));
      await t.ensureVisible(menu);
      await t.pumpAndSettle();
      await t.tap(menu);
      await t.pumpAndSettle();
      // Collapsed value plus the list entry for auto; one entry for scale.
      expect(find.text(copy.auto), findsNWidgets(2));
      expect(find.text(copy.scale), findsOneWidget);
      for (final old in _oldLabels) {
        expect(find.text(old), findsNothing);
      }
      expect(h.settings.option(LauncherOptions.openStyle.id), 'auto');
      expect(t.takeException(), null);
    });

    for (final mode in ['grid', 'rofi']) {
      testWidgets('note wraps inside the card at 200% $mode $language', (
        t,
      ) async {
        final panel = mode == 'grid'
            ? const Size(920, 640)
            : const Size(640, 420);
        await _openMotion(t, language: language, textScale: 2, panel: panel);
        final note = find.text(copy.note);
        expect(note, findsOneWidget);
        await t.ensureVisible(note);
        await t.pumpAndSettle();
        final paragraph = t.renderObject<RenderParagraph>(note);
        expect(paragraph.textScaler, const TextScaler.linear(2));
        // No clipping, ellipsis or line limit: every word is laid out.
        expect(paragraph.maxLines, isNull);
        expect(paragraph.didExceedMaxLines, false);
        expect(paragraph.overflow, TextOverflow.clip);
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
          strutStyle: paragraph.strutStyle,
          textWidthBasis: paragraph.textWidthBasis,
          textHeightBehavior: paragraph.textHeightBehavior,
        )..layout(maxWidth: paragraph.size.width);
        final lines = painter.computeLineMetrics();
        // At 200% the note must break into lines instead of being cut.
        expect(lines.length, greaterThan(1));
        for (final line in lines) {
          expect(line.width, lessThanOrEqualTo(paragraph.size.width + .1));
        }
        // The box grows to hold every line.
        expect(
          paragraph.size.height + .1,
          greaterThanOrEqualTo(painter.height),
        );
        painter.dispose();
        // The note stays inside the scrolling card, horizontally.
        final card = t.getRect(
          find.ancestor(of: note, matching: find.byType(Scrollable)).first,
        );
        final rect = t.getRect(note);
        expect(rect.left, greaterThanOrEqualTo(card.left - .1));
        expect(rect.right, lessThanOrEqualTo(card.right + .1));
        expect(rect.width, greaterThan(0));
        // At 100% the same width needs fewer lines: the wrap follows scale.
        final single = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: TextScaler.noScaling,
        )..layout(maxWidth: paragraph.size.width);
        expect(single.computeLineMetrics().length, lessThan(lines.length));
        single.dispose();
        expect(t.takeException(), null);
      });
    }
  }
}
