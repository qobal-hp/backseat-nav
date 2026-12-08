import 'package:flutter/material.dart';

import '../main.dart';
import '../packs/persona.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';
import 'pro_sheet.dart';

/// Voice packs: one tap to download what the driver may use, and the way to
/// unlock the rest (Pro for regular voices, a one-time purchase for limited
/// packs).
class PacksScreen extends StatefulWidget {
  const PacksScreen(this.s, {super.key, this.focus});

  final AppServices s;
  final Persona? focus;

  @override
  State<PacksScreen> createState() => _PacksScreenState();
}

class _PacksScreenState extends State<PacksScreen> {
  String? _busy;

  @override
  void initState() {
    super.initState();
    widget.s.store.pro.addListener(_refresh);
    widget.s.store.owned.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.s.store.pro.removeListener(_refresh);
    widget.s.store.owned.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _download(Persona p) async {
    setState(() => _busy = p.id);
    try {
      final r = await widget.s.packs.download(p.id);
      _toast(r.complete
          ? '${p.name} is ready.'
          : '${p.name} is ready. A few lines will use the standard voice.');
    } catch (e) {
      _toast('Download failed. Check your connection and try again.');
      debugPrint('Pack download failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _unlock(Persona p) async {
    if (p.access == Access.pro) {
      final ok = await showProSheet(context, widget.s.store);
      if (ok && mounted) await _download(p);
      return;
    }
    setState(() => _busy = p.id);
    try {
      final ok = await widget.s.store.buyPack(p);
      if (mounted) setState(() => _busy = null);
      if (ok) await _download(p);
    } catch (e) {
      _toast('Purchase did not go through. You were not charged.');
      debugPrint('Pack purchase failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restore() async {
    try {
      await widget.s.store.restore();
      _toast('Purchases restored.');
    } catch (_) {
      _toast('Could not restore purchases right now.');
    }
  }

  Future<void> _remove(Persona p) async {
    await widget.s.packs.remove(p.id);
    if (widget.s.packs.selectedPersonaId == p.id) {
      await widget.s.packs.select('standard');
      widget.s.voice.persona = personas.first;
    }
    if (mounted) setState(() {});
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String _status(Persona p, bool installed, bool allowed) {
    if (installed) return 'Downloaded';
    if (allowed) return p.access == Access.free ? 'Free' : 'Ready to download';
    if (p.access == Access.limited) return 'Limited pack · not in Pro';
    return 'Backseat Pro';
  }

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final store = widget.s.store;
    final list = personas.where((p) => !p.usesDeviceVoice).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Voice packs')),
      body: ListView(
        padding: const EdgeInsets.all(Bk.s4),
        children: [
          for (final p in list) ...[
            _tile(context, c, p, store.canUse(p)),
            const SizedBox(height: Bk.s4),
          ],
          if (!store.testMode)
            Center(
              child: TextButton(
                onPressed: _busy == null ? _restore : null,
                child: const Text('Restore purchases'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, BkColors c, Persona p, bool allowed) {
    final installed = widget.s.packs.isInstalled(p.id);
    final price = widget.s.store.packPrice(p);
    final String label;
    final IconData icon;
    final VoidCallback action;
    if (!allowed && p.access == Access.limited) {
      label = price == null ? 'Buy' : 'Buy for $price';
      icon = Icons.shopping_bag_rounded;
      action = () => _unlock(p);
    } else if (!allowed) {
      label = 'Unlock with Pro';
      icon = Icons.lock_open_rounded;
      action = () => _unlock(p);
    } else {
      label = installed ? 'Download again' : 'Download';
      icon = Icons.download_rounded;
      action = () => _download(p);
    }
    return StickerCard(
      selected: widget.focus?.id == p.id,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Flexible(child: Text(p.name, style: Bk.display(22, c.ink))),
            if (p.limited) ...[
              const SizedBox(width: Bk.s2),
              const Badge2('LIMITED'),
            ],
          ]),
          const SizedBox(height: Bk.s1),
          Text(_status(p, installed, allowed),
              style: Bk.sans(14, FontWeight.w700,
                  installed ? Bk.mint : c.inkMuted)),
          const SizedBox(height: Bk.s3),
          if (_busy == p.id)
            const Center(child: CircularProgressIndicator())
          else
            Row(children: [
              if (!(installed && allowed))
                Expanded(
                  child: StickerButton(
                    label: label,
                    icon: icon,
                    onPressed: _busy == null ? action : null,
                  ),
                )
              else
                const Spacer(),
              if (installed) ...[
                const SizedBox(width: Bk.s3),
                StickerButton(
                  label: 'Remove',
                  expand: false,
                  color: c.surface,
                  textColor: c.ink,
                  onPressed: _busy == null ? () => _remove(p) : null,
                ),
              ],
            ]),
        ],
      ),
    );
  }
}
