import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

import '../voice/guidance_planner.dart';
import '../voice/voice_player.dart';
import 'maneuver_map.dart';

enum NavPhase { idle, starting, routing, guiding, arrived }

/// Owns the Navigation SDK session. The SDK computes the route and the
/// turn-by-turn feed with its own voice muted; this class turns that feed into
/// character clips.
class NavSession extends ChangeNotifier {
  NavSession(this.voice);

  final VoicePlayer voice;
  final GuidancePlanner _planner = GuidancePlanner();
  final List<StreamSubscription<dynamic>> _subs = [];

  NavPhase phase = NavPhase.idle;
  String? error;
  NavInfo? info;

  /// Road-snapped position, heading and speed, for the vehicle marker.
  final ValueNotifier<LatLng?> position = ValueNotifier(null);
  double bearing = 0;
  double speedMps = 0;

  LatLng? _lastPos;
  DateTime? _lastPosAt;
  DateTime? _lastReroute;
  DateTime? _lastSpeeding;
  DateTime _lastSpoke = DateTime.now();
  DateTime? _lastChatter;
  int _chatterIndex = 0;
  bool _gpsLost = false;
  bool _saidArrival = false;
  Timer? _chatterTimer;
  bool _ready = false;

  void _set(NavPhase p, {String? err}) {
    phase = p;
    error = err;
    notifyListeners();
  }

  /// Location permission, Google's driver terms, and the SDK session.
  Future<bool> ensureReady() async {
    if (_ready) return true;
    _set(NavPhase.starting);
    // On iOS the app asks for location natively at launch (AppDelegate).
    final perm = Platform.isIOS
        ? PermissionStatus.granted
        : await Permission.locationWhenInUse.request();
    if (!perm.isGranted) {
      _set(NavPhase.idle, err: 'Location permission is needed to navigate.');
      return false;
    }
    if (!await GoogleMapsNavigator.areTermsAccepted()) {
      final ok = await GoogleMapsNavigator.showTermsAndConditionsDialog(
          'Backseat', 'Backseat');
      if (!ok) {
        _set(NavPhase.idle, err: 'The navigation terms must be accepted.');
        return false;
      }
    }
    await GoogleMapsNavigator.initializeNavigationSession();
    // Google's own voice stays silent; ours does the talking.
    await GoogleMapsNavigator.setAudioGuidance(NavigationAudioGuidanceSettings(
      guidanceType: NavigationAudioGuidanceType.silent,
      isVibrationEnabled: false,
    ));
    await _listen();
    _ready = true;
    _set(NavPhase.idle);
    return true;
  }

  Future<void> _listen() async {
    _subs.add(GoogleMapsNavigator.setNavInfoListener(_onNavInfo,
        numNextStepsToPreview: 2));
    _subs.add(GoogleMapsNavigator.setOnReroutingListener(_onReroute));
    _subs.add(GoogleMapsNavigator.setOnArrivalListener(_onArrival));
    _subs.add(GoogleMapsNavigator.setSpeedingUpdatedListener(_onSpeeding));
    _subs.add(await GoogleMapsNavigator.setRoadSnappedLocationUpdatedListener(
        (e) => _onLocation(e.location)));
    _subs.add(await GoogleMapsNavigator.setOnGpsAvailabilityChangeListener(
        _onGps));
  }

  void _say(List<String> keys, Priority p, {String? tail}) {
    _lastSpoke = DateTime.now();
    voice.say(Announcement(keys, p, tail: tail));
  }

  static const readRoadNames = false;

  /// Step whose road name has been read out, so it is said once per turn.
  int? _namedStep;
  DateTime? _lastHazard;

  /// Google shows a hazard or traffic report on the map (e.g. "Low
  /// visibility ahead"); the character warns out loud too.
  void promptShown() {
    if (phase != NavPhase.guiding) return;
    final now = DateTime.now();
    if (_lastHazard != null &&
        now.difference(_lastHazard!) < const Duration(minutes: 1)) {
      return;
    }
    _lastHazard = now;
    _say(const ['hazard_ahead'], Priority.soon);
  }

  /// "Exit 15B. I-680 North toward Sacramento", read by the phone voice.
  static String? roadText(StepInfo s) {
    String clean(String t) => t
        .replaceAllMapped(RegExp(r'\bI-(\d+)'), (m) => 'Interstate ${m[1]}')
        .replaceAllMapped(RegExp(r'\b(US|CA|SR)-(\d+)'),
            (m) => '${m[1] == 'US' ? 'U.S.' : 'Highway'} ${m[2]}')
        .replaceAll(RegExp(r'\bN\b'), 'North')
        .replaceAll(RegExp(r'\bS\b'), 'South')
        .replaceAll(RegExp(r'\bE\b'), 'East')
        .replaceAll(RegExp(r'\bW\b'), 'West')
        .replaceAll('/', ' and ');
    final ins = s.fullInstructions?.trim();
    if (ins != null && ins.isNotEmpty) {
      final exit = s.exitNumber;
      final body = clean(ins);
      return exit != null && exit.isNotEmpty && !ins.contains(exit)
          ? 'Exit $exit. $body'
          : body;
    }
    final road = s.fullRoadName?.trim();
    return road == null || road.isEmpty ? null : 'Onto ${clean(road)}';
  }

  Future<NavigationRouteStatus> routeTo(LatLng destination,
      {bool simulate = false}) async {
    if (!await ensureReady()) return NavigationRouteStatus.locationUnavailable;
    _set(NavPhase.routing);
    _planner.reset();
    _namedStep = null;
    _saidArrival = false;
    _lastReroute = null;

    if (simulate && position.value == null) {
      // A fixed start so the simulator works on a desk.
      await GoogleMapsNavigator.simulator.setUserLocation(const LatLng(
          latitude: 37.8716, longitude: -122.2727)); // Berkeley
    }

    final status = await GoogleMapsNavigator.setDestinations(Destinations(
      waypoints: [
        NavigationWaypoint.withLatLngTarget(
            title: 'Destination', target: destination),
      ],
      displayOptions: NavigationDisplayOptions(showDestinationMarkers: true),
    ));
    if (status != NavigationRouteStatus.statusOk) {
      if (status == NavigationRouteStatus.routeNotFound) {
        _say(const ['route_not_found'], Priority.now);
      }
      _set(NavPhase.idle, err: _statusMessage(status));
      return status;
    }

    await GoogleMapsNavigator.startGuidance();
    if (simulate) {
      await GoogleMapsNavigator.simulator.simulateLocationsAlongExistingRoute();
    }
    final opening = <String>['route_start'];
    final seg = await GoogleMapsNavigator.getCurrentRouteSegment();
    final pts = seg?.latLngs?.whereType<LatLng>().toList() ?? const [];
    if (pts.length >= 2) opening.add(departKey(pts[0], pts[1]));
    _say(opening, Priority.soon);

    _chatterTimer?.cancel();
    _chatterTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _maybeChatter());
    _set(NavPhase.guiding);
    return status;
  }

  Future<void> stop() async {
    _chatterTimer?.cancel();
    if (_ready) {
      await GoogleMapsNavigator.stopGuidance();
      await GoogleMapsNavigator.clearDestinations();
      await GoogleMapsNavigator.simulator.removeUserLocation();
    }
    info = null;
    _set(NavPhase.idle);
  }

  void _onNavInfo(NavInfoEvent e) {
    final i = e.navInfo;
    info = i;
    notifyListeners();
    if (phase != NavPhase.guiding || i.navState != NavState.enroute) return;
    final step = i.currentStep;
    final d = i.distanceToCurrentStepMeters;
    if (step == null || d == null) return;
    final next = i.remainingSteps.isNotEmpty ? i.remainingSteps.first : null;
    final out = _planner.update(GuidanceTick(
      current: stepView(step),
      distanceToStepMeters: d.toDouble(),
      speedMps: speedMps,
      next: next == null ? null : stepView(next),
      nextStepLengthMeters: next?.distanceFromPrevStepMeters?.toDouble(),
    ));
    for (final a in out) {
      if (a.keys.any((k) => k.startsWith('destination') && k.endsWith('_now'))) {
        _saidArrival = true;
      }
      String? tail;
      final n = step.stepNumber;
      // Road names by the phone voice are off for now (mixed voices felt
      // odd); flip [readRoadNames] to bring them back.
      if (readRoadNames &&
          a.priority != Priority.now &&
          n != null &&
          n != _namedStep &&
          !a.keys.any((k) => k.startsWith('destination'))) {
        tail = roadText(step);
        if (tail != null) _namedStep = n;
      }
      _say(a.keys, a.priority, tail: tail);
    }
  }

  void _onReroute() {
    final now = DateTime.now();
    final again = _lastReroute != null &&
        now.difference(_lastReroute!) < const Duration(minutes: 2);
    _lastReroute = now;
    _planner.reset();
    _say([again ? 'reroute_again' : 'reroute'], Priority.soon);
  }

  void _onArrival(OnArrivalEvent e) {
    if (!_saidArrival) _say(const ['destination_now'], Priority.now);
    _saidArrival = true;
    _chatterTimer?.cancel();
    unawaited(GoogleMapsNavigator.stopGuidance());
    unawaited(GoogleMapsNavigator.simulator.removeUserLocation());
    _set(NavPhase.arrived);
  }

  void _onSpeeding(SpeedingUpdatedEvent e) {
    if (e.severity != SpeedAlertSeverity.major) return;
    final now = DateTime.now();
    if (_lastSpeeding != null &&
        now.difference(_lastSpeeding!) < const Duration(minutes: 2)) {
      return;
    }
    _lastSpeeding = now;
    _say(const ['speeding'], Priority.soon);
  }

  void _onGps(GpsAvailabilityChangeEvent e) {
    if (phase != NavPhase.guiding) return;
    if (e.isGpsLost && !_gpsLost) {
      _gpsLost = true;
      _say(const ['gps_lost'], Priority.soon);
    } else if (!e.isGpsLost && _gpsLost) {
      _gpsLost = false;
      _say(const ['gps_restored'], Priority.info);
    }
  }

  void _onLocation(LatLng p) {
    final now = DateTime.now();
    final last = _lastPos;
    final lastAt = _lastPosAt;
    if (last != null && lastAt != null) {
      final dt = now.difference(lastAt).inMilliseconds / 1000;
      final dist = _meters(last, p);
      if (dt > 0.2) {
        final v = dist / dt;
        speedMps = speedMps * 0.6 + v * 0.4; // smooth GPS jitter
      }
      if (dist > 2) bearing = _bearing(last, p);
    }
    _lastPos = p;
    _lastPosAt = now;
    position.value = p;
  }

  /// A joke on long quiet stretches: after 12 quiet minutes, at most every 20.
  void _maybeChatter() {
    if (phase != NavPhase.guiding) return;
    final now = DateTime.now();
    if (now.difference(_lastSpoke) < const Duration(minutes: 12)) return;
    if (_lastChatter != null &&
        now.difference(_lastChatter!) < const Duration(minutes: 20)) {
      return;
    }
    _lastChatter = now;
    _say(['chatter_${_chatterIndex % 2 + 1}'], Priority.info);
    _chatterIndex++;
  }

  static String _statusMessage(NavigationRouteStatus s) {
    switch (s) {
      case NavigationRouteStatus.routeNotFound:
        return 'No route found to that spot.';
      case NavigationRouteStatus.networkError:
        return 'No connection. Check your data and try again.';
      case NavigationRouteStatus.quotaExceeded:
        return 'Route limit reached for today.';
      case NavigationRouteStatus.apiKeyNotAuthorized:
        return 'The Maps API key is missing or not allowed for Navigation.';
      case NavigationRouteStatus.locationUnavailable:
        return 'Waiting for your location.';
      default:
        return 'Could not start the route (${s.name}).';
    }
  }

  static double _meters(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final la1 = a.latitude * math.pi / 180;
    final la2 = b.latitude * math.pi / 180;
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(la1) * math.cos(la2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(h)));
  }

  static double _bearing(LatLng a, LatLng b) {
    final la1 = a.latitude * math.pi / 180;
    final la2 = b.latitude * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(la2);
    final x = math.cos(la1) * math.sin(la2) -
        math.sin(la1) * math.cos(la2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  @override
  void dispose() {
    _chatterTimer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
