import 'package:licorice_launcher_plus/src/model/layout.dart';
import 'package:test/test.dart';

const anchors = {'center', 'topCenter', 'topLeft'};

const denial = PlacementSpec(
  anchor: 'center',
  width: 730,
  height: 200,
  margin: 8,
);

const sizes = LayoutSizes(
  gridWidth: 920,
  gridHeight: 640,
  rofiWidth: 640,
  rofiRows: 8,
);

PlacementSpec? target(
  LauncherMode mode,
  PositionChoice position, {
  PlacementSpec current = denial,
  PlacementSpec? original,
}) => targetPlacement(
  mode: mode,
  position: position,
  sizes: sizes,
  current: current,
  original: original,
);

void main() {
  test('modes and positions parse with safe fallbacks', () {
    expect(LauncherMode.parse('rofi'), LauncherMode.rofi);
    expect(LauncherMode.parse('junk'), LauncherMode.grid);
    expect(LauncherMode.grid.other, LauncherMode.rofi);
    expect(PositionChoice.parse('follow'), PositionChoice.follow);
    expect(PositionChoice.parse('junk'), PositionChoice.layout);
  });

  test('the Rofi height fits the visible rows', () {
    expect(rofiHeightFor(8), 420);
    expect(rofiHeightFor(5), 300);
  });

  group('targetPlacement', () {
    test('layout default: grid in the center, Rofi at the top', () {
      expect(
        target(LauncherMode.grid, PositionChoice.layout),
        const PlacementSpec(
          anchor: 'center',
          width: 920,
          height: 640,
          margin: 8,
        ),
      );
      expect(
        target(LauncherMode.rofi, PositionChoice.layout),
        const PlacementSpec(
          anchor: 'center',
          width: 640,
          height: 420,
          margin: 8,
        ),
      );
    });

    test('a fixed position applies to both modes', () {
      expect(
        target(LauncherMode.rofi, PositionChoice.center)!.anchor,
        'center',
      );
      expect(
        target(LauncherMode.grid, PositionChoice.topCenter)!.anchor,
        'topCenter',
      );
    });

    test('keeps the margin and hover setting of the current placement', () {
      const current = PlacementSpec(
        anchor: 'topLeft',
        width: 500,
        height: 500,
        margin: 24,
        hoverTriggerEnabled: false,
      );
      final next = target(
        LauncherMode.grid,
        PositionChoice.layout,
        current: current,
      )!;
      expect(next.margin, 24);
      expect(next.hoverTriggerEnabled, isFalse);
    });

    test('follow brings back the saved placement, or nothing', () {
      expect(target(LauncherMode.rofi, PositionChoice.follow), isNull);
      expect(
        target(LauncherMode.rofi, PositionChoice.follow, original: denial),
        denial,
      );
    });
  });

  group('PlacementPlan', () {
    final grid = target(LauncherMode.grid, PositionChoice.layout)!;

    test('the first change saves Denial placement, then writes', () {
      final plan = PlacementPlan.of(
        current: denial,
        target: grid,
        savedOriginal: null,
        position: PositionChoice.layout,
      );
      expect(plan.write, grid);
      expect(PlacementSpec.decode(plan.saveOriginal!, anchors), denial);
    });

    test('a saved original is never overwritten', () {
      final plan = PlacementPlan.of(
        current: grid,
        target: target(LauncherMode.rofi, PositionChoice.layout),
        savedOriginal: denial,
        position: PositionChoice.layout,
      );
      expect(plan.saveOriginal, isNull);
      expect(plan.write, isNotNull);
    });

    test('nothing to do when the target is already in place', () {
      final plan = PlacementPlan.of(
        current: grid,
        target: grid,
        savedOriginal: null,
        position: PositionChoice.layout,
      );
      expect(plan.write, isNull);
      expect(plan.saveOriginal, isNull);
    });

    test('follow restores without saving anything', () {
      final plan = PlacementPlan.of(
        current: grid,
        target: denial,
        savedOriginal: denial,
        position: PositionChoice.follow,
      );
      expect(plan.write, denial);
      expect(plan.saveOriginal, isNull);
    });
  });

  group('PlacementSpec text', () {
    test('round-trips', () {
      const spec = PlacementSpec(
        anchor: 'topLeft',
        width: 680.5,
        height: 620,
        margin: 12,
        hoverTriggerEnabled: false,
      );
      expect(PlacementSpec.decode(spec.encode(), anchors), spec);
    });

    test('damaged text reads as nothing', () {
      expect(PlacementSpec.decode('', anchors), isNull);
      expect(PlacementSpec.decode('{', anchors), isNull);
      expect(PlacementSpec.decode('[1]', anchors), isNull);
      expect(
        PlacementSpec.decode(
          '{"anchor":"nowhere","width":1,"height":1,"margin":0}',
          anchors,
        ),
        isNull,
      );
      expect(
        PlacementSpec.decode(
          '{"anchor":"center","width":"wide","height":1,"margin":0}',
          anchors,
        ),
        isNull,
      );
    });
  });
}
