import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../main.dart';
import '../nav/nav_session.dart';
import '../nav/places_search.dart';
import '../nav/recent_places.dart';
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
  String? _destName;
  String _destAddress = '';
  final PlacesSearch _places = PlacesSearch();
  RecentPlaces? _recents;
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
    unawaited(RecentPlaces.open().then((r) {
      if (mounted) setState(() => _recents = r);
    }));
  }

  @override
  void dispose() {
    _nav.removeListener(_onNav);
    _nav.position.removeListener(_moveCar);
    unawaited(_nav.stop());
    unawaited(WakelockPlus.disable());
    _follow?.cancel();
    super.dispose();
  }

  Future<void> _prepare() async {
    final ok = await _nav.ensureReady();
    if (!mounted) return;
    setState(() => _ready = ok);
    if (ok) await _map?.setMyLocationEnabled(true);
    unawaited(_centerOnMe());
  }

  bool _centered = false;

  /// Moves the camera to the user once, when the screen opens.
  /// The first GPS fix can take a few seconds, so it retries briefly.
  Future<void> _centerOnMe() async {
    for (var i = 0; i < 20 && !_centered && mounted; i++) {
      final map = _map;
      if (_ready && map != null) {
        final me = await map.getMyLocation() ?? _nav.position.value;
        if (me != null && !_centered && _dest == null) {
          _centered = true;
          await map.animateCamera(CameraUpdate.newLatLngZoom(me, 16));
          return;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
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
    await _padMap();
    await c.settings.setTrafficEnabled(true);
    unawaited(_centerOnMe());
  }

  /// Keeps Google's logo and the map's centre clear of our panels.
  Future<void> _padMap() async {
    final guiding = _nav.phase == NavPhase.guiding;
    await _map?.setPadding(EdgeInsets.only(
      top: guiding ? 170 : 110,
      // While guiding, the car sits near the bottom of the padded area, so
      // keep it well above the End trip button and the SDK's own buttons.
      bottom: guiding ? 60 : 270,
    ));
  }

  Future<void> _pickDestination(LatLng p, {String? name}) async {
    if (_nav.phase == NavPhase.guiding) return;
    final map = _map;
    if (map == null) return;
    if (_destMarker != null) await map.removeMarkers([_destMarker!]);
    final added = await map.addMarkers([
      MarkerOptions(
          position: p, infoWindow: InfoWindow(title: name ?? 'Destination')),
    ]);
    setState(() {
      _dest = p;
      _destName = name;
      _destAddress = '';
      _destMarker = added.isEmpty ? null : added.first;
    });
  }

  Future<void> _pickPlace(PlaceResult r) async {
    await _pickDestination(r.location, name: r.name);
    _destAddress = r.address;
    await _map?.animateCamera(CameraUpdate.newLatLngZoom(r.location, 15));
  }

  /// App Review 4.0: let iOS users hand the trip to Apple Maps instead.
  Future<void> _openAppleMaps() async {
    final d = _dest;
    if (d == null) return;
    final q = <String, String>{
      'daddr': '${d.latitude},${d.longitude}',
      'dirflg': 'd',
      if (_destName != null) 'q': _destName!,
    };
    final uri = Uri.https('maps.apple.com', '/', q);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
    // Google's Report button sat on top of its re-center button.
    await map.setReportIncidentButtonEnabled(false);
    await _padMap();
    await map.followMyLocation(CameraPerspective.tilted, zoomLevel: 17);
    // The SDK can reset padding once guidance settles; apply it again.
    _follow?.cancel();
    _follow = Timer(const Duration(seconds: 2), () async {
      if (_nav.phase != NavPhase.guiding) return;
      await _padMap();
      await _map?.followMyLocation(CameraPerspective.tilted, zoomLevel: 17);
    });
    // Keep the screen on for the whole trip.
    await WakelockPlus.enable();
    final r = _recents;
    if (r != null) {
      await r.addRecent(PlaceResult(_destName ?? 'Dropped pin', _destAddress, dest));
    }
    if (_characterCar) await _showCar();
  }

  Timer? _follow;

  /// Height of the strip under the map that holds End trip.
  static double _endBarHeight(BuildContext context) =>
      Bk.s4 * 2 + 64 + MediaQuery.paddingOf(context).bottom;

  Future<void> _end() async {
    _follow?.cancel();
    await WakelockPlus.disable();
    await _nav.stop();
    await _hideCar();
    await _map?.setNavigationUIEnabled(false);
    setState(() {
      _dest = null;
      _destName = null;
    });
    await _padMap();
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
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: Stack(
        children: [
          // While guiding, the map stops above the End trip bar instead of
          // running under it. iOS ignores map padding in follow mode, so this
          // is the only way to be sure the car is never hidden.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: guiding ? _endBarHeight(context) : 0,
            child: GoogleMapsNavigationView(
              onViewCreated: _onViewCreated,
              initialNavigationUIEnabledPreference:
                  NavigationUIEnabledPreference.disabled,
              onMapLongClicked: (p) => _pickDestination(p),
              onPromptVisibilityChanged: (visible) {
                if (visible) _nav.promptShown();
              },
            ),
          ),
          if (guiding)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _endBarHeight(context),
              child: ColoredBox(color: BkColors.of(context).ground),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Bk.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (guiding) _ManeuverBanner(info: _nav.info),
                  if (!guiding && _nav.phase != NavPhase.arrived)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _BackButton(
                            onPressed: () => Navigator.of(context).maybePop()),
                        const SizedBox(width: Bk.s2),
                        Expanded(
                          child: _SearchBox(
                            places: _places,
                            recents: _recents,
                            near: () => _nav.position.value,
                            onPicked: _pickPlace,
                          ),
                        ),
                      ],
                    ),
                  const Spacer(),
                  // Keyboard up: hide the bottom panel so suggestions have room.
                  if (typing && !guiding)
                    const SizedBox.shrink()
                  else if (guiding)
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
                      destName: _destName,
                      busy: _nav.phase == NavPhase.routing ||
                          _nav.phase == NavPhase.starting,
                      simulate: _simulate,
                      characterCar: _characterCar,
                      onSimulate: (v) => setState(() => _simulate = v),
                      onCharacterCar: (v) => setState(() => _characterCar = v),
                      onGo: _ready ? _go : null,
                      onAppleMaps: Platform.isIOS && _dest != null
                          ? _openAppleMaps
                          : null,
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

/// Round back button that matches the sticker style.
class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    return StickerCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: 58,
        height: 58,
        child: IconButton(
          tooltip: 'Back',
          onPressed: onPressed,
          icon: Icon(Icons.arrow_back_rounded, color: c.ink, size: 26),
        ),
      ),
    );
  }
}

/// Address search with suggestions. Long-pressing the map still works.
class _SearchBox extends StatefulWidget {
  const _SearchBox({
    required this.places,
    required this.recents,
    required this.near,
    required this.onPicked,
  });

  final PlacesSearch places;
  final RecentPlaces? recents;
  final LatLng? Function() near;
  final ValueChanged<PlaceResult> onPicked;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  List<PlaceSuggestion> _results = const [];
  String? _error;
  int _query = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  void _pickSaved(PlaceResult p) {
    _focus.unfocus();
    setState(() => _ctrl.text = p.name);
    widget.onPicked(p);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    setState(() {}); // show or hide the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(text));
  }

  Future<void> _search(String text) async {
    final id = ++_query;
    try {
      final r = await widget.places.suggest(text, near: widget.near());
      if (!mounted || id != _query) return;
      setState(() {
        _results = r;
        _error = null;
      });
    } catch (e) {
      if (!mounted || id != _query) return;
      setState(() {
        _results = const [];
        _error = '$e';
      });
    }
  }

  Future<void> _pick(PlaceSuggestion s) async {
    _focus.unfocus();
    setState(() {
      _results = const [];
      _ctrl.text = s.title;
    });
    try {
      widget.onPicked(await widget.places.details(s.placeId));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final hint = widget.places.available
        ? 'Where to? Search or hold the map'
        : 'Hold the map where you want to go';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StickerCard(
          padding: const EdgeInsets.symmetric(horizontal: Bk.s4),
          child: Row(children: [
            Icon(Icons.search_rounded, color: c.ink),
            const SizedBox(width: Bk.s2),
            Expanded(
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                enabled: widget.places.available,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                style: Bk.sans(18, FontWeight.w700, c.ink),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: Bk.sans(18, FontWeight.w600, c.inkMuted),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: Bk.s4),
                ),
              ),
            ),
            if (_ctrl.text.isNotEmpty)
              IconButton(
                tooltip: 'Clear',
                onPressed: () => setState(() {
                  _ctrl.clear();
                  _results = const [];
                  _error = null;
                }),
                icon: Icon(Icons.close_rounded, color: c.inkMuted),
              ),
          ]),
        ),
        if (_focus.hasFocus &&
            _ctrl.text.isEmpty &&
            widget.recents != null) ...[
          const SizedBox(height: Bk.s2),
          _RecentList(
            recents: widget.recents!,
            onPick: _pickSaved,
            onChanged: () => setState(() {}),
          ),
        ],
        if (_error != null || _results.isNotEmpty) ...[
          const SizedBox(height: Bk.s2),
          StickerCard(
            padding: const EdgeInsets.symmetric(vertical: Bk.s1),
            child: _error != null
                ? Padding(
                    padding: const EdgeInsets.all(Bk.s3),
                    child: Text(_error!,
                        style: Bk.sans(15, FontWeight.w700, c.inkMuted)),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final r in _results.take(5))
                        ListTile(
                          minTileHeight: Bk.tapMin,
                          leading: Icon(Icons.place_rounded, color: c.ink),
                          title: Text(r.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Bk.sans(16, FontWeight.w800, c.ink)),
                          subtitle: r.subtitle.isEmpty
                              ? null
                              : Text(r.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Bk.sans(
                                      13, FontWeight.w600, c.inkMuted)),
                          onTap: () => _pick(r),
                        ),
                    ],
                  ),
          ),
        ],
      ],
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
    required this.destName,
    required this.busy,
    required this.simulate,
    required this.characterCar,
    required this.onSimulate,
    required this.onCharacterCar,
    required this.onGo,
    this.onAppleMaps,
  });

  final bool hasDest, busy, simulate, characterCar;
  final String? destName;
  final ValueChanged<bool> onSimulate, onCharacterCar;
  final VoidCallback? onGo;
  final VoidCallback? onAppleMaps;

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
          // Character car hidden for 1.0: the marker sat on top of Google's
          // arrow and looked cheap. Comes back with proper vehicle art.
          const SizedBox(height: Bk.s2),
          busy
              ? const Center(child: CircularProgressIndicator())
              : StickerButton(
                  label: !hasDest
                      ? 'Pick a spot first'
                      : destName == null
                          ? 'Go'
                          : 'Go to $destName',
                  icon: Icons.navigation_rounded,
                  onPressed: hasDest ? onGo : null,
                ),
          if (onAppleMaps != null && !busy)
            TextButton.icon(
              onPressed: onAppleMaps,
              icon: Icon(Icons.map_rounded, color: c.ink),
              label: Text('Open in Apple Maps',
                  style: Bk.sans(15, FontWeight.w800, c.ink)),
            ),
        ],
      ),
    );
  }
}

/// Starred places first, then recent trips. Shown when the search box is
/// focused and empty.
class _RecentList extends StatelessWidget {
  const _RecentList({
    required this.recents,
    required this.onPick,
    required this.onChanged,
  });

  final RecentPlaces recents;
  final ValueChanged<PlaceResult> onPick;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final saved = recents.saved;
    final recent =
        recents.recent.where((r) => !recents.isSaved(r)).toList();
    if (saved.isEmpty && recent.isEmpty) {
      return StickerCard(
        child: Text(
          'Your trips show up here. Tap the star to keep one.',
          style: Bk.sans(15, FontWeight.w700, c.inkMuted),
        ),
      );
    }
    Widget tile(PlaceResult p, bool starred) => ListTile(
          minTileHeight: Bk.tapMin,
          leading: Icon(starred ? Icons.star_rounded : Icons.history_rounded,
              color: starred ? Bk.sun : c.ink),
          title: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Bk.sans(16, FontWeight.w800, c.ink)),
          subtitle: p.address.isEmpty
              ? null
              : Text(p.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Bk.sans(13, FontWeight.w600, c.inkMuted)),
          trailing: IconButton(
            tooltip: starred ? 'Unstar' : 'Star',
            icon: Icon(
                starred ? Icons.star_rounded : Icons.star_outline_rounded,
                color: starred ? Bk.sun : c.inkMuted),
            onPressed: () async {
              await recents.toggleSaved(p);
              onChanged();
            },
          ),
          onTap: () => onPick(p),
        );
    return StickerCard(
      padding: const EdgeInsets.symmetric(vertical: Bk.s1),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            for (final p in saved) tile(p, true),
            for (final p in recent) tile(p, false),
          ],
        ),
      ),
    );
  }
}
