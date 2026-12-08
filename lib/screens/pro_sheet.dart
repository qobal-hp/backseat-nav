import 'dart:io';

import 'package:flutter/material.dart';

import '../store/store.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';

/// Backseat Pro offer. Returns true when Pro is active afterwards.
Future<bool> showProSheet(BuildContext context, Store store) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ProSheet(store),
  );
  return ok ?? store.pro.value;
}

class _ProSheet extends StatefulWidget {
  const _ProSheet(this.store);

  final Store store;

  @override
  State<_ProSheet> createState() => _ProSheetState();
}

class _ProSheetState extends State<_ProSheet> {
  bool _busy = false;

  Future<void> _buy() async {
    setState(() => _busy = true);
    try {
      final ok = await widget.store.buyPro();
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        _toast('Your purchase is processing. Voices unlock as soon as it '
            'is confirmed.');
      }
    } catch (_) {
      _toast('Purchase did not go through. You were not charged.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      await widget.store.restore();
      if (mounted && widget.store.pro.value) Navigator.pop(context, true);
      if (mounted && !widget.store.pro.value) _toast('No Pro purchase found.');
    } catch (_) {
      _toast('Could not restore purchases right now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final price = widget.store.proPrice;
    final where = Platform.isIOS ? 'Apple ID' : 'Google Play';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Bk.s4, Bk.s4, Bk.s4, Bk.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Backseat Pro', style: Bk.display(32, c.ink)),
            const SizedBox(height: Bk.s2),
            Text('Every rider in the car, not just Grandpa.',
                style: Bk.sans(16, FontWeight.w700, c.inkMuted)),
            const SizedBox(height: Bk.s4),
            for (final line in const [
              'All regular voices, and new ones as they come out',
              'Download any voice with one tap',
              'Cancel anytime',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: Bk.s2),
                child: Row(children: [
                  const Icon(Icons.check_circle_rounded, color: Bk.mint),
                  const SizedBox(width: Bk.s2),
                  Expanded(
                      child: Text(line,
                          style: Bk.sans(15, FontWeight.w700, c.ink))),
                ]),
              ),
            const SizedBox(height: Bk.s2),
            Text('Limited seasonal packs are sold separately.',
                style: Bk.sans(13, FontWeight.w600, c.inkMuted)),
            const SizedBox(height: Bk.s4),
            if (_busy)
              const Center(child: CircularProgressIndicator())
            else
              StickerButton(
                label: price == null ? 'Get Pro' : 'Get Pro · $price / month',
                icon: Icons.star_rounded,
                onPressed: _buy,
              ),
            const SizedBox(height: Bk.s2),
            Text(
              'Renews monthly at ${price ?? 'the price shown'} until you '
              'cancel. Charged to your $where account. Cancel at least '
              '24 hours before renewal in your $where subscription settings.',
              textAlign: TextAlign.center,
              style: Bk.sans(12, FontWeight.w500, c.inkMuted),
            ),
            TextButton(
              onPressed: _busy ? null : _restore,
              child: const Text('Restore purchases'),
            ),
          ],
        ),
      ),
    );
  }
}
