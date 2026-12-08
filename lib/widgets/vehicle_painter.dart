import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../packs/persona.dart';
import '../theme/backseat_theme.dart';

/// Top-down vehicle drawn nose-up, used as the map marker and in the picker.
/// Placeholder art in the brand style until the real illustrations land.
class VehiclePainter extends CustomPainter {
  VehiclePainter(this.vehicle, this.color);

  final Vehicle vehicle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stroke = Paint()
      ..color = Bk.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    final glass = Paint()..color = const Color(0xFFBFE3FF);
    final dark = Paint()..color = Bk.outline;

    void shape(RRect r, Paint p) {
      canvas.drawRRect(r, p);
      canvas.drawRRect(r, stroke);
    }

    RRect box(double l, double t, double r, double b, double rad) =>
        RRect.fromLTRBR(l * w, t * h, r * w, b * h, Radius.circular(rad * w));

    switch (vehicle) {
      case Vehicle.chopper:
        // long fork up front, wide bars, fat rear tire
        shape(box(0.44, 0.02, 0.56, 0.22, 0.06), dark);
        shape(box(0.18, 0.22, 0.82, 0.30, 0.04), dark);
        shape(box(0.34, 0.28, 0.66, 0.78, 0.16), fill);
        shape(box(0.38, 0.74, 0.62, 0.98, 0.08), dark);
      case Vehicle.sleigh:
        // runners, curled front, a sack in the back
        shape(box(0.14, 0.04, 0.24, 0.96, 0.05), Paint()..color = Bk.sun);
        shape(box(0.76, 0.04, 0.86, 0.96, 0.05), Paint()..color = Bk.sun);
        shape(box(0.20, 0.14, 0.80, 0.86, 0.18), fill);
        shape(box(0.30, 0.54, 0.70, 0.82, 0.18),
            Paint()..color = const Color(0xFF8B5A2B));
      case Vehicle.bumperCar:
      case Vehicle.raceCar:
      case Vehicle.schoolBus:
      case Vehicle.sedan:
        shape(box(0.20, 0.06, 0.80, 0.94, 0.20), fill);
        shape(box(0.28, 0.24, 0.72, 0.40, 0.08), glass);
        shape(box(0.30, 0.70, 0.70, 0.82, 0.06), glass);
    }
  }

  @override
  bool shouldRepaint(VehiclePainter old) =>
      old.vehicle != vehicle || old.color != color;
}

/// PNG bytes of a vehicle, for the map marker.
Future<ByteData> vehiclePng(Vehicle v, Color color, {double size = 96}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  VehiclePainter(v, color).paint(canvas, Size(size, size));
  final img = await rec.endRecording().toImage(size.toInt(), size.toInt());
  return (await img.toByteData(format: ui.ImageByteFormat.png))!;
}
