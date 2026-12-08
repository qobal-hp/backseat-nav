import 'package:backseat/nav/maneuver_map.dart';
import 'package:backseat/voice/clip_keys.dart';
import 'package:backseat/voice/fallback_text.dart';
import 'package:backseat/voice/guidance_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recorded_keys.dart';

const mph = 0.44704;

/// Drives toward one maneuver at a steady speed, one tick per second.
List<Announcement> drive(
  GuidancePlanner p, {
  required String maneuver,
  required double from,
  required double speedMph,
  int step = 1,
  StepView? next,
  double? gap,
  int? exit,
  String? lane,
}) {
  final out = <Announcement>[];
  final v = speedMph * mph;
  for (var d = from; d >= 0; d -= v) {
    out.addAll(p.update(GuidanceTick(
      current: StepView(
          stepNumber: step,
          maneuver: maneuver,
          roundaboutExit: exit,
          laneKey: lane),
      distanceToStepMeters: d,
      speedMps: v,
      next: next,
      nextStepLengthMeters: gap,
    )));
  }
  return out;
}

void main() {
  group('clip keys', () {
    test('schema is exactly the 196 recorded clips', () {
      expect(allClipKeys.length, 196);
      expect(allClipKeys, equals(recordedKeys.toSet()));
    });

    test('every clip has Standard voice text', () {
      final missing = allClipKeys.where((k) => fallbackText(k) == null);
      expect(missing, isEmpty);
    });

    test('fallback sentence reads naturally', () {
      expect(fallbackSentence(['dist_1mi', 'turn_left_far']),
          'In 1 mile, turn left.');
      expect(fallbackSentence(['turn_right_now', 'then', 'turn_left_far']),
          'Turn right. Then turn left.');
    });
  });

  group('planner', () {
    test('city turn at 30 mph: half mile, 500 feet, then the turn', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'turn_left', from: 1200, speedMph: 30);
      expect(a.map((e) => e.keys).toList(), [
        ['dist_half_mi', 'turn_left_far'],
        ['dist_500ft', 'turn_left_soon'],
        ['turn_left_now'],
      ]);
      expect(a.last.priority, Priority.now);
    });

    test('highway exit at 65 mph: far at 1 mile, soon at a quarter mile', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'off_ramp_right', from: 6000, speedMph: 65);
      expect(a.map((e) => e.keys).toList(), [
        ['dist_1mi', 'off_ramp_right_far'],
        ['dist_quarter_mi', 'off_ramp_right_soon'],
        ['off_ramp_right_now'],
      ]);
    });

    test('far line is said when the distance matches the words', () {
      final p = GuidancePlanner();
      final v = 65 * mph;
      double? saidAt;
      for (var d = 6000.0; d >= 0; d -= v) {
        final out = p.update(GuidanceTick(
            current: const StepView(stepNumber: 1, maneuver: 'turn_right'),
            distanceToStepMeters: d,
            speedMps: v));
        if (out.isNotEmpty && out.first.keys.first == 'dist_1mi') saidAt = d;
      }
      expect(saidAt, isNotNull);
      expect(saidAt!, inInclusiveRange(1609.3 * 0.8, 1609.3));
    });

    test('nothing repeats within a step', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'turn_right', from: 3000, speedMph: 40);
      final flat = a.expand((e) => e.keys).toList();
      expect(flat.where((k) => k == 'turn_right_now').length, 1);
      expect(flat.where((k) => k.startsWith('dist_')).length,
          lessThanOrEqualTo(2));
    });

    test('a step that starts inside the far window does not guess a distance',
        () {
      final a = drive(GuidancePlanner(),
          maneuver: 'turn_right', from: 400, speedMph: 25);
      expect(a.first.keys, ['dist_500ft', 'turn_right_soon']);
    });

    test('back-to-back turns chain with "then" and skip the next far/soon', () {
      final p = GuidancePlanner();
      final first = drive(p,
          maneuver: 'turn_right',
          from: 400,
          speedMph: 25,
          step: 1,
          next: const StepView(stepNumber: 2, maneuver: 'turn_left'),
          gap: 80);
      expect(first.last.keys, ['turn_right_now', 'then', 'turn_left_far']);
      final second =
          drive(p, maneuver: 'turn_left', from: 80, speedMph: 25, step: 2);
      expect(second.map((e) => e.keys).toList(), [
        ['turn_left_now'],
      ]);
    });

    test('roundabout adds the exit number', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'roundabout_left', from: 600, speedMph: 25, exit: 3);
      expect(a.first.keys.last, 'roundabout_exit_3');
      expect(a.last.keys, ['roundabout_left_now', 'roundabout_exit_3']);
    });

    test('lane advice follows the soon line', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'turn_left', from: 600, speedMph: 30, lane: 'lane_left_2');
      expect(a.first.keys, ['dist_500ft', 'turn_left_soon', 'lane_left_2']);
    });

    test('roundabout exit and name change only use the clips they have', () {
      final a = drive(GuidancePlanner(),
          maneuver: 'name_change', from: 3000, speedMph: 50);
      expect(a.map((e) => e.keys).toList(), [
        ['name_change_now'],
      ]);
      final b = drive(GuidancePlanner(),
          maneuver: 'roundabout_exit', from: 3000, speedMph: 25);
      expect(b.expand((e) => e.keys).where((k) => k.endsWith('_far')), isEmpty);
    });

    test('long new step says continue_on_road', () {
      final p = GuidancePlanner();
      drive(p, maneuver: 'turn_left', from: 200, speedMph: 30, step: 1);
      final out = p.update(const GuidanceTick(
          current: StepView(stepNumber: 2, maneuver: 'off_ramp'),
          distanceToStepMeters: 20000,
          speedMps: 30));
      expect(out.single.keys, ['continue_on_road']);
    });

    test('every key the planner emits exists in a pack', () {
      final emitted = <String>{};
      for (final m in fullManeuvers) {
        for (final speed in [15.0, 35.0, 70.0]) {
          emitted.addAll(drive(GuidancePlanner(),
                  maneuver: m, from: 5000, speedMph: speed, exit: 2,
                  lane: 'lane_right')
              .expand((e) => e.keys));
        }
      }
      expect(emitted.difference(allClipKeys), isEmpty);
    });
  });

  group('maneuver map', () {
    test('lanes', () {
      expect(laneKeyFromFlags([true, false, false]), 'lane_left');
      expect(laneKeyFromFlags([false, false, true]), 'lane_right');
      expect(laneKeyFromFlags([true, true, false, false]), 'lane_left_2');
      expect(laneKeyFromFlags([false, false, true, true]), 'lane_right_2');
      expect(laneKeyFromFlags([false, true, false]), 'lane_middle');
      expect(laneKeyFromFlags([true, true, true]), 'lane_any');
      expect(laneKeyFromFlags([true]), isNull);
    });

    test('compass', () {
      expect(departKeyForBearing(0), 'depart_north');
      expect(departKeyForBearing(350), 'depart_north');
      expect(departKeyForBearing(44), 'depart_northeast');
      expect(departKeyForBearing(90), 'depart_east');
      expect(departKeyForBearing(200), 'depart_south');
      expect(departKeyForBearing(300), 'depart_northwest');
    });
  });
}
