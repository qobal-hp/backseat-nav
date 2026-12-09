import 'dart:async';
import 'dart:collection';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

import '../packs/pack_repository.dart';
import '../packs/persona.dart';
import 'fallback_text.dart';
import 'guidance_planner.dart';

/// Plays announcements one after another, ducking the driver's music while it
/// talks. A higher-priority announcement (the turn itself) cuts off a lower
/// one that is still playing; stale low-priority lines are dropped.
class VoicePlayer {
  VoicePlayer(this._packs);

  final PackRepository _packs;
  final AudioPlayer _player = AudioPlayer(handleAudioSessionActivation: false);
  final FlutterTts _tts = FlutterTts();
  AudioSession? _session;

  Persona persona = personas.first;
  bool muted = false;

  /// Last thing said, for the on-screen caption.
  final ValueNotifier<String?> caption = ValueNotifier(null);

  final Queue<Announcement> _queue = Queue();
  Announcement? _current;
  int _generation = 0;
  bool _pumping = false;

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.duckOthers,
      avAudioSessionMode: AVAudioSessionMode.voicePrompt,
      androidAudioAttributes: const AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        usage: AndroidAudioUsage.assistanceNavigationGuidance,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
    ));
    _session = session;
    await _tts.setLanguage('en-US');
    await _tts.setVolume(1.0);
    await _tts.setSharedInstance(true);
    await _tts.setIosAudioCategory(
      IosTextToSpeechAudioCategory.playback,
      [IosTextToSpeechAudioCategoryOptions.duckOthers],
      IosTextToSpeechAudioMode.voicePrompt,
    );
    await _tts.setSpeechRate(0.5);
    await _tts.awaitSpeakCompletion(true);
  }

  void say(Announcement a) {
    if (muted || a.keys.isEmpty) return;
    final cur = _current;
    if (cur != null && a.priority.index > cur.priority.index) {
      // The turn is more urgent than whatever is playing.
      _queue.clear();
      _interrupt();
    } else if (a.priority == Priority.info &&
        (cur != null || _queue.isNotEmpty)) {
      // Never stack chatter behind other lines; it would play too late.
      return;
    } else {
      _queue.removeWhere((q) => q.priority == Priority.info);
      while (_queue.length >= 2) {
        _queue.removeFirst();
      }
    }
    _queue.add(a);
    unawaited(_pump());
  }

  /// Plays a voice's bundled sample clip, for a voice not downloaded yet.
  Future<void> previewAsset(String asset) async {
    _queue.clear();
    _interrupt();
    try {
      await _player.setAsset(asset);
      await _player.play();
    } catch (e) {
      debugPrint('Sample failed: $e');
    }
  }

  /// Plays one clip key now, e.g. the sample button on the persona picker.
  Future<void> preview(String key) async {
    _queue.clear();
    _interrupt();
    say(Announcement([key], Priority.now));
  }

  void _interrupt() {
    _generation++;
    unawaited(_player.stop());
    unawaited(_tts.stop());
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (_queue.isNotEmpty) {
        final a = _queue.removeFirst();
        _current = a;
        final gen = _generation;
        caption.value = fallbackSentence(a.keys);
        await _session?.setActive(true);
        for (final key in a.keys) {
          if (gen != _generation) break;
          await _playKey(key, gen);
        }
        final tail = a.tail;
        if (tail != null && gen == _generation) await _tts.speak(tail);
        _current = null;
        if (_queue.isEmpty) await _session?.setActive(false);
      }
    } catch (e, st) {
      debugPrint('VoicePlayer error: $e\n$st');
    } finally {
      _current = null;
      _pumping = false;
    }
  }

  /// The Spicy take when Spicy mode is on and the pack has one, else the
  /// clean clip.
  String? _clipFor(String key) {
    if (persona.hasSpicy && _packs.spicy) {
      final spicy = _packs.clipPath(persona.id, '$spicyPrefix$key');
      if (spicy != null) return spicy;
    }
    return _packs.clipPath(persona.id, key);
  }

  Future<void> _playKey(String key, int gen) async {
    final path = persona.usesDeviceVoice ? null : _clipFor(key);
    if (path == null) {
      final text = fallbackText(key);
      if (text != null && gen == _generation) await _tts.speak(text);
      return;
    }
    await _player.setFilePath(path);
    if (gen != _generation) return;
    final done = _player.processingStateStream.firstWhere(
        (s) => s == ProcessingState.completed || s == ProcessingState.idle);
    unawaited(_player.play());
    await done;
    await _player.pause();
  }

  Future<void> dispose() async {
    _interrupt();
    await _player.dispose();
  }
}
