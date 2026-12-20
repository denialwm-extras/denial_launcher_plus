/// Applies a mode or position change to Denial's launcher placement.
///
/// Only user actions call this. Every change goes through
/// `ShellSettingsController.setOverlayPlacement` for the launcher surface,
/// once per action, and the panel is never resized for a moment only.
library;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'model/layout.dart';
import 'options.dart';

final Set<String> _anchorNames = {
  for (final anchor in ShellPopupAnchor.values) anchor.name,
};

PlacementSpec specOf(ShellPopupPlacement placement) => PlacementSpec(
  anchor: placement.anchor.name,
  width: placement.width,
  height: placement.height,
  margin: placement.margin,
  hoverTriggerEnabled: placement.hoverTriggerEnabled,
);

ShellPopupPlacement placementOf(PlacementSpec spec) => ShellPopupPlacement(
  anchor: ShellPopupAnchor.values.byName(spec.anchor),
  width: spec.width,
  height: spec.height,
  margin: spec.margin,
  hoverTriggerEnabled: spec.hoverTriggerEnabled,
);

PlacementSpec? decodeOriginal(String text) =>
    PlacementSpec.decode(text, _anchorNames);

/// What [settings] asks of the launcher panel right now, and what Launcher+
/// would write for its current mode and position.
({PlacementSpec current, PlacementSpec? target}) placementState(
  ShellSettings settings,
) {
  final current = specOf(
    settings.overlays.placementFor(ShellOverlaySurface.launcher),
  );
  final mode = LauncherMode.parse(LauncherOptions.mode.read(settings));
  final position = PositionChoice.parse(
    LauncherOptions.position.read(settings),
  );
  final target = targetPlacement(
    mode: mode,
    position: position,
    sizes: LayoutSizes(
      gridWidth: LauncherOptions.gridWidth.read(settings),
      gridHeight: LauncherOptions.gridHeight.read(settings),
      rofiWidth: LauncherOptions.rofiWidth.read(settings),
      rofiHeight: LauncherOptions.rofiHeight.read(settings),
      rofiRows: LauncherOptions.rofiRows.read(settings).round(),
    ),
    current: current,
    original: decodeOriginal(LauncherOptions.originalPlacement.read(settings)),
  );
  return (current: current, target: target);
}

/// Saves the options in [changes], then writes the placement they ask for.
/// Call it only from a user action. Returns whether a placement was written.
bool applyLayoutChange(WidgetRef ref, Map<String, Object> changes) {
  final controller = ref.read(shellSettingsProvider.notifier);
  for (final MapEntry(:key, :value) in changes.entries) {
    controller.setPluginOption(key, value);
  }
  return applyPlacement(ref);
}

/// Writes the placement for the current options, at most once.
bool applyPlacement(WidgetRef ref) {
  final settings = ref.read(shellSettingsProvider);
  final (:current, :target) = placementState(settings);
  final plan = PlacementPlan.of(
    current: current,
    target: target,
    savedOriginal: decodeOriginal(
      LauncherOptions.originalPlacement.read(settings),
    ),
    position: PositionChoice.parse(LauncherOptions.position.read(settings)),
  );
  final controller = ref.read(shellSettingsProvider.notifier);
  final original = plan.saveOriginal;
  if (original != null) {
    controller.setPluginOption(LauncherOptions.originalPlacement.id, original);
  }
  final write = plan.write;
  if (write == null) return false;
  controller.setOverlayPlacement(
    ShellOverlaySurface.launcher,
    placementOf(write),
  );
  return true;
}

/// Whether the first visible open should fit the panel to the current mode:
/// only when Denial's settings are loaded, no original placement is saved
/// yet and the position is not "Follow Denial position".
bool needsFirstFit(ShellSettings settings, ShellSettingsSyncPhase phase) =>
    phase == ShellSettingsSyncPhase.ready &&
    LauncherOptions.originalPlacement.read(settings).isEmpty &&
    PositionChoice.parse(LauncherOptions.position.read(settings)) !=
        PositionChoice.follow;
