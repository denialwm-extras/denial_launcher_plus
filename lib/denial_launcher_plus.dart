/// Launcher+: a drop-in replacement for Denial's stock app launcher.
@Plugin()
library;

import 'package:denial_sdk/composition.dart';
import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:flutter/widgets.dart';

import 'src/launcher_plus.dart';

export 'src/launcher_plus.dart' show LauncherPlus, LauncherPlusKeys;

/// The launcher itself. The host still owns the panel's placement, its
/// entry animation, keyboard capture, clicks outside and launching.
@Provides(ShellLauncher)
final class LauncherPlusPlugin implements ShellLauncher {
  const LauncherPlusPlugin();

  @override
  Widget build(BuildContext context, {required LauncherContext launcher}) =>
      LauncherPlus(launcher: launcher);
}

/// Compatibility alias for the Super key.
///
/// Denial's default shortcut calls the action `denial_launcher.openApplications`,
/// which the stock `denial_launcher` plugin supplies. Launcher+ replaces that
/// plugin, so it supplies the same ID to keep Super working without editing
/// shortcuts. Denial checks only the ID's format and that it is unique; the
/// two launchers never run together, because only one `ShellLauncher` can be
/// selected. If Denial ever requires the ID prefix to match the package, this
/// alias has to move to a host action.
@Provides(ShellAction)
final class OpenApplicationsAlias implements ShellAction {
  const OpenApplicationsAlias();

  /// The stock launcher's action ID, kept on purpose.
  static const String actionId = 'denial_launcher.openApplications';

  @override
  String get id => actionId;

  @override
  String get provider => 'Launcher+';

  @override
  String label(BuildContext context) =>
      switch (Localizations.maybeLocaleOf(context)?.languageCode) {
        'zh' => '打开应用列表',
        'pt' => 'Abrir aplicativos',
        _ => 'Open applications',
      };

  @override
  String description(BuildContext context) => '';

  @override
  void invoke(ShellActionContext context) => context.services.toggleLauncher();
}
