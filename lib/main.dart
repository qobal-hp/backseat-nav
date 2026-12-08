import 'package:flutter/material.dart';

import 'nav/nav_session.dart';
import 'packs/pack_repository.dart';
import 'packs/persona.dart';
import 'screens/home_screen.dart';
import 'store/store.dart';
import 'theme/backseat_theme.dart';
import 'voice/voice_player.dart';

/// Everything the screens share. Small enough not to need a state library.
class AppServices {
  AppServices(this.packs, this.voice, this.nav, this.store);

  final PackRepository packs;
  final VoicePlayer voice;
  final NavSession nav;
  final Store store;

  static Future<AppServices> start() async {
    final packs = await PackRepository.open();
    await packs.installBundled();
    final voice = VoicePlayer(packs);
    await voice.init();
    final store = Store();
    await store.init();
    // A lapsed subscription falls back to the free Standard voice.
    var persona = personaById(packs.selectedPersonaId);
    if (!store.canUse(persona)) {
      persona = personas.first;
      await packs.select(persona.id);
    }
    voice.persona = persona;
    return AppServices(packs, voice, NavSession(voice), store);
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
