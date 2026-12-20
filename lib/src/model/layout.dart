/// Layout modes and the panel placement each one asks for, in plain Dart.
library;

import 'dart:convert';

/// The two ways Launcher+ draws the same model.
enum LauncherMode {
  grid('grid'),
  rofi('rofi');

  const LauncherMode(this.value);

  /// The value kept in the plugin option.
  final String value;

  static LauncherMode parse(String value) => value == rofi.value ? rofi : grid;

  LauncherMode get other => this == grid ? rofi : grid;
}

/// Where the panel sits.
enum PositionChoice {
  /// The default anchor: both modes in the center.
  layout('layout'),
  center('center'),
  topCenter('topCenter'),
  bottomCenter('bottomCenter'),

  /// The host box fills the output (up to [stageMaxWidth] by
  /// [stageMaxHeight]) and the panel rises inside it, from the bottom
  /// center to the center, as one piece.
  rise('rise'),

  /// Denial's own placement, as it was before Launcher+ changed it.
  follow('follow');

  const PositionChoice(this.value);

  final String value;

  static PositionChoice parse(String value) => values.firstWhere(
    (choice) => choice.value == value,
    orElse: () => layout,
  );
}

/// Height of one Rofi row, in logical pixels.
const double rofiRowHeight = 40;

/// The largest launcher box Denial keeps in its settings file. Larger
/// values are clamped when the file is read back, so the stage asks for
/// exactly these and the output then clamps them again.
const double stageMaxWidth = 1400;
const double stageMaxHeight = 1200;

/// Panel height around the Rofi rows: padding, the prompt and the gap.
const double rofiChrome = 100;

/// The panel height that shows [rows] Rofi rows.
double rofiHeightFor(int rows) => rofiChrome + rows * rofiRowHeight;

/// A host-independent copy of Denial's `ShellPopupPlacement`.
final class PlacementSpec {
  const PlacementSpec({
    required this.anchor,
    required this.width,
    required this.height,
    required this.margin,
    this.hoverTriggerEnabled = true,
  });

  /// A `ShellPopupAnchor` name, e.g. `center`.
  final String anchor;
  final double width;
  final double height;
  final double margin;
  final bool hoverTriggerEnabled;

  PlacementSpec copyWith({
    String? anchor,
    double? width,
    double? height,
    double? margin,
  }) => PlacementSpec(
    anchor: anchor ?? this.anchor,
    width: width ?? this.width,
    height: height ?? this.height,
    margin: margin ?? this.margin,
    hoverTriggerEnabled: hoverTriggerEnabled,
  );

  /// The text kept in the `originalPlacement` option.
  String encode() => jsonEncode({
    'anchor': anchor,
    'width': width,
    'height': height,
    'margin': margin,
    'hoverTriggerEnabled': hoverTriggerEnabled,
  });

  /// Reads [encode]'s text; null when it is empty or damaged.
  static PlacementSpec? decode(String text, Set<String> anchors) {
    if (text.trim().isEmpty) return null;
    Object? parsed;
    try {
      parsed = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (parsed is! Map) return null;
    final anchor = parsed['anchor'];
    final width = parsed['width'];
    final height = parsed['height'];
    final margin = parsed['margin'];
    final hover = parsed['hoverTriggerEnabled'];
    if (anchor is! String || !anchors.contains(anchor)) return null;
    if (width is! num || height is! num || margin is! num) return null;
    if (!width.isFinite || !height.isFinite || !margin.isFinite) return null;
    return PlacementSpec(
      anchor: anchor,
      width: width.toDouble(),
      height: height.toDouble(),
      margin: margin.toDouble(),
      hoverTriggerEnabled: hover is bool ? hover : true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlacementSpec &&
      other.anchor == anchor &&
      other.width == width &&
      other.height == height &&
      other.margin == margin &&
      other.hoverTriggerEnabled == hoverTriggerEnabled;

  @override
  int get hashCode =>
      Object.hash(anchor, width, height, margin, hoverTriggerEnabled);

  @override
  String toString() => 'PlacementSpec($anchor, ${width}x$height, $margin)';
}

/// The sizes the user chose for each mode.
final class LayoutSizes {
  const LayoutSizes({
    required this.gridWidth,
    required this.gridHeight,
    required this.rofiWidth,
    required this.rofiRows,
    this.rofiHeight,
  });

  final double gridWidth;
  final double gridHeight;
  final double rofiWidth;
  final int rofiRows;
  final double? rofiHeight;
}

/// The placement Launcher+ wants for [mode] at [position], keeping the
/// current margin and hover setting. With [PositionChoice.follow] it is the
/// saved [original], or null when nothing was saved (nothing to change).
PlacementSpec? targetPlacement({
  required LauncherMode mode,
  required PositionChoice position,
  required LayoutSizes sizes,
  required PlacementSpec current,
  required PlacementSpec? original,
}) {
  if (position == PositionChoice.follow) return original;
  if (position == PositionChoice.rise) {
    return current.copyWith(
      anchor: 'center',
      width: stageMaxWidth,
      height: stageMaxHeight,
      margin: 0,
    );
  }
  // Leaving the stage brings back Denial's own margin.
  final boxed = current.copyWith(margin: original?.margin ?? current.margin);
  final anchor = switch (position) {
    PositionChoice.center => 'center',
    PositionChoice.topCenter => 'topCenter',
    PositionChoice.bottomCenter => 'bottomCenter',
    _ => 'center',
  };
  return switch (mode) {
    LauncherMode.grid => boxed.copyWith(
      anchor: anchor,
      width: sizes.gridWidth,
      height: sizes.gridHeight,
    ),
    LauncherMode.rofi => boxed.copyWith(
      anchor: anchor,
      width: sizes.rofiWidth,
      height: sizes.rofiHeight ?? rofiHeightFor(sizes.rofiRows),
    ),
  };
}

/// Plans one placement change after a user action.
///
/// The first time Launcher+ changes the placement it keeps Denial's own
/// placement first, so "Follow Denial position" can bring it back. A target
/// that equals the current placement writes nothing.
final class PlacementPlan {
  const PlacementPlan({this.saveOriginal, this.write});

  /// Text for the `originalPlacement` option, when it must be saved now.
  final String? saveOriginal;

  /// The placement to write, if any.
  final PlacementSpec? write;

  static PlacementPlan of({
    required PlacementSpec current,
    required PlacementSpec? target,
    required PlacementSpec? savedOriginal,
    required PositionChoice position,
  }) {
    if (target == null || target == current) return const PlacementPlan();
    final keepOriginal =
        savedOriginal == null && position != PositionChoice.follow;
    return PlacementPlan(
      saveOriginal: keepOriginal ? current.encode() : null,
      write: target,
    );
  }
}
