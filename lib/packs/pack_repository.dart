import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../voice/clip_keys.dart';
import 'persona.dart';

class InstallResult {
  InstallResult(this.packId, this.found, this.missing);

  final String packId;
  final int found;
  final List<String> missing;

  bool get complete => missing.isEmpty;
}

/// Voice packs live on disk as `<documents>/packs/<packId>/<clipKey>.(mp3|wav)`.
///
/// A pack is installed from a zip of those files. The zip may hold them at the
/// top level or inside one folder (the splitter scripts make `santa/...`).
class PackRepository {
  PackRepository._(this._root, this._prefs);

  static Future<PackRepository> open() async {
    final docs = await getApplicationDocumentsDirectory();
    final root = Directory('${docs.path}/packs');
    await root.create(recursive: true);
    return PackRepository._(root, await SharedPreferences.getInstance());
  }

  final Directory _root;
  final SharedPreferences _prefs;

  static const _selectedKey = 'selected_persona';
  /// Spicy mode is held back from the 1.0 App Store build (App Review 1.1).
  static const spicyModeEnabled = false;

  static const _spicyKey = 'spicy_mode';

  /// Adult-language takes on. Off by default.
  bool get spicy => spicyModeEnabled && (_prefs.getBool(_spicyKey) ?? false);

  Future<void> setSpicy(bool on) => _prefs.setBool(_spicyKey, on);

  String get selectedPersonaId => _prefs.getString(_selectedKey) ?? 'standard';

  Future<void> select(String personaId) =>
      _prefs.setString(_selectedKey, personaId);

  Directory _dir(String packId) => Directory('${_root.path}/$packId');

  bool isInstalled(String packId) => _dir(packId).existsSync();

  /// Path of a clip, or null when the pack does not have it.
  String? clipPath(String packId, String key) {
    for (final ext in const ['mp3', 'wav', 'm4a']) {
      final f = File('${_dir(packId).path}/$key.$ext');
      if (f.existsSync()) return f.path;
    }
    return null;
  }

  /// Copies packs that ship inside the app to disk on first launch, so they
  /// play like any downloaded pack.
  Future<void> installBundled() async {
    for (final p in personas.where((p) => p.bundled)) {
      if (isInstalled(p.id)) continue;
      final staging = Directory('${_root.path}/.${p.id}.tmp');
      if (staging.existsSync()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      for (final key in allClipKeys) {
        try {
          final data = await rootBundle.load('assets/packs/${p.id}/$key.mp3');
          await File('${staging.path}/$key.mp3')
              .writeAsBytes(data.buffer.asUint8List(), flush: true);
        } catch (_) {/* a missing clip falls back to the standard voice */}
      }
      await staging.rename(_dir(p.id).path);
    }
  }

  /// True when the pack already holds at least one Spicy take.
  bool hasSpicyTakes(String packId) {
    final d = _dir(packId);
    return d.existsSync() &&
        d.listSync().any((f) => f.uri.pathSegments.last.startsWith(spicyPrefix));
  }

  /// Downloads the Spicy takes into an installed pack, keeping its clean clips.
  Future<void> addSpicy(Persona p) async {
    final url = p.spicyUrl;
    if (url == null || !isInstalled(p.id) || hasSpicyTakes(p.id)) return;
    await installFromUrl(p.id, url, merge: true);
  }

  Future<InstallResult> installFromUrl(String packId, Uri url,
      {bool merge = false}) async {
    final res = await http.get(url);
    if (res.statusCode != 200) {
      throw HttpException('Download failed (${res.statusCode})', uri: url);
    }
    return installFromZipBytes(packId, res.bodyBytes, merge: merge);
  }

  Future<InstallResult> installFromZipBytes(String packId, List<int> zipBytes,
      {bool merge = false}) async {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final staging = Directory('${_root.path}/.$packId.tmp');
    if (staging.existsSync()) await staging.delete(recursive: true);
    await staging.create(recursive: true);

    final found = <String>{};
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final name = entry.name.split('/').last;
      final dot = name.lastIndexOf('.');
      if (dot <= 0) continue;
      final key = name.substring(0, dot);
      final ext = name.substring(dot + 1).toLowerCase();
      final base =
          key.startsWith(spicyPrefix) ? key.substring(spicyPrefix.length) : key;
      if (!allClipKeys.contains(base)) continue;
      if (!const ['mp3', 'wav', 'm4a'].contains(ext)) continue;
      await File('${staging.path}/$key.$ext')
          .writeAsBytes(entry.content as List<int>, flush: true);
      found.add(key);
    }
    if (found.isEmpty) {
      await staging.delete(recursive: true);
      throw const FormatException('No voice clips found in that zip.');
    }

    final target = _dir(packId);
    if (merge && target.existsSync()) {
      for (final f in staging.listSync().whereType<File>()) {
        await f.rename('${target.path}/${f.uri.pathSegments.last}');
      }
      await staging.delete(recursive: true);
    } else {
      if (target.existsSync()) await target.delete(recursive: true);
      await staging.rename(target.path);
    }

    final missing = allClipKeys.difference(found).toList()..sort();
    return InstallResult(packId, found.length, missing);
  }

  Future<void> remove(String packId) async {
    final d = _dir(packId);
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
