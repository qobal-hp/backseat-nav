import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';

import '../main.dart';
import '../nav/nav_session.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';
import '../widgets/vehicle_painter.dart';

/// The map. Long-press to pick a destination, then drive (or simulate).
class DriveScreen extends StatefulWidget {
  const DriveScreen(this.s, {super.key});

  final AppServices s;

  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  GoogleNavigationViewController? _map;
  LatLng? _dest;
  Marker? _destMarker;
  bool _simulate = false;
  bool _ready = false;

  /// Experimental: draw the persona's vehicle as a marker that follows the
  /// road-snapped position. The SDK's own arrow still draws underneath; a
  /// true replacement needs native code (see README).
  bool _characterCar = false;
  Marker? _carMarker;
  ImageDescriptor? _carIcon;

  NavSession get _nav => widget.s.nav;

  @override
  void initState() {
    super.initState();
    _nav.addListener(_onNav);
    _nav.position.addListener(_moveCar);
    unawaited(_prepare());
  }

  @override
  void dispose() {
    _nav.removeListener(_onNav);
    _nav.position.removeListener(_moveCar);
    unawaited(_nav.stop());
    super.dispose();
  }

  Future<void> _prepare() async {
    final ok = await _nav.ensureReady();
    if (!mounted) return;
    setState(() => _ready = ok);
    if (ok) await _map?.setMyLocationEnabled(true);
  }

  void _onNav() {
    if (!mounted) return;
    setState(() {});
    final err = _nav.error;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _onViewCreated(GoogleNavigationViewController c) async {
    _map = c;
    if (_ready) await c.setMyLocationEnabled(true);
  }

  Future<void> _pickDestination(LatLng p) async {
    if (_nav.phase == NavPhase.guiding) return;
    final map = _map;
    if (map == null) return;
    if (_destMarker != null) await map.removeMarkers([_destMarker!]);
    final added = await map.addMarkers([
      MarkerOptions(
          position: p, infoWindow: const InfoWindow(title: 'Destination')),
    ]);
    setState(() {
      _dest = p;
      _destMarker = added.isEmpty ? null : added.first;
    });
  }

  Future<void> _go() async {
    final dest = _dest;
    final map = _map;
    if (dest == null || map == null) return;
    if (_destMarker != null) {
      await map.removeMarkers([_destMarker!]);
      _destMarker = null;
    }
    final status = await _nav.routeTo(dest, simulate: _simulate);
    if (status != NavigationRouteStatus.statusOk) return;
    await map.setNavigationUIEnabled(true);
    // Our banner replaces Google's header and footer.
    await map.setNavigationHeaderEnabled(false);
    await map.setNavigationFooterEnabled(false);
    await map.setSpeedLimitIconEnabled(true);
    await map.followMyLocation(CameraPerspective.tilted);
    if (_characterCar) await _showCar();
  }

  Future<void> _end() async {
    await _nav.stop();
    await _hideCar();
    await _map?.setNavigationUIEnabled(false);
    setState(() => _dest = null);
  }

  Future<void> _showCar() async {
    final map = _map;
    final pos = _nav.position.value;
    if (map == null || pos == null || _carMarker != null) return;
    final p = widget.s.voice.persona;
    _carIcon ??= await registerBitmapImage(
        bitmap: await vehiclePng(p.vehicle, p.color),
        imagePixelRatio: 2,
        width: 48,
        height: 48);
    final added = await map.addMarkers([
      MarkerOptions(
        position: pos,
        icon: _carIcon!,
        flat: true,
        anchor: const MarkerAnchor(u: 0.5, v: 0.5),
        rotation: _nav.bearing,
        zIndex: 10,
      ),
    ]);
    _carMarker = added.isEmpty ? null : added.first;
  }

  Future<void> _hideCar() async {
    final m = _carMarker;
    _carMarker = null;
    if (m != null) await _map?.removeMarkers([m]);
  }

  void _moveCar() {
    final m = _carMarker;
    final pos = _nav.position.value;
    if (m == null || pos == null) return;
    final moved =
        m.copyWith(options: m.options.copyWith(position: pos, rotation: _nav.bearing));
    _carMarker = moved;
    unawaited(_map?.updateMarkers([moved]));
  }

  @override
  Widget build(BuildContext context) {
    final guiding = _nav.phase == NavPhase.guiding;
    return Scaffold(
      body: Stack(
        children: [
          GoogleMapsNavigationView(
            onViewCreated: _onViewCreated,
            initialNavigationUIEnabledPreference:
                NavigationUIEnabledPreference.disabled,
            onMapLongClicked: _pickDestination,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Bk.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (guiding) _ManeuverBanner(info: _nav.info),
                  if (!guiding && _dest == null) const _Hint(),
                  const Spacer(),
                  if (guiding)
                    StickerButton(
                      label: 'End trip',
                      icon: Icons.close_rounded,
                      color: Bk.tomato,
                      onPressed: _end,
                    )
                  else if (_nav.phase == NavPhase.arrived)
                    StickerButton(
                      label: 'You made it',
                      icon: Icons.flag_rounded,
                      color: Bk.mint,
                      onPressed: _end,
                    )
                  else
                    _StartPanel(
                      hasDest: _dest != null,
                      busy: _nav.phase == NavPhase.routing ||
                          _nav.phase == NavPhase.starting,
                      simulate: _simulate,
                      characterCar: _characterCar,
                      onSimulate: (v) => setState(() => _simulate = v),
                      onCharacterCar: (v) => setState(() => _characterCar = v),
                      onGo: _ready ? _go : null,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    return StickerCard(
      child: Row(children: [
        Icon(Icons.touch_app_rounded, color: c.ink),
        const SizedBox(width: Bk.s3),
        Expanded(
          child: Text('Press and hold the map where you want to go.',
              style: Bk.sans(16, FontWeight.w700, c.ink)),
        ),
      ]),
    );
  }
}

class _ManeuverBanner extends StatelessWidget {
  const _ManeuverBanner({required this.info});

  final NavInfo? info;

  static String distanceLabel(int? meters) {
    if (meters == null) return '';
    final feet = meters * 3.28084;
    if (feet < 1000) return '${(feet / 50).round() * 50} ft';
    final miles = meters / 1609.34;
    return miles < 10 ? '${miles.toStringAsFixed(1)} mi' : '${miles.round()} mi';
  }

  @override
  Widget build(BuildContext context) {
    final step = info?.currentStep;
    return StickerCard(
      color: Bk.sun,
      child: Row(
        children: [
          Text(distanceLabel(info?.distanceToCurrentStepMeters),
              style: Bk.sans(40, FontWeight.w900, Bk.ink, height: 1)),
          const SizedBox(width: Bk.s4),
          Expanded(
            child: Text(
              step?.fullInstructions ?? 'Finding the way…',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Bk.sans(22, FontWeight.w800, Bk.ink, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartPanel extends StatelessWidget {
  const _StartPanel({
    required this.hasDest,
    required this.busy,
    required this.simulate,
    required this.characterCar,
    required this.onSimulate,
    required this.onCharacterCar,
    required this.onGo,
  });

  final bool hasDest, busy, simulate, characterCar;
  final ValueChanged<bool> onSimulate, onCharacterCar;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    Widget toggle(String label, bool v, ValueChanged<bool> f) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: Bk.sans(16, FontWeight.w700, c.ink)),
          value: v,
          onChanged: f,
        );
    return StickerCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          toggle('Simulate the drive (testing)', simulate, onSimulate),
          toggle('Character car on the map (beta)', characterCar, onCharacterCar),
          const SizedBox(height: Bk.s2),
          busy
              ? const Center(child: CircularProgressIndicator())
              : StickerButton(
                  label: hasDest ? 'Go' : 'Pick a spot first',
                  icon: Icons.navigation_rounded,
                  onPressed: hasDest ? onGo : null,
                ),
        ],
      ),
    );
  }
}
