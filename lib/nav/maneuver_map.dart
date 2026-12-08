import 'dart:math' as math;

import 'package:google_navigation_flutter/google_navigation_flutter.dart';

import '../voice/guidance_planner.dart';

/// Navigation SDK maneuver → base clip key. Clockwise and counterclockwise
/// variants share one clip; the driver does not need to hear the difference.
String? maneuverKey(Maneuver m) {
  switch (m) {
    case Maneuver.turnLeft:
      return 'turn_left';
    case Maneuver.turnRight:
      return 'turn_right';
    case Maneuver.turnSlightLeft:
      return 'turn_slight_left';
    case Maneuver.turnSlightRight:
      return 'turn_slight_right';
    case Maneuver.turnSharpLeft:
      return 'turn_sharp_left';
    case Maneuver.turnSharpRight:
      return 'turn_sharp_right';
    case Maneuver.turnKeepLeft:
      return 'turn_keep_left';
    case Maneuver.turnKeepRight:
      return 'turn_keep_right';
    case Maneuver.turnUTurnClockwise:
    case Maneuver.turnUTurnCounterclockwise:
      return 'turn_u_turn';
    case Maneuver.forkLeft:
      return 'fork_left';
    case Maneuver.forkRight:
      return 'fork_right';
    case Maneuver.mergeLeft:
      return 'merge_left';
    case Maneuver.mergeRight:
      return 'merge_right';
    case Maneuver.mergeUnspecified:
      return 'merge';
    case Maneuver.onRampUnspecified:
      return 'on_ramp';
    case Maneuver.onRampLeft:
      return 'on_ramp_left';
    case Maneuver.onRampRight:
      return 'on_ramp_right';
    case Maneuver.onRampSlightLeft:
      return 'on_ramp_slight_left';
    case Maneuver.onRampSlightRight:
      return 'on_ramp_slight_right';
    case Maneuver.onRampSharpLeft:
      return 'on_ramp_sharp_left';
    case Maneuver.onRampSharpRight:
      return 'on_ramp_sharp_right';
    case Maneuver.onRampKeepLeft:
      return 'on_ramp_keep_left';
    case Maneuver.onRampKeepRight:
      return 'on_ramp_keep_right';
    case Maneuver.onRampUTurnClockwise:
    case Maneuver.onRampUTurnCounterclockwise:
      return 'on_ramp_u_turn';
    case Maneuver.offRampUnspecified:
      return 'off_ramp';
    case Maneuver.offRampLeft:
      return 'off_ramp_left';
    case Maneuver.offRampRight:
      return 'off_ramp_right';
    case Maneuver.offRampSlightLeft:
      return 'off_ramp_slight_left';
    case Maneuver.offRampSlightRight:
      return 'off_ramp_slight_right';
    case Maneuver.offRampSharpLeft:
      return 'off_ramp_sharp_left';
    case Maneuver.offRampSharpRight:
      return 'off_ramp_sharp_right';
    case Maneuver.offRampKeepLeft:
      return 'off_ramp_keep_left';
    case Maneuver.offRampKeepRight:
      return 'off_ramp_keep_right';
    case Maneuver.offRampUTurnClockwise:
    case Maneuver.offRampUTurnCounterclockwise:
      return 'off_ramp_u_turn';
    case Maneuver.roundaboutClockwise:
    case Maneuver.roundaboutCounterclockwise:
      return 'roundabout_enter';
    case Maneuver.roundaboutStraightClockwise:
    case Maneuver.roundaboutStraightCounterclockwise:
      return 'roundabout_straight';
    case Maneuver.roundaboutLeftClockwise:
    case Maneuver.roundaboutLeftCounterclockwise:
      return 'roundabout_left';
    case Maneuver.roundaboutRightClockwise:
    case Maneuver.roundaboutRightCounterclockwise:
      return 'roundabout_right';
    case Maneuver.roundaboutSlightLeftClockwise:
    case Maneuver.roundaboutSlightLeftCounterclockwise:
      return 'roundabout_slight_left';
    case Maneuver.roundaboutSlightRightClockwise:
    case Maneuver.roundaboutSlightRightCounterclockwise:
      return 'roundabout_slight_right';
    case Maneuver.roundaboutSharpLeftClockwise:
    case Maneuver.roundaboutSharpLeftCounterclockwise:
      return 'roundabout_sharp_left';
    case Maneuver.roundaboutSharpRightClockwise:
    case Maneuver.roundaboutSharpRightCounterclockwise:
      return 'roundabout_sharp_right';
    case Maneuver.roundaboutUTurnClockwise:
    case Maneuver.roundaboutUTurnCounterclockwise:
      return 'roundabout_u_turn';
    case Maneuver.roundaboutExitClockwise:
    case Maneuver.roundaboutExitCounterclockwise:
      return 'roundabout_exit';
    case Maneuver.straight:
      return 'straight';
    case Maneuver.ferryBoat:
      return 'ferry_boat';
    case Maneuver.ferryTrain:
      return 'ferry_train';
    case Maneuver.destination:
      return 'destination';
    case Maneuver.destinationLeft:
      return 'destination_left';
    case Maneuver.destinationRight:
      return 'destination_right';
    case Maneuver.nameChange:
      return 'name_change';
    case Maneuver.depart:
    case Maneuver.unknown:
      return null;
  }
}

/// Lane advice from the SDK's lane list (ordered left to right).
String? laneKey(List<Lane>? lanes) =>
    laneKeyFromFlags(lanes?.map((l) => l.laneDirections.any((d) => d.isRecommended)).toList());

/// Pure version for tests: one bool per lane, left to right.
String? laneKeyFromFlags(List<bool>? ok) {
  if (ok == null || ok.length < 2) return null;
  final good = [for (var i = 0; i < ok.length; i++) if (ok[i]) i];
  if (good.isEmpty) return null;
  final n = ok.length;
  if (good.length == n) return 'lane_any';
  bool isRun(int from, int count) =>
      good.length == count && good.first == from && good.last == from + count - 1;
  if (isRun(0, 1)) return 'lane_left';
  if (isRun(n - 1, 1)) return 'lane_right';
  if (isRun(0, 2)) return 'lane_left_2';
  if (isRun(n - 2, 2)) return 'lane_right_2';
  if (good.length == 1) return 'lane_middle';
  return null;
}

StepView stepView(StepInfo s) => StepView(
      stepNumber: s.stepNumber ?? -1,
      maneuver: maneuverKey(s.maneuver),
      roundaboutExit: s.roundaboutTurnNumber,
      laneKey: laneKey(s.lanes),
    );

/// Compass clip for the first leg, from two points on the route.
String departKey(LatLng a, LatLng b) {
  final lat1 = a.latitude * math.pi / 180;
  final lat2 = b.latitude * math.pi / 180;
  final dLon = (b.longitude - a.longitude) * math.pi / 180;
  final y = math.sin(dLon) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  final bearing = (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  return departKeyForBearing(bearing);
}

String departKeyForBearing(double bearing) {
  const names = [
    'north', 'northeast', 'east', 'southeast',
    'south', 'southwest', 'west', 'northwest',
  ];
  return 'depart_${names[((bearing + 22.5) % 360 ~/ 45)]}';
}
