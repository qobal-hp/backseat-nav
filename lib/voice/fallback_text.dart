/// Plain English for every clip key, used by the built-in Standard voice
/// (device text-to-speech) and when a pack is missing a clip.
library;

const Map<String, String> _prefixText = {
  'dist_2mi': 'In 2 miles,',
  'dist_1mi': 'In 1 mile,',
  'dist_half_mi': 'In half a mile,',
  'dist_quarter_mi': 'In a quarter mile,',
  'dist_1000ft': 'In 1000 feet,',
  'dist_500ft': 'In 500 feet,',
  'dist_200ft': 'In 200 feet,',
};

const Map<String, String> _maneuverText = {
  'turn_left': 'turn left',
  'turn_right': 'turn right',
  'turn_slight_left': 'turn slightly left',
  'turn_slight_right': 'turn slightly right',
  'turn_sharp_left': 'make a sharp left',
  'turn_sharp_right': 'make a sharp right',
  'turn_keep_left': 'keep left',
  'turn_keep_right': 'keep right',
  'turn_u_turn': 'make a U-turn',
  'fork_left': 'keep left at the fork',
  'fork_right': 'keep right at the fork',
  'merge': 'merge',
  'merge_left': 'merge left',
  'merge_right': 'merge right',
  'on_ramp': 'take the ramp',
  'on_ramp_left': 'take the ramp on the left',
  'on_ramp_right': 'take the ramp on the right',
  'on_ramp_slight_left': 'take the ramp slightly left',
  'on_ramp_slight_right': 'take the ramp slightly right',
  'on_ramp_sharp_left': 'take the sharp left ramp',
  'on_ramp_sharp_right': 'take the sharp right ramp',
  'on_ramp_keep_left': 'keep left to take the ramp',
  'on_ramp_keep_right': 'keep right to take the ramp',
  'on_ramp_u_turn': 'make a U-turn onto the ramp',
  'off_ramp': 'take the exit',
  'off_ramp_left': 'take the exit on the left',
  'off_ramp_right': 'take the exit on the right',
  'off_ramp_slight_left': 'take the exit slightly left',
  'off_ramp_slight_right': 'take the exit slightly right',
  'off_ramp_sharp_left': 'take the sharp left exit',
  'off_ramp_sharp_right': 'take the sharp right exit',
  'off_ramp_keep_left': 'keep left to take the exit',
  'off_ramp_keep_right': 'keep right to take the exit',
  'off_ramp_u_turn': 'take the exit and make a U-turn',
  'roundabout_enter': 'enter the roundabout',
  'roundabout_straight': 'go straight through the roundabout',
  'roundabout_left': 'turn left at the roundabout',
  'roundabout_right': 'turn right at the roundabout',
  'roundabout_slight_left': 'bear left at the roundabout',
  'roundabout_slight_right': 'bear right at the roundabout',
  'roundabout_sharp_left': 'take a sharp left at the roundabout',
  'roundabout_sharp_right': 'take a sharp right at the roundabout',
  'roundabout_u_turn': 'make a U-turn at the roundabout',
  'roundabout_exit': 'exit the roundabout',
  'straight': 'continue straight',
  'ferry_boat': 'take the ferry',
  'ferry_train': 'take the car train',
  'destination': 'arrive at your destination',
  'destination_left': 'your destination is on the left',
  'destination_right': 'your destination is on the right',
  'name_change': 'continue on the road ahead',
};

const Map<String, String> _otherText = {
  'then': 'Then',
  'roundabout_exit_1': 'Take the first exit.',
  'roundabout_exit_2': 'Take the second exit.',
  'roundabout_exit_3': 'Take the third exit.',
  'roundabout_exit_4': 'Take the fourth exit.',
  'roundabout_exit_5': 'Take the fifth exit.',
  'depart_north': 'Head north.',
  'depart_northeast': 'Head northeast.',
  'depart_east': 'Head east.',
  'depart_southeast': 'Head southeast.',
  'depart_south': 'Head south.',
  'depart_southwest': 'Head southwest.',
  'depart_west': 'Head west.',
  'depart_northwest': 'Head northwest.',
  'route_start': "Let's go.",
  'continue_on_road': 'Continue on this road for a while.',
  'reroute': 'Rerouting.',
  'reroute_again': 'Rerouting again.',
  'faster_route_found': 'A faster route is available.',
  'switched_faster_route': 'Switched to a faster route.',
  'slowdown_still_fastest':
      'There is a slowdown ahead. You are still on the fastest route.',
  'traffic_clearing': 'Traffic is clearing.',
  'road_closed': 'The road ahead is closed. Rerouting.',
  'crash_ahead': 'Crash reported ahead.',
  'hazard_ahead': 'Hazard reported ahead.',
  'speeding': 'You are over the speed limit.',
  'waypoint_arrived': 'You have arrived at your stop.',
  'waypoint_next': 'Heading to your next stop.',
  'route_not_found': "Sorry, I couldn't find a route there.",
  'gps_lost': 'GPS signal lost.',
  'gps_restored': 'GPS signal is back.',
  'chatter_1': 'Still a way to go.',
  'chatter_2': 'Doing great. Stay alert.',
  'lane_left': 'Use the left lane.',
  'lane_right': 'Use the right lane.',
  'lane_left_2': 'Use the left two lanes.',
  'lane_right_2': 'Use the right two lanes.',
  'lane_middle': 'Use the middle lane.',
  'lane_any': 'Any lane is fine.',
};

/// Text for one clip key, or null if the key is unknown.
String? fallbackText(String key) {
  final prefix = _prefixText[key];
  if (prefix != null) return prefix;
  final other = _otherText[key];
  if (other != null) return other;
  for (final phase in const ['_far', '_soon', '_now']) {
    if (!key.endsWith(phase)) continue;
    final base = _maneuverText[key.substring(0, key.length - phase.length)];
    if (base == null) return null;
    if (phase == '_now') return '${base[0].toUpperCase()}${base.substring(1)}.';
    return '$base.';
  }
  return null;
}

/// Joins a clip sequence into one sentence for text-to-speech.
String fallbackSentence(List<String> keys) =>
    keys.map(fallbackText).whereType<String>().join(' ');
