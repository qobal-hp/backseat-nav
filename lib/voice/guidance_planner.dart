import 'dart:math' as math;

import 'clip_keys.dart';

/// One maneuver as the planner sees it. Built from the Navigation SDK's
/// StepInfo by the nav layer, so this file has no plugin dependency and can be
/// unit-tested on its own.
class StepView {
  const StepView({
    required this.stepNumber,
    required this.maneuver,
    this.roundaboutExit,
    this.laneKey,
  });

  final int stepNumber;

  /// Base clip key such as `turn_left`, or null when there is nothing to say.
  final String? maneuver;

  /// 1-based exit number for roundabout maneuvers.
  final int? roundaboutExit;

  /// One of [laneKeys], or null when no lane advice applies.
  final String? laneKey;
}

class GuidanceTick {
  const GuidanceTick({
    required this.current,
    required this.distanceToStepMeters,
    required this.speedMps,
    this.next,
    this.nextStepLengthMeters,
  });

  final StepView current;
  final double distanceToStepMeters;
  final double speedMps;
  final StepView? next;

  /// Distance from the current maneuver to the next one.
  final double? nextStepLengthMeters;
}

enum Priority { info, soon, now }

class Announcement {
  const Announcement(this.keys, this.priority, {this.tail});

  final List<String> keys;
  final Priority priority;

  /// Spoken by the phone's voice after the clips, e.g. the road or exit
  /// name, which no pre-recorded pack can know.
  final String? tail;

  @override
  String toString() => 'Announcement(${keys.join(' + ')}, ${priority.name})';
}

/// Decides which clips to play as the driver approaches each maneuver.
///
/// Per step it says at most one far line ("In 1 mile, you'll be turning
/// left."), one soon line ("In 500 feet, turn left."), and one now line
/// ("Left turn now!"). Far and soon fire when the distance crosses a
/// prefix that matches what the clip says, so "In 1 mile" is said at 1 mile.
class GuidancePlanner {
  int? _step;
  bool _farDone = false;
  bool _soonDone = false;
  bool _nowDone = false;
  int? _chainedStep;
  bool _firstStepSeen = false;

  /// Long stretches get a "stay on this road" line when a new step begins.
  static const double continueThresholdMeters = 8046.7; // 5 miles

  void reset() {
    _step = null;
    _farDone = _soonDone = _nowDone = false;
    _chainedStep = null;
    _firstStepSeen = false;
  }

  static double nowTrigger(double speed) => math.max(25.0, speed * 3);

  static double soonTrigger(double speed) =>
      (speed * 15).clamp(90, 450).toDouble();

  static double farTrigger(double speed) =>
      (speed * 75).clamp(805, 3220).toDouble();

  List<Announcement> update(GuidanceTick t) {
    final out = <Announcement>[];
    final step = t.current;
    final d = t.distanceToStepMeters;
    final speed = math.max(0.0, t.speedMps);

    if (step.stepNumber != _step) {
      _step = step.stepNumber;
      _nowDone = false;
      final chained = _chainedStep == step.stepNumber;
      _farDone = chained;
      _soonDone = chained;
      _chainedStep = null;
      if (_firstStepSeen && d > continueThresholdMeters) {
        out.add(const Announcement(['continue_on_road'], Priority.info));
      }
      _firstStepSeen = true;
    }

    final m = step.maneuver;
    if (m == null || _nowDone) return out;

    final nowAt = nowTrigger(speed);

    // NOW
    if (d <= nowAt) {
      _nowDone = _soonDone = _farDone = true;
      if (!hasPhase(m, Phase.now)) return out;
      final keys = <String>[clipKey(m, Phase.now), ..._exitNumber(step)];
      final next = t.next;
      final gap = t.nextStepLengthMeters;
      if (next != null &&
          next.maneuver != null &&
          gap != null &&
          gap <= math.max(150.0, speed * 10) &&
          hasPhase(next.maneuver!, Phase.far)) {
        keys..add('then')..add(clipKey(next.maneuver!, Phase.far));
        _chainedStep = next.stepNumber;
      }
      out.add(Announcement(keys, Priority.now));
      return out;
    }

    // SOON
    if (!_soonDone && hasPhase(m, Phase.soon)) {
      final prefix = _pickPrefix(soonPrefixes, d, soonTrigger(speed),
          minDistance: nowAt * 1.5, lateOk: true);
      if (prefix != null) {
        _soonDone = _farDone = true;
        out.add(Announcement([
          prefix,
          clipKey(m, Phase.soon),
          ..._exitNumber(step),
          if (step.laneKey != null && step.laneKey != 'lane_any') step.laneKey!,
        ], Priority.soon));
        return out;
      }
    }

    // FAR
    if (!_farDone && hasPhase(m, Phase.far)) {
      final prefix = _pickPrefix(farPrefixes, d, farTrigger(speed),
          minDistance: soonTrigger(speed) + 150, lateOk: false);
      if (prefix != null) {
        _farDone = true;
        out.add(Announcement([prefix, clipKey(m, Phase.far)], Priority.info));
      }
    }
    return out;
  }

  /// Returns the prefix to say now, or null to stay quiet.
  ///
  /// Normal case: the prefix the distance has just crossed. Late case (the
  /// step began between prefixes): with [lateOk] the prefix closest to the
  /// real distance, otherwise stay quiet rather than say a wrong distance.
  String? _pickPrefix(Map<String, double> prefixes, double d, double trigger,
      {required double minDistance, required bool lateOk}) {
    if (d <= minDistance) return null;
    final eligible = prefixes.entries
        .where((e) => e.value <= trigger + 1 && e.value > minDistance)
        .toList();
    if (eligible.isEmpty) return null;
    final largest = eligible.first; // maps are ordered longest first
    if (d > largest.value) return null; // not there yet
    // Crossed one of them: use the one we are just under.
    for (final e in eligible.reversed) {
      if (d <= e.value && d >= e.value * 0.8) return e.key;
    }
    if (!lateOk) return null;
    // Inside the window but between prefixes: nearest wins.
    eligible.sort((a, b) =>
        (a.value - d).abs().compareTo((b.value - d).abs()));
    return eligible.first.key;
  }

  List<String> _exitNumber(StepView s) {
    final m = s.maneuver;
    final n = s.roundaboutExit;
    if (m == null || n == null || n < 1 || n > 5) return const [];
    if (!m.startsWith('roundabout_') || m == 'roundabout_exit') return const [];
    return ['roundabout_exit_$n'];
  }
}
