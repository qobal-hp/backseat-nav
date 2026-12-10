import 'package:flutter/material.dart';

import '../main.dart';
import '../packs/persona.dart';
import '../packs/pack_repository.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';
import '../widgets/vehicle_painter.dart';
import 'drive_screen.dart';
import 'packs_screen.dart';
import 'paywall_screen.dart';

/// Persona picker: who rides along on this trip.
class HomeScreen extends StatefulWidget {
  const HomeScreen(this.s, {super.key});

  final AppServices s;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late String _selected = widget.s.packs.selectedPersonaId;
  late bool _spicy = widget.s.packs.spicy;

  Future<void> _setSpicy(bool on) async {
    if (on) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Turn on Spicy mode?'),
          content: const Text(
              'Some voices will use strong language, including the F-word. '
              "For adults only. Think about who's in the car."),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Keep it clean')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Turn on')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await widget.s.packs.setSpicy(on);
    if (mounted) setState(() => _spicy = on);
    if (on) {
      for (final p in personas.where((p) => p.hasSpicy)) {
        try {
          await widget.s.packs.addSpicy(p);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text("Couldn't download the Spicy lines. "
                    'Check your connection and try again.')));
          }
        }
      }
    }
  }

  bool _ready(Persona p) => p.usesDeviceVoice || widget.s.packs.isInstalled(p.id);

  bool _unlocked(Persona p) => widget.s.store.canUse(p);

  /// Voice being downloaded right now, shown as progress on its tile.
  String? _downloading;

  Future<bool> _download(Persona p) async {
    final url = p.packUrl;
    if (url == null) {
      await _openPacks(p);
      return _ready(p);
    }
    setState(() => _downloading = p.id);
    try {
      await widget.s.packs.installFromUrl(p.id, url);
      if (widget.s.packs.spicy) {
        try {
          await widget.s.packs.addSpicy(p);
        } catch (_) {/* clean clips still work */}
      }
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Couldn't download ${p.name}. "
                'Check your connection and try again.')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  Future<void> _showPaywall(Persona p) async {
    await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PaywallScreen(widget.s, persona: p)));
    if (mounted) setState(() {});
  }

  Future<void> _pick(Persona p) async {
    if (!_unlocked(p)) {
      final bought = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => PaywallScreen(widget.s, persona: p)));
      if (!mounted) return;
      setState(() {});
      if (bought != true) return;
    }
    if (!_ready(p)) {
      if (_downloading != null) return;
      if (!await _download(p) || !mounted) return;
    }
    setState(() => _selected = p.id);
    await widget.s.packs.select(p.id);
    widget.s.voice.persona = p;
  }

  Future<void> _openPacks([Persona? focus]) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PacksScreen(widget.s, focus: focus)));
    if (mounted) setState(() {});
  }

  void _sample(Persona p) {
    final key = p.sample;
    if (key == null) return;
    if (!_ready(p)) {
      final asset = p.sampleAsset;
      if (asset != null) widget.s.voice.previewAsset(asset);
      return;
    }
    widget.s.voice.persona = p;
    widget.s.voice.preview(key);
    // The sample is a one-off; the chosen rider stays for the trip.
    Future.delayed(const Duration(seconds: 6),
        () => widget.s.voice.persona = personaById(_selected));
  }

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Bk.s4, Bk.s8, Bk.s4, Bk.s2),
              child: Row(
                children: [
                  Expanded(
                    child: Text("Who's riding\nwith you?",
                        style: Bk.display(40, c.ink)),
                  ),
                  IconButton(
                    tooltip: 'Voice packs',
                    iconSize: 28,
                    constraints: const BoxConstraints(
                        minWidth: Bk.tapMin, minHeight: Bk.tapMin),
                    onPressed: _openPacks,
                    icon: Icon(Icons.download_rounded, color: c.ink),
                  ),
                ],
              ),
            ),
            if (PackRepository.spicyModeEnabled)
              Padding(
              padding: const EdgeInsets.symmetric(horizontal: Bk.s4),
              child: StickerCard(
                padding: const EdgeInsets.symmetric(
                    horizontal: Bk.s4, vertical: Bk.s1),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _spicy,
                  onChanged: _setSpicy,
                  title: Text('Spicy mode',
                      style: Bk.sans(17, FontWeight.w800, c.ink)),
                  subtitle: Text('Adult language. Off = family friendly.',
                      style: Bk.sans(13, FontWeight.w700, c.inkMuted)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Bk.s4),
              child: StickerCard(
                padding: const EdgeInsets.symmetric(
                    horizontal: Bk.s4, vertical: Bk.s1),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => _showPaywall(
                      personas.firstWhere((p) => p.access == Access.subscription)),
                  leading: Icon(
                      widget.s.store.subscribed
                          ? Icons.verified_rounded
                          : Icons.lock_open_rounded,
                      color: c.ink),
                  title: Text(
                      widget.s.store.subscribed
                          ? 'Backseat Plus is on'
                          : 'Get Backseat Plus',
                      style: Bk.sans(17, FontWeight.w800, c.ink)),
                  subtitle: Text(
                      widget.s.store.subscribed
                          ? 'Every voice unlocked. Tap to manage.'
                          : 'Unlock every voice, Santa included.',
                      style: Bk.sans(13, FontWeight.w700, c.inkMuted)),
                  trailing: Icon(Icons.chevron_right_rounded, color: c.ink),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(Bk.s4),
                itemCount: personas.length,
                separatorBuilder: (_, _) => const SizedBox(height: Bk.s4),
                itemBuilder: (_, i) => _PersonaTile(
                  persona: personas[i],
                  selected: personas[i].id == _selected,
                  spicy: _spicy && personas[i].hasSpicy,
                  ready: _ready(personas[i]),
                  downloading: _downloading == personas[i].id,
                  locked: !_unlocked(personas[i]),
                  price: personas[i].limited
                      ? widget.s.store.productPrices[personas[i].productId]
                      : null,
                  onTap: () => _pick(personas[i]),
                  // Long-press opens the purchase screen even when already
                  // unlocked, so it can be seen (and restored) any time.
                  onLongPress: personas[i].access == Access.free
                      ? null
                      : () => _showPaywall(personas[i]),
                  onSample: personas[i].sample == null
                      ? null
                      : () => _sample(personas[i]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Bk.s4, 0, Bk.s4, Bk.s4),
              child: StickerButton(
                label: "Let's drive",
                icon: Icons.navigation_rounded,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => DriveScreen(widget.s))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonaTile extends StatelessWidget {
  const _PersonaTile({
    required this.persona,
    required this.selected,
    required this.spicy,
    required this.ready,
    required this.downloading,
    required this.locked,
    required this.price,
    required this.onTap,
    this.onLongPress,
    required this.onSample,
  });

  final Persona persona;
  final bool selected;
  final bool spicy;
  final bool ready;
  final bool downloading;
  final bool locked;
  final String? price;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSample;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final p = persona;
    return Semantics(
      selected: selected,
      button: true,
      label: '${p.name}. ${p.tagline}',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: StickerCard(
          selected: selected,
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                padding: const EdgeInsets.all(Bk.s2),
                decoration: BoxDecoration(
                  color: p.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.outline, width: Bk.strokeThick),
                ),
                child: CustomPaint(
                    painter: VehiclePainter(p.vehicle, c.surface)),
              ),
              const SizedBox(width: Bk.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis,
                            style: Bk.display(22, c.ink)),
                      ),
                      if (p.limited || p.badge != null) ...[
                        const SizedBox(width: Bk.s2),
                        Badge2(p.limited ? 'LIMITED' : p.badge!),
                      ],
                      if (spicy) ...[
                        const SizedBox(width: Bk.s2),
                        const Badge2('SPICY'),
                      ],
                    ]),
                    const SizedBox(height: Bk.s1),
                    Text(p.tagline,
                        style: Bk.sans(14, FontWeight.w700, c.inkMuted)),
                    if (downloading)
                      Padding(
                        padding: const EdgeInsets.only(top: Bk.s1),
                        child: Row(children: [
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: Bk.s2),
                          Text('Downloading...',
                              style: Bk.sans(12, FontWeight.w800, Bk.sky)),
                        ]),
                      )
                    else if (locked || !ready)
                      Padding(
                        padding: const EdgeInsets.only(top: Bk.s1),
                        child: Row(children: [
                          if (locked) ...[
                            Icon(Icons.lock_rounded, size: 14, color: c.ink),
                            const SizedBox(width: Bk.s1),
                          ],
                          Text(
                            !locked
                                ? 'Tap to download (8 MB)'
                                : p.limited
                                    ? 'One-time ${price ?? r'$0.99'}'
                                    : 'Included with Backseat Plus',
                            style: Bk.sans(12, FontWeight.w800,
                                locked ? c.ink : Bk.sky),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Play a sample',
                constraints: const BoxConstraints(
                    minWidth: Bk.tapMin, minHeight: Bk.tapMin),
                onPressed: onSample,
                icon: Icon(Icons.play_circle_fill_rounded,
                    size: 36, color: onSample == null ? c.inkMuted : c.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
