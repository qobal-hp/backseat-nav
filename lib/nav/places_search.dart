import 'dart:convert';
import 'dart:math' as math;

import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:http/http.dart' as http;

/// The Maps key, passed at build time with --dart-define=MAPS_API_KEY=...
const String mapsApiKey = String.fromEnvironment('MAPS_API_KEY');

class PlaceSuggestion {
  const PlaceSuggestion(this.placeId, this.title, this.subtitle);

  final String placeId;
  final String title;
  final String subtitle;
}

class PlaceResult {
  const PlaceResult(this.name, this.address, this.location);

  final String name;
  final String address;
  final LatLng location;
}

/// Address search with Google Places API (New).
///
/// One session token covers the typing plus the final details lookup, so a
/// whole search is billed as one session rather than per keystroke.
class PlacesSearch {
  PlacesSearch({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  String _session = _newToken();

  static const _base = 'https://places.googleapis.com/v1';

  static String _newToken() {
    final r = math.Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }

  bool get available => mapsApiKey.isNotEmpty;

  Future<List<PlaceSuggestion>> suggest(String input, {LatLng? near}) async {
    if (!available || input.trim().length < 3) return const [];
    final body = <String, dynamic>{
      'input': input.trim(),
      'sessionToken': _session,
      'includedRegionCodes': ['us'],
      if (near != null)
        'locationBias': {
          'circle': {
            'center': {'latitude': near.latitude, 'longitude': near.longitude},
            'radius': 50000.0,
          },
        },
    };
    final res = await _http.post(
      Uri.parse('$_base/places:autocomplete'),
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': mapsApiKey,
      },
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      throw PlacesException(_errorMessage(res));
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (json['suggestions'] as List?) ?? const [];
    return [
      for (final s in list)
        if ((s as Map)['placePrediction'] case final Map p)
          PlaceSuggestion(
            p['placeId'] as String,
            (p['structuredFormat']?['mainText']?['text'] ??
                p['text']?['text'] ??
                '') as String,
            (p['structuredFormat']?['secondaryText']?['text'] ?? '') as String,
          ),
    ];
  }

  Future<PlaceResult> details(String placeId) async {
    final res = await _http.get(
      Uri.parse('$_base/places/$placeId?sessionToken=$_session'),
      headers: {
        'X-Goog-Api-Key': mapsApiKey,
        'X-Goog-FieldMask': 'displayName,formattedAddress,location',
      },
    );
    _session = _newToken(); // the search session ends with a pick
    if (res.statusCode != 200) {
      throw PlacesException(_errorMessage(res));
    }
    final p = jsonDecode(res.body) as Map<String, dynamic>;
    final loc = p['location'] as Map<String, dynamic>;
    return PlaceResult(
      (p['displayName']?['text'] ?? '') as String,
      (p['formattedAddress'] ?? '') as String,
      LatLng(
        latitude: (loc['latitude'] as num).toDouble(),
        longitude: (loc['longitude'] as num).toDouble(),
      ),
    );
  }

  static String _errorMessage(http.Response res) {
    if (res.statusCode == 403) {
      return 'Search is not turned on for this app yet (Places API).';
    }
    return 'Search failed (${res.statusCode}).';
  }
}

class PlacesException implements Exception {
  const PlacesException(this.message);
  final String message;

  @override
  String toString() => message;
}
