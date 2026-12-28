import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/effects.dart';
import 'package:denial_flutter_sdk/rendering.dart';
import 'package:licorice_launcher_plus/src/options.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:licorice_launcher_plus/licorice_launcher_plus.dart';
import 'package:licorice_launcher_plus/src/launcher_plus.dart'
    show LauncherPlusState;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Settings kept in memory. It never reaches a settings store: nothing is
/// written to disk, and every placement write is counted.
class TestSettings extends ShellSettingsController {
  TestSettings(this.initial);

  final ShellSettings initial;
  final List<ShellPopupPlacement> placements = [];
  final List<(String, Object)> writes = [];

  @override
  void setPluginOption(String id, Object value) {
    writes.add((id, value));
    super.setPluginOption(id, value);
  }

  @override
  ShellSettings build() => initial;

  @override
  void setOverlayPlacement(
    ShellOverlaySurface surface,
    ShellPopupPlacement placement,
  ) {
    expect(surface, ShellOverlaySurface.launcher);
    placements.add(placement);
    super.setOverlayPlacement(surface, placement);
  }

  Object? option(String id) => state.plugins.values[id];
}

/// Denial's settings sync, starting in [phase].
class TestSync extends ShellSettingsSyncStatusController {
  TestSync(this.phase);

  final ShellSettingsSyncPhase phase;

  @override
  ShellSettingsSyncStatus build() => ShellSettingsSyncStatus(phase);
}

class TestStrings implements LauncherStrings {
  @override
  String get suggestionsTitle => 'Suggestions';
  @override
  String get searchApplications => 'Search';
  @override
  String get clearSearch => 'Clear';
  @override
  String get noApplicationsFound => 'Nothing';
  @override
  String get loadingApplications => 'Loading';
  @override
  String launchApplication(String name) => 'Launch $name';
}

/// Three apps with real desktop-entry categories in their search text.
const testApps = [
  LauncherApplication(
    id: 'firefox.desktop',
    name: 'Firefox',
    searchableText: 'firefox web browser network webbrowser',
  ),
  LauncherApplication(
    id: 'files.desktop',
    name: 'Files',
    searchableText: 'files file manager system utility',
  ),
  LauncherApplication(
    id: 'terminal.desktop',
    name: 'Terminal',
    searchableText: 'terminal console system terminalemulator',
  ),
];

/// [count] apps named `App 00`, `App 01`…
List<LauncherApplication> manyApps(int count) => [
  for (var index = 0; index < count; index += 1)
    LauncherApplication(
      id: 'app$index.desktop',
      name: 'App ${index.toString().padLeft(2, '0')}',
      searchableText: 'app$index',
    ),
];

class Harness {
  Harness(this.settings, this.sync);

  final TestSettings settings;
  final TestSync Function() sync;
  final focus = FocusNode();
  final launched = <String>[];
  var dismissed = 0;

  /// The official host transition of [pumpLauncher]`(host: true)`.
  AnimationController? host;
  late ProviderContainer container;

  List<LauncherApplication> apps = testApps;
  List<LauncherApplication> pluginResults = const [];

  LauncherContext context({bool visible = true}) => LauncherContext(
    applications: apps,
    recentApplicationIds: const [],
    visible: visible,
    searchFocusNode: focus,
    onEnter: () {},
    onExit: () {},
    onDismiss: () => dismissed += 1,
    onLaunch: launched.add,
    buildIcon: (_, _) => const SizedBox.square(dimension: 24),
    search: (_) => Future.value(pluginResults),
    strings: TestStrings(),
    linkCursor: MouseCursor.defer,
    textCursor: MouseCursor.defer,
  );

  late Widget Function(bool visible) _tree;

  /// Shows or hides the launcher, as Denial does with Super.
  Future<void> setVisible(WidgetTester tester, bool visible) async {
    await tester.pumpWidget(_tree(visible));
    await tester.pump();
  }

  void markReady() =>
      container.read(shellSettingsSyncStatusProvider.notifier).markReady();
}

Future<Harness> pumpLauncher(
  WidgetTester tester, {
  Map<String, Object> options = const {},
  Size panel = const Size(920, 640),
  double textScale = 1,
  bool systemReducedMotion = true,
  ShellSettingsSyncPhase sync = ShellSettingsSyncPhase.loading,
  Locale locale = const Locale('en'),
  bool visible = true,
  List<LauncherApplication>? apps,
  List<LauncherApplication> pluginResults = const [],
  double durationScale = 1,
  bool followPlacement = false,

  /// Wraps the launcher like Denial's panel transition does: the host box,
  /// clipped and blurred with Denial's panel radius (key `host-box`).
  bool hostBox = false,

  /// Places the host box at the bottom center and slides it in from below
  /// like Denial's panel transition does on the Bottom anchor (a linear
  /// `CompositedTranslation` of the whole box over `Motion.desktopPanelOpen`,
  /// travel = box height + [hostMargin]), key `host-slide`.
  bool hostSlideUp = false,
  double hostMargin = 14,

  /// Hosts the launcher like Denial 0.7.5's desktop overlay: the dismiss
  /// barrier under everything and the host box at the launcher placement
  /// (resolved by the SDK's `ShellPopupPlacement.resolve`), faded in place
  /// on Center and slid from the anchor's edge otherwise. See [OfficialHost].
  bool host = false,

  /// The output (and test view) size.
  Size output = const Size(1600, 1200),

  /// The settings' launcher placement before Launcher+ changes it.
  ShellPopupPlacement? initialPlacement,

  ShellThemeData theme = const ShellThemeData(
    transparencyMode: ShellTransparencyMode.off,
  ),
}) async {
  final settings = TestSettings(
    ShellSettings(
      overlays: initialPlacement != null
          ? ShellOverlaySettings(launcher: initialPlacement)
          : followPlacement
          ? ShellOverlaySettings(
              launcher: ShellPopupPlacement(
                anchor: ShellPopupAnchor.center,
                margin: 8,
                width: panel.width,
                height: panel.height,
              ),
            )
          : const ShellOverlaySettings(),
      plugins: ShellPluginSettings(
        values: {LauncherOptions.configBlur.id: false, ...options},
      ),
      animations: ShellAnimationSettings(durationScale: durationScale),
    ),
  );
  final harness = Harness(settings, () => TestSync(sync))
    ..apps = apps ?? testApps
    ..pluginResults = pluginResults;
  addTearDown(harness.focus.dispose);
  tester.view
    ..physicalSize = output
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      sessionPowerProvider.overrideWith(TestPower.new),
      shellSettingsProvider.overrideWith(() => settings),
      shellSettingsSyncStatusProvider.overrideWith(harness.sync),
    ],
  );
  addTearDown(container.dispose);
  harness.container = container;
  harness._tree = (visible) => UncontrolledProviderScope(
    container: container,
    child: MediaQuery(
      data: MediaQueryData(
        size: output,
        textScaler: TextScaler.linear(textScale),
        disableAnimations: systemReducedMotion,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: locale,
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Consumer(
            builder: (context, ref, _) {
              if (host) {
                return ShellTheme(
                  data: theme,
                  child: OfficialHost(
                    settings: ref.watch(shellSettingsProvider),
                    output: output,
                    visible: visible,
                    onController: (controller) => harness.host = controller,
                    onBarrierTap: () => harness.dismissed += 1,
                    child: LauncherPlus(
                      launcher: harness.context(visible: visible),
                    ),
                  ),
                );
              }
              final placement = ref
                  .watch(shellSettingsProvider)
                  .overlays
                  .placementFor(ShellOverlaySurface.launcher);
              final box = SizedBox(
                width: followPlacement ? placement.width : panel.width,
                height: followPlacement ? placement.height : panel.height,
                child: ShellTheme(
                  data: theme,
                  child: hostBox
                      ? KeyedSubtree(
                          key: const ValueKey('host-box'),
                          child: ShellBackdropBlur(
                            borderRadius: BorderRadius.circular(
                              theme.panelRadius,
                            ),
                            child: LauncherPlus(
                              launcher: harness.context(visible: visible),
                            ),
                          ),
                        )
                      : LauncherPlus(
                          launcher: harness.context(visible: visible),
                        ),
                ),
              );
              if (!hostSlideUp) return Center(child: box);
              return Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: hostMargin),
                  child: HostSlideUp(
                    height: box.height!,
                    distance: hostMargin,
                    child: box,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpWidget(harness._tree(visible));
  await tester.pump();
  return harness;
}

LauncherPlusState launcherState(WidgetTester tester) =>
    tester.state<LauncherPlusState>(find.byType(LauncherPlus));

Future<void> pressKey(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
  bool shift = false,
}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

class TestPower extends SessionPowerController {
  final requested = <SessionPowerAction>[];
  int confirmations = 0;
  void simulate({SessionPowerAction? busy, String? error}) {
    state = state.copyWith(
      busyAction: busy,
      clearBusyAction: busy == null,
      error: error,
      clearError: error == null,
    );
  }

  @override
  SessionPowerState build() =>
      SessionPowerState.initial().copyWith(initialized: true);
  @override
  Future<void> request(SessionPowerAction action) async {
    requested.add(action);
    state = state.copyWith(confirmationAction: action);
  }

  @override
  Future<void> confirm() async {
    confirmations++;
    state = state.copyWith(clearConfirmationAction: true);
  }

  @override
  void cancelConfirmation() {
    state = state.copyWith(clearConfirmationAction: true);
  }
}

/// A copy of the edge path of Denial's `DesktopPanelTransition` for the
/// Bottom anchor: the whole host box moves up from below the output in one
/// composited translation, linear over `Motion.desktopPanelOpen`.
class HostSlideUp extends StatefulWidget {
  const HostSlideUp({
    super.key,
    required this.height,
    required this.distance,
    required this.child,
  });

  /// The host box height (Denial reads it from its LayoutBuilder).
  final double height;
  final double distance;
  final Widget child;

  @override
  State<HostSlideUp> createState() => _HostSlideUpState();
}

class _HostSlideUpState extends State<HostSlideUp>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: Motion.desktopPanelOpen,
  )..forward();
  final translation = ValueNotifier<Offset>(Offset.zero);

  @override
  void dispose() {
    controller.dispose();
    translation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) {
      translation.value = Offset(
        0,
        (widget.height + widget.distance) * (1 - controller.value),
      );
      return CompositedTranslation(
        key: const ValueKey('host-slide'),
        translation: translation,
        child: child!,
      );
    },
    child: widget.child,
  );
}

/// A copy of the launcher path of Denial 0.7.5's desktop overlay
/// (`DesktopPanelOverlay` and `DesktopPanelTransition`, ea1385f): the
/// dismiss barrier fills the output (key `host-barrier`); above it the host
/// box (`ShellBackdropBlur`, key `host-box`) sits at the resolved placement.
/// Center fades the box in place (key `host-fade`) over
/// `Motion.desktopPanelFadeOpen`/`desktopPanelFadeClose`; any other anchor
/// slides it from its edge (key `host-entry`) by box size + `panelTravel`
/// over `Motion.desktopPanelOpen`/`desktopPanelClose`. Durations are scaled
/// by `animations.durationScale` and zero with reduced motion; the close
/// curve is `Motion.md3EmphasizedAccelerate`.
class OfficialHost extends StatefulWidget {
  const OfficialHost({
    super.key,
    required this.settings,
    required this.output,
    required this.visible,
    required this.onController,
    required this.onBarrierTap,
    required this.child,
  });

  final ShellSettings settings;
  final Size output;
  final bool visible;
  final ValueChanged<AnimationController> onController;
  final VoidCallback onBarrierTap;
  final Widget child;

  @override
  State<OfficialHost> createState() => _OfficialHostState();
}

class _OfficialHostState extends State<OfficialHost>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    value: widget.visible ? 1 : 0,
  );
  late final progress = CurvedAnimation(
    parent: controller,
    curve: Curves.linear,
    reverseCurve: Motion.md3EmphasizedAccelerate,
  );
  final translation = ValueNotifier<Offset>(Offset.zero);

  ShellPopupPlacement get _placement =>
      widget.settings.overlays.placementFor(ShellOverlaySurface.launcher);

  Offset get _direction {
    final anchor = _placement.anchor;
    if (anchor.horizontal != 0) return Offset(anchor.horizontal.toDouble(), 0);
    if (anchor.vertical != 0) return Offset(0, anchor.vertical.toDouble());
    return Offset.zero;
  }

  Duration _scaled(Duration base) => Duration(
    microseconds:
        (base.inMicroseconds * widget.settings.animations.durationScale)
            .round(),
  );

  void _durations() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final fade = _direction == Offset.zero;
    controller
      ..duration = reduce
          ? Duration.zero
          : _scaled(
              fade ? Motion.desktopPanelFadeOpen : Motion.desktopPanelOpen,
            )
      ..reverseDuration = reduce
          ? Duration.zero
          : _scaled(
              fade ? Motion.desktopPanelFadeClose : Motion.desktopPanelClose,
            );
  }

  @override
  void initState() {
    super.initState();
    widget.onController(controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _durations();
  }

  @override
  void didUpdateWidget(OfficialHost old) {
    super.didUpdateWidget(old);
    _durations();
    if (widget.visible != old.visible) {
      if (widget.visible) {
        controller.forward();
      } else {
        controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    progress.dispose();
    controller.dispose();
    translation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShellTheme.of(context);
    final bounds = Offset.zero & widget.output;
    final rect = _placement.resolve(bounds);
    final direction = _direction;
    final distance = widget.settings.animations.panelTravel;
    final travel = Offset(
      direction.dx * (rect.width + distance),
      direction.dy * (rect.height + distance),
    );
    final box = KeyedSubtree(
      key: const ValueKey('host-box'),
      child: ShellBackdropBlur(
        borderRadius: BorderRadius.circular(theme.panelRadius),
        child: widget.child,
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('host-barrier'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.onBarrierTap,
          ),
        ),
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            ignoring: !widget.visible,
            child: direction == Offset.zero
                ? FadeTransition(
                    key: const ValueKey('host-fade'),
                    opacity: progress,
                    child: box,
                  )
                : AnimatedBuilder(
                    animation: progress,
                    builder: (context, child) {
                      translation.value = travel * (1 - progress.value);
                      return CompositedTranslation(
                        key: const ValueKey('host-entry'),
                        translation: translation,
                        child: child!,
                      );
                    },
                    child: box,
                  ),
          ),
        ),
      ],
    );
  }
}

/// Selects a settings destination using its wide navigation or compact picker.
Future<void> selectConfigSection(
  WidgetTester tester,
  String tab, {
  bool advanced = true,
}) async {
  final target = find.byKey(ValueKey('tab-$tab'));
  if (target.evaluate().isEmpty) {
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-section-selector')),
    );
    await tester.tap(find.byKey(const ValueKey('settings-section-selector')));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
  if (advanced) {
    final key = switch (tab) {
      'layout' => 'layout',
      'look' => '_lookTab',
      'motion' => '_motionTab',
      'behavior' => '_behaviorTab',
      _ => null,
    };
    if (key != null) {
      final group = find.byKey(ValueKey('advanced-$key'));
      if (group.evaluate().isNotEmpty) {
        await tester.ensureVisible(group);
        await tester.tap(group);
        await tester.pumpAndSettle();
      }
    }
  }
}
