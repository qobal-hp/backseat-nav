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
  final Store store;
  final VoicePlayer voice;
  final NavSession nav;

  static Future<AppServices> start() async {
    final packs = await PackRepository.open();
    final store = Store();
    await store.init();
    final voice = VoicePlayer(packs);
    await voice.init();
    var chosen = personaById(packs.selectedPersonaId);
    if (!store.canUse(chosen)) {
      // Pro ended: go back to a free rider.
      chosen = personas.first;
      await packs.select(chosen.id);
    }
    voice.persona = chosen;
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
