import 'package:flutter/material.dart';

import '../main.dart';
import '../packs/persona.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';

/// Install voice packs from a zip link.
///
/// For now a pack is a zip of the clips the splitter scripts make. Later this
/// screen reads a catalogue from the server and packs download with one tap.
class PacksScreen extends StatefulWidget {
  const PacksScreen(this.s, {super.key, this.focus});

  final AppServices s;
  final Persona? focus;

  @override
  State<PacksScreen> createState() => _PacksScreenState();
}

class _PacksScreenState extends State<PacksScreen> {
  String? _busy;

  Future<void> _install(Persona p) async {
    final url = p.packUrl?.toString() ??
        await showDialog<String>(
          context: context,
          builder: (_) => _UrlDialog(persona: p),
        );
    if (url == null || url.trim().isEmpty || !mounted) return;
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) {
      _toast('That link does not look right.');
      return;
    }
    setState(() => _busy = p.id);
    try {
      final r = await widget.s.packs.installFromUrl(p.id, uri);
      if (widget.s.packs.spicy) {
        try {
          await widget.s.packs.addSpicy(p);
        } catch (_) {/* clean clips still work */}
      }
      _toast(r.complete
          ? '${p.name} is ready: all ${r.found} clips.'
          : '${p.name} installed with ${r.found} clips. '
              '${r.missing.length} missing clips will use the standard voice.');
    } catch (e) {
      _toast('Install failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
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

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final list = personas.where((p) => !p.usesDeviceVoice).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Voice packs')),
      body: ListView.separated(
        padding: const EdgeInsets.all(Bk.s4),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: Bk.s4),
        itemBuilder: (_, i) {
          final p = list[i];
          final installed = widget.s.packs.isInstalled(p.id);
          return StickerCard(
            selected: widget.focus?.id == p.id,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(p.name, style: Bk.display(22, c.ink)),
                const SizedBox(height: Bk.s1),
                Text(installed ? 'Installed' : 'Not installed',
                    style: Bk.sans(14, FontWeight.w700,
                        installed ? Bk.mint : c.inkMuted)),
                const SizedBox(height: Bk.s3),
                if (_busy == p.id)
                  const Center(child: CircularProgressIndicator())
                else
                  Row(children: [
                    Expanded(
                      child: StickerButton(
                        label: installed ? 'Replace' : 'Install from link',
                        icon: Icons.link_rounded,
                        onPressed: _busy == null ? () => _install(p) : null,
                      ),
                    ),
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
        },
      ),
    );
  }
}

class _UrlDialog extends StatefulWidget {
  const _UrlDialog({required this.persona});

  final Persona persona;

  @override
  State<_UrlDialog> createState() => _UrlDialogState();
}

class _UrlDialogState extends State<_UrlDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Install ${widget.persona.name}'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: 'Direct link to the .zip',
          hintText: 'https://…/santa.zip',
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(context, _ctrl.text),
            child: const Text('Install')),
      ],
    );
  }
}
