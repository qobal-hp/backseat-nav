import 'package:flutter/material.dart';

import 'nav/nav_session.dart';
import 'packs/pack_repository.dart';
import 'packs/persona.dart';
import 'screens/home_screen.dart';
import 'theme/backseat_theme.dart';
import 'voice/voice_player.dart';

/// Everything the screens share. Small enough not to need a state library.
class AppServices {
  AppServices(this.packs, this.voice, this.nav);

  final PackRepository packs;
  final VoicePlayer voice;
  final NavSession nav;

  static Future<AppServices> start() async {
    final packs = await PackRepository.open();
    final voice = VoicePlayer(packs);
    await voice.init();
    voice.persona = personaById(packs.selectedPersonaId);
    return AppServices(packs, voice, NavSession(voice));
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.start();
  runApp(BackseatApp(services));
}

class BackseatApp extends StatelessWidget {
  const BackseatApp(this.services, {super.key});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Backseat',
      debugShowCheckedModeBanner: false,
      theme: backseatTheme(Brightness.light),
      darkTheme: backseatTheme(Brightness.dark),
      home: HomeScreen(services),
    );
  }
}
