import 'dart:convert';

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_launcher_plus/denial_launcher_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts launcher toggles; any other service call fails the test.
class _Services implements ShellServices {
  int toggles = 0;

  @override
  void toggleLauncher() => toggles += 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// The rules Denial applies when it publishes plugin actions
// (`ShellActionsBinding` in denial_flutter_sdk and `valid_id` in deniald).
final _identity = RegExp(r'^[a-z0-9_]+\.[A-Za-z0-9_.-]+$');

bool _validText(String value, int limit, {bool required = false}) =>
    (!required || value.isNotEmpty) &&
    utf8.encode(value).length <= limit &&
    !value.runes.any((rune) => rune < 32 || (rune >= 127 && rune <= 159));

void main() {
  const ShellAction action = OpenApplicationsAlias();

  test('keeps the stock launcher action ID', () {
    expect(action.id, 'denial_launcher.openApplications');
    expect(OpenApplicationsAlias.actionId, action.id);
  });

  test('the ID passes Denial validation', () {
    expect(action.id.length, lessThanOrEqualTo(256));
    expect(_identity.hasMatch(action.id), isTrue);
    expect(action.id.startsWith('native.'), isFalse);
    expect(_validText(action.provider, 256, required: true), isTrue);
  });

  for (final locale in const [Locale('en'), Locale('zh'), Locale('pt', 'BR')]) {
    testWidgets('label and description are valid in $locale', (tester) async {
      late String label;
      late String description;
      await tester.pumpWidget(
        Localizations(
          locale: locale,
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Builder(
            builder: (context) {
              label = action.label(context);
              description = action.description(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(_validText(label, 256, required: true), isTrue);
      expect(_validText(description, 2048), isTrue);
      if (locale.languageCode == 'pt') expect(label, 'Abrir aplicativos');
    });
  }

  test('invoking it toggles the launcher', () async {
    final services = _Services();
    await action.invoke(ShellActionContext(services: services));
    expect(services.toggles, 1);
  });
}
