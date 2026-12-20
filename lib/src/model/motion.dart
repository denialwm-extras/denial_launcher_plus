/// Launcher+ motion: every duration, scaled by the speed option and cut to
/// zero by reduced motion. Pure Dart, so tests can check the numbers.
library;

import 'dart:math' as math;

import 'layout.dart';

/// How the content appears on open or goes on close.
enum OpenStyle {
  /// Grid: fade and scale. Rofi: fade only, since the host already slides
  /// a top-centered panel.
  auto('auto'),
  fade('fade'),
  scale('scale'),
  slideUp('slideUp'),
  pop('Pop'),
  slideDown('Slide Down'),
  glide('Glide'),
  buzz('Buzz'),
  twist('Twist'),
  slam('Slam'),
  growUp('Grow Up'),
  none('none');

  const OpenStyle(this.value);

  final String value;

  static OpenStyle parse(String value) =>
      values.firstWhere((style) => style.value == value, orElse: () => auto);

  /// The style that [auto] means in [mode].
  OpenStyle resolve(LauncherMode mode) => this == auto ? OpenStyle.scale : this;
}

/// What a grid tile does under the pointer. No effect runs while the grid
/// scrolls (see [MotionTimes.scrollSettle]).
enum HoverEffect {
  /// Highlight: on-surface wash at 8 %, nothing moves. The default.
  wash('wash'),

  /// Highlight plus the icon up 2 px and scaled to 1.04.
  lift('lift'),

  /// Highlight plus a soft accent glow.
  glow('glow');

  const HoverEffect(this.value);

  final String value;

  /// Saved `none` (from older versions) and unknown values read as Highlight.
  static HoverEffect parse(String value) =>
      values.firstWhere((effect) => effect.value == value, orElse: () => wash);
}

/// The Motion tab's options.
final class MotionPrefs {
  const MotionPrefs({
    this.selection = true,
    this.favorites = true,
    this.page = true,
    this.openStyle = OpenStyle.auto,
    this.closeStyle = OpenStyle.auto,
    this.stagger = true,
    this.hover = HoverEffect.wash,
    this.searchTween = true,
    this.modeCrossfade = true,
    this.launchPulse = true,
    this.speed = 1,
    this.reduce = false,
  });

  final bool selection, favorites, page;
  final OpenStyle openStyle;
  final OpenStyle closeStyle;
  final bool stagger;
  final HoverEffect hover;
  final bool searchTween;
  final bool modeCrossfade;
  final bool launchPulse;

  /// 0.5× to 2×; every duration is divided by it.
  final double speed;

  /// The user's own "Reduce motion" switch.
  final bool reduce;

  @override
  bool operator ==(Object other) =>
      other is MotionPrefs &&
      other.selection == selection &&
      other.favorites == favorites &&
      other.page == page &&
      other.openStyle == openStyle &&
      other.closeStyle == closeStyle &&
      other.stagger == stagger &&
      other.hover == hover &&
      other.searchTween == searchTween &&
      other.modeCrossfade == modeCrossfade &&
      other.launchPulse == launchPulse &&
      other.speed == speed &&
      other.reduce == reduce;

  @override
  int get hashCode => Object.hash(
    selection,
    favorites,
    page,
    openStyle,
    closeStyle,
    stagger,
    hover,
    searchTween,
    modeCrossfade,
    launchPulse,
    speed,
    reduce,
  );
}

/// Base durations from DESIGN.md §5, at 1× speed.
abstract final class MotionTimes {
  static const open = 250;
  static const close = 200;
  static const staggerStep = 12;
  static const staggerMax = 120;
  static const hover = 120;
  static const search = 140;
  static const modeSwitch = 200;
  static const pulse = 120;

  /// Hover effects stay off until this long after the last scroll event.
  static const scrollSettle = 150;
}

/// [MotionPrefs] resolved against the system: one place for every duration.
final class MotionPlan {
  MotionPlan(this.prefs, {required bool systemReduced, double hostScale = 1})
    : hostScale = hostScale.isFinite && hostScale > 0 ? hostScale : 0,
      reduced =
          prefs.reduce ||
          systemReduced ||
          !(hostScale.isFinite && hostScale > 0);

  final MotionPrefs prefs;

  /// Denial's own animation scale (`animations.durationScale`): every
  /// duration is multiplied by it, like the host's own transitions. Zero (or
  /// a broken value) makes everything instant.
  final double hostScale;

  /// Everything is instant: the user's switch, Denial's reduced motion or a
  /// host scale of zero.
  final bool reduced;

  double get _speed => prefs.speed.isFinite && prefs.speed > 0
      ? prefs.speed.clamp(0.5, 2).toDouble()
      : 1;

  Duration _scaled(int milliseconds) =>
      scaled(Duration(milliseconds: milliseconds));

  /// [base] at 1× speed and host scale 1, scaled by both; zero when reduced.
  Duration scaled(Duration base) => reduced
      ? Duration.zero
      : Duration(
          microseconds: (base.inMicroseconds * hostScale / _speed).round(),
        );

  OpenStyle openStyle(LauncherMode mode) =>
      reduced ? OpenStyle.none : prefs.openStyle.resolve(mode);

  OpenStyle closeStyle(LauncherMode mode) =>
      reduced ? OpenStyle.none : prefs.closeStyle.resolve(mode);

  Duration get open => _scaled(MotionTimes.open);
  Duration get close => _scaled(MotionTimes.close);
  Duration get hover => _scaled(MotionTimes.hover);
  Duration get search =>
      prefs.searchTween ? _scaled(MotionTimes.search) : Duration.zero;
  Duration get modeSwitch =>
      prefs.modeCrossfade ? _scaled(MotionTimes.modeSwitch) : Duration.zero;
  Duration get pulse =>
      prefs.launchPulse ? _scaled(MotionTimes.pulse) : Duration.zero;

  /// Whether tiles appear row by row on open.
  bool get stagger => prefs.stagger && !reduced;

  /// Delay of grid row [row] on open: 12 ms a row, at most 120 ms.
  Duration staggerDelay(int row) => stagger
      ? _scaled(math.min(row * MotionTimes.staggerStep, MotionTimes.staggerMax))
      : Duration.zero;

  /// The whole open, with the stagger tail.
  Duration get openTotal => open + staggerDelay(1 << 20);

  HoverEffect get hoverEffect => reduced ? HoverEffect.wash : prefs.hover;
}

/// Scale of a pulsing icon at [t] from 0 to 1: 1 → 1.08 → 1.
double pulseScale(double t) => 1 + 0.08 * math.sin(math.pi * t.clamp(0, 1));

/// The fraction of [total] where something that starts at [delay] and lasts
/// [length] starts and ends, for an [Interval].
(double, double) intervalOf(Duration delay, Duration length, Duration total) {
  if (total == Duration.zero) return (0, 1);
  final start = delay.inMicroseconds / total.inMicroseconds;
  final end = (delay + length).inMicroseconds / total.inMicroseconds;
  return (start.clamp(0, 1).toDouble(), end.clamp(0, 1).toDouble());
}
