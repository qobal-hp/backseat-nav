import 'dart:convert';

import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'places_search.dart';

/// Recent and starred destinations, kept on the device.
///
/// Google doesn't let other apps read a user's saved places, so this is the
/// app's own list: every trip lands in Recents, and a star keeps it pinned.
class RecentPlaces {
  RecentPlaces._(this._prefs);

  static const _recentKey = 'recent_places_v1';
  static const _savedKey = 'saved_places_v1';
  static const maxRecent = 8;

  final SharedPreferences _prefs;

  static Future<RecentPlaces> open() async =>
      RecentPlaces._(await SharedPreferences.getInstance());

  List<PlaceResult> get recent => _read(_recentKey);
  List<PlaceResult> get saved => _read(_savedKey);

  bool isSaved(PlaceResult p) => saved.any((s) => _same(s, p));

  Future<void> addRecent(PlaceResult p) async {
    final list = [p, ...recent.where((r) => !_same(r, p))];
    await _write(_recentKey, list.take(maxRecent).toList());
  }

  Future<void> toggleSaved(PlaceResult p) async {
    final list = saved;
    if (list.any((s) => _same(s, p))) {
      list.removeWhere((s) => _same(s, p));
    } else {
      list.insert(0, p);
    }
    await _write(_savedKey, list);
  }

  static bool _same(PlaceResult a, PlaceResult b) =>
      (a.location.latitude - b.location.latitude).abs() < 0.0002 &&
      (a.location.longitude - b.location.longitude).abs() < 0.0002;

  List<PlaceResult> _read(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return [
        for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
          PlaceResult(
            m['n'] as String,
            m['a'] as String,
            LatLng(
                latitude: (m['lat'] as num).toDouble(),
                longitude: (m['lng'] as num).toDouble()),
          ),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(String key, List<PlaceResult> list) => _prefs.setString(
        key,
        jsonEncode([
          for (final p in list)
            {
              'n': p.name,
              'a': p.address,
              'lat': p.location.latitude,
              'lng': p.location.longitude,
            },
        ]),
      );
}
