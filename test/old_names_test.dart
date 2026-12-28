// What was saved as `denial_launcher_plus` is kept under the new name.
import 'package:flutter_test/flutter_test.dart';
import 'package:licorice_launcher_plus/src/old_names.dart';
import 'package:licorice_launcher_plus/src/options.dart';

import 'support/harness.dart';

String old(String id) =>
    id.replaceFirst('licorice_launcher_plus.', 'denial_launcher_plus.');

void main() {
  test('only names of the old package that have no new value', () {
    expect(
      optionsToCarryOver(const {
        'denial_launcher_plus.a': 1,
        'denial_launcher_plus.b': 2,
        'licorice_launcher_plus.b': 3,
        'denial_launcher_plusx.c': 4,
        'denial_launcher.d': 5,
      }),
      {'licorice_launcher_plus.a': 1},
    );
  });

  testWidgets('the options come before the first fit and the motion', (
    tester,
  ) async {
    final h = await pumpLauncher(
      tester,
      options: {
        old(LauncherOptions.originalPlacement.id): '{"saved":true}',
        old(LauncherOptions.motionMigration.id): 1.0,
        old(LauncherOptions.iconAnimation.id): 'Shake',
      },
    );
    h.markReady();
    await tester.pumpAndSettle();
    expect(
      h.settings.option(LauncherOptions.originalPlacement.id),
      '{"saved":true}',
    );
    // Neither step runs again for somebody who had them already.
    expect(h.settings.placements, isEmpty);
    expect(h.settings.option(LauncherOptions.iconAnimation.id), 'Shake');
    expect(h.settings.option(LauncherOptions.motionMigration.id), 1.0);
  });
}
