// Renders real app screens to PNG for store screenshots.
// Run in CI: tool/fetch_fonts.sh, then
//   flutter test test/screenshots/screens_test.dart
// PNGs land in build/screens/. Not part of the normal test run's purpose.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:backseat/main.dart';
import 'package:backseat/packs/pack_repository.dart';
import 'package:backseat/packs/persona.dart';
import 'package:backseat/screens/home_screen.dart';
import 'package:backseat/screens/paywall_screen.dart';
import 'package:backseat/store/store.dart';
import 'package:backseat/theme/backseat_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class FakeStore extends Store {
  FakeStore({bool sub = false}) {
    subscribed = sub;
    subscriptionPrice = r'$2.99';
  }
  @override
  bool get available => true;
  @override
  Future<void> refresh() async {}
}

class FakePacks implements PackRepository {
  FakePacks(this.selected);
  final String selected;
  @override
  String get selectedPersonaId => selected;
  @override
  bool isInstalled(String packId) => true;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class FakeServices implements AppServices {
  FakeServices(this.store, this.packs);
  @override
  final Store store;
  @override
  final PackRepository packs;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

Future<void> _loadFonts() async {
  final dir = Directory('test/screenshots/fonts');
  for (final f in dir.listSync().whereType<File>()) {
    // file name = google_fonts family name, e.g. Nunito_700.ttf
    final family = f.uri.pathSegments.last.replaceAll('.ttf', '');
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    await loader.load();
  }
  final mat = File('test/screenshots/fonts/MaterialIcons-Regular.otf');
  if (mat.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.view(mat.readAsBytesSync().buffer))))
        .load();
  }
}

const _size = Size(412, 915); // logical; x2.625 = 1081 x 2402
const _dpr = 2.625;

Future<void> _shoot(WidgetTester t, Widget screen, String name) async {
  final key = GlobalKey();
  t.view.physicalSize = _size * _dpr;
  t.view.devicePixelRatio = _dpr;
  await t.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: backseatTheme(Brightness.light),
      home: screen,
    ),
  ));
  await t.pump(const Duration(milliseconds: 500));
  await t.pumpAndSettle(const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate, const Duration(seconds: 3));
  await t.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: _dpr);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final out = File('build/screens/$name.png')..createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('store screens', (t) async {
    await t.runAsync(_loadFonts);
    final santa = personaById('santa');
    final announcer = personaById('sports_announcer');

    await _shoot(t, HomeScreen(FakeServices(FakeStore(), FakePacks('harley_grandpa'))),
        'home_free');
    await _shoot(t, HomeScreen(FakeServices(FakeStore(sub: true), FakePacks('santa'))),
        'home_plus_santa');
    await _shoot(t, PaywallScreen(FakeServices(FakeStore(), FakePacks('standard')), persona: santa),
        'paywall_santa');
    await _shoot(t, PaywallScreen(FakeServices(FakeStore(), FakePacks('standard')), persona: announcer),
        'paywall_announcer');
  });
}
