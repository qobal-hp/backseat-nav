/// The 196 clip keys every voice pack records.
///
/// A maneuver key such as `turn_left` has three clips:
/// `turn_left_far` (said after a far distance prefix, e.g. "In 1 mile,"),
/// `turn_left_soon` (said after a near prefix, e.g. "In 500 feet,"), and
/// `turn_left_now` (said at the turn, no prefix).
library;

/// Distance prefixes, longest first. Values are in meters.
const Map<String, double> farPrefixes = {
  'dist_2mi': 3218.7,
  'dist_1mi': 1609.3,
  'dist_half_mi': 804.7,
};

const Map<String, double> soonPrefixes = {
  'dist_quarter_mi': 402.3,
  'dist_1000ft': 304.8,
  'dist_500ft': 152.4,
  'dist_200ft': 61.0,
};

/// Maneuvers that have far, soon and now clips.
const List<String> fullManeuvers = [
  'turn_left', 'turn_right', 'turn_slight_left', 'turn_slight_right',
  'turn_sharp_left', 'turn_sharp_right', 'turn_keep_left', 'turn_keep_right',
  'turn_u_turn',
  'fork_left', 'fork_right',
  'merge', 'merge_left', 'merge_right',
  'on_ramp', 'on_ramp_left', 'on_ramp_right', 'on_ramp_slight_left',
  'on_ramp_slight_right', 'on_ramp_sharp_left', 'on_ramp_sharp_right',
  'on_ramp_keep_left', 'on_ramp_keep_right', 'on_ramp_u_turn',
  'off_ramp', 'off_ramp_left', 'off_ramp_right', 'off_ramp_slight_left',
  'off_ramp_slight_right', 'off_ramp_sharp_left', 'off_ramp_sharp_right',
  'off_ramp_keep_left', 'off_ramp_keep_right', 'off_ramp_u_turn',
  'roundabout_enter', 'roundabout_straight', 'roundabout_left',
  'roundabout_right', 'roundabout_slight_left', 'roundabout_slight_right',
  'roundabout_sharp_left', 'roundabout_sharp_right', 'roundabout_u_turn',
  'straight', 'ferry_boat', 'ferry_train',
  'destination', 'destination_left', 'destination_right',
];

/// Maneuvers recorded only as soon + now.
const List<String> soonNowManeuvers = ['roundabout_exit'];

/// Maneuvers recorded only as now.
const List<String> nowOnlyManeuvers = ['name_change'];

const List<String> roundaboutExitNumbers = [
  'roundabout_exit_1', 'roundabout_exit_2', 'roundabout_exit_3',
  'roundabout_exit_4', 'roundabout_exit_5',
];

const List<String> departKeys = [
  'depart_north', 'depart_northeast', 'depart_east', 'depart_southeast',
  'depart_south', 'depart_southwest', 'depart_west', 'depart_northwest',
];

const List<String> eventKeys = [
  'then',
  'route_start', 'continue_on_road', 'reroute', 'reroute_again',
  'faster_route_found', 'switched_faster_route', 'slowdown_still_fastest',
  'traffic_clearing', 'road_closed', 'crash_ahead', 'hazard_ahead',
  'speeding', 'waypoint_arrived', 'waypoint_next', 'route_not_found',
  'gps_lost', 'gps_restored', 'chatter_1', 'chatter_2',
];

const List<String> laneKeys = [
  'lane_left', 'lane_right', 'lane_left_2', 'lane_right_2', 'lane_middle',
  'lane_any',
];

enum Phase { far, soon, now }

String clipKey(String maneuver, Phase phase) => '${maneuver}_${phase.name}';

/// Every key a complete pack contains.
final Set<String> allClipKeys = {
  ...farPrefixes.keys,
  ...soonPrefixes.keys,
  for (final m in fullManeuvers)
    for (final p in Phase.values) clipKey(m, p),
  for (final m in soonNowManeuvers) ...[
    clipKey(m, Phase.soon),
    clipKey(m, Phase.now),
  ],
  for (final m in nowOnlyManeuvers) clipKey(m, Phase.now),
  ...roundaboutExitNumbers,
  ...departKeys,
  ...eventKeys,
  ...laneKeys,
};

bool hasPhase(String maneuver, Phase phase) =>
    allClipKeys.contains(clipKey(maneuver, phase));
