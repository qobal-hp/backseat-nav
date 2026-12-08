import 'package:flutter/material.dart';

enum Vehicle { sedan, chopper, sleigh, bumperCar, raceCar, schoolBus }

/// Who can use a voice.
/// - free: everyone.
/// - pro: Backseat Pro subscribers.
/// - limited: a seasonal pack bought once on its own (not part of Pro).
enum Access { free, pro, limited }

class Persona {
  const Persona({
    required this.id,
    required this.name,
    required this.tagline,
    required this.color,
    required this.onColor,
    required this.vehicle,
    this.usesDeviceVoice = false,
    this.access = Access.pro,
    this.productId,
    this.sample,
  });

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

  /// Store product for a limited pack (one-time purchase).
  final String? productId;

  /// Seasonal packs show the LIMITED badge.
  bool get limited => access == Access.limited;

  /// Clip key played by the sample button.
  final String? sample;
}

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
  ),
  Persona(
    id: 'santa',
    name: 'Santa',
    tagline: 'Ho ho ho. Naughty list for missed exits.',
    color: Color(0xFFD7263D),
    onColor: _cream,
    vehicle: Vehicle.sleigh,
    access: Access.limited,
    productId: 'backseat_pack_santa',
    sample: 'route_start',
  ),
];

Persona personaById(String id) =>
    personas.firstWhere((p) => p.id == id, orElse: () => personas.first);
