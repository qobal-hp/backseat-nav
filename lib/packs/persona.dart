import 'package:flutter/material.dart';

enum Vehicle { sedan, chopper, sleigh, bumperCar, raceCar, schoolBus }

/// How a voice is unlocked.
enum Access {
  /// Free for everyone.
  free,

  /// Included with the monthly subscription.
  subscription,

  /// Seasonal pack bought once. Not included in the subscription, and kept
  /// forever after the season ends.
  limited,
}

class Persona {
  const Persona({
    required this.id,
    required this.name,
    required this.tagline,
    required this.color,
    required this.onColor,
    required this.vehicle,
    this.usesDeviceVoice = false,
    this.access = Access.subscription,
    this.productId,
    this.sample,
    this.hasSpicy = false,
    this.hosted = false,
    this.bundled = false,
    this.badge,
  }) : assert(access != Access.limited || productId != null);

  /// Also the pack folder name on disk.
  final String id;
  final String name;
  final String tagline;
  final Color color;

  /// Text colour that passes contrast on [color].
  final Color onColor;
  final Vehicle vehicle;

  /// The Standard voice speaks with the phone's text-to-speech, so it works
  /// with no download.
  final bool usesDeviceVoice;

  final Access access;

  /// Store product for a limited pack (a one-time, non-consumable purchase).
  final String? productId;

  bool get limited => access == Access.limited;

  /// Optional tag on the tile, such as HOLIDAY for a seasonal voice.
  final String? badge;

  /// Clip key played by the sample button.
  final String? sample;

  /// The pack also carries adult-language takes, stored as
  /// `spicy__<key>`. They play only when Spicy mode is on; every other clip
  /// comes from the clean pack.
  final bool hasSpicy;

  /// The pack is on the download host, so the app fetches it with one tap.
  final bool hosted;

  /// The pack ships inside the app (assets/packs/<id>/).
  final bool bundled;

  /// A short clip bundled in the app, playable before the pack is downloaded.
  String? get sampleAsset => usesDeviceVoice ? null : 'assets/samples/$id.mp3';

  Uri? get packUrl => hosted ? Uri.parse('$packHost$id.zip') : null;

  /// Adult-language takes, merged into this persona's pack.
  Uri? get spicyUrl => hasSpicy ? Uri.parse('$packHost${id}_spicy.zip') : null;
}

/// Where voice pack zips are published (the repo's "packs" release).
const packHost =
    'https://github.com/qobal-hp/backseat-nav/releases/download/packs/';

/// File-name prefix of a Spicy take inside a pack.
const spicyPrefix = 'spicy__';

const _ink = Color(0xFF1B1F3B);
const _cream = Color(0xFFFFF6E5);

const List<Persona> personas = [
  Persona(
    id: 'standard',
    name: 'Standard',
    tagline: 'Just the directions. No jokes.',
    color: Color(0xFFFFC93C),
    onColor: _ink,
    vehicle: Vehicle.sedan,
    usesDeviceVoice: true,
    access: Access.free,
    sample: 'turn_left_soon',
  ),
  Persona(
    id: 'harley_grandpa',
    name: 'Harley Grandpa',
    tagline: 'Gravel voice. Leather vest. Zero patience.',
    color: Color(0xFF9C4A26),
    onColor: _cream,
    vehicle: Vehicle.chopper,
    access: Access.free,
    sample: 'reroute_again',
    hasSpicy: true,
    hosted: true,
    bundled: true,
  ),
  Persona(
    id: 'sports_announcer',
    name: 'The Announcer',
    tagline: 'Every left turn is a touchdown.',
    color: Color(0xFF4D8DFF),
    onColor: _ink,
    vehicle: Vehicle.raceCar,
    sample: 'reroute',
    hosted: true,
  ),
  Persona(
    id: 'worried_mom',
    name: 'Worried Mom',
    tagline: 'Did you check your mirrors? Both of them?',
    color: Color(0xFFFF8FB1),
    onColor: _ink,
    vehicle: Vehicle.sedan,
    sample: 'route_start',
    hosted: true,
  ),
  Persona(
    id: 'santa',
    name: 'Santa',
    tagline: 'Ho ho ho. Naughty list for missed exits.',
    color: Color(0xFFD7263D),
    onColor: _cream,
    vehicle: Vehicle.sleigh,
    // Christmas 2026: Santa comes with Backseat Plus. The one-time
    // `backseat_santa_2026` product is kept in the store for a later release.
    badge: 'HOLIDAY',
    sample: 'route_start',
    hosted: true,
  ),
];

Persona personaById(String id) =>
    personas.firstWhere((p) => p.id == id, orElse: () => personas.first);
