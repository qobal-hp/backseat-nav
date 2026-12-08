import 'package:flutter/material.dart';

enum Vehicle { sedan, chopper, sleigh, bumperCar, raceCar, schoolBus }

class Persona {
  const Persona({
    required this.id,
    required this.name,
    required this.tagline,
    required this.color,
    required this.onColor,
    required this.vehicle,
    this.usesDeviceVoice = false,
    this.limited = false,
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

  /// Seasonal packs show the LIMITED badge.
  final bool limited;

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
    sample: 'turn_left_soon',
  ),
  Persona(
    id: 'harley_grandpa',
    name: 'Harley Grandpa',
    tagline: 'Gravel voice. Leather vest. Zero patience.',
    color: Color(0xFF9C4A26),
    onColor: _cream,
    vehicle: Vehicle.chopper,
    sample: 'reroute_again',
  ),
  Persona(
    id: 'santa',
    name: 'Santa',
    tagline: 'Ho ho ho. Naughty list for missed exits.',
    color: Color(0xFFD7263D),
    onColor: _cream,
    vehicle: Vehicle.sleigh,
    limited: true,
    sample: 'route_start',
  ),
];

Persona personaById(String id) =>
    personas.firstWhere((p) => p.id == id, orElse: () => personas.first);
