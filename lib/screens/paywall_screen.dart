import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../packs/persona.dart';
import '../theme/backseat_theme.dart';
import '../widgets/sticker.dart';
import '../widgets/vehicle_painter.dart';

/// Unlock screen. For a subscription voice it sells the monthly plan; for a
/// limited pack it sells that pack once.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen(this.s, {super.key, required this.persona});

  final AppServices s;
  final Persona persona;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  bool _busy = false;

  Persona get p => widget.persona;

  @override
  void initState() {
    super.initState();
    widget.s.store.addListener(_changed);
    widget.s.store.refresh();
  }

  @override
  void dispose() {
    widget.s.store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _busy = true);
    try {
      final ok = await action();
      if (ok && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      await widget.s.store.restore();
      if (!mounted) return;
      if (widget.s.store.canUse(p)) {
        Navigator.of(context).pop(true);
      } else {
        _toast('No earlier purchase found for this Apple or Google account.');
      }
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _reviewCode() async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reviewer code'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctl.text),
              child: const Text('Unlock')),
        ],
      ),
    );
    if (code == null || !mounted) return;
    final ok = await widget.s.store.redeemReviewCode(code);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("That code didn't work.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final store = widget.s.store;
    final limited = p.limited;
    final price = limited
        ? store.productPrices[p.productId] ?? r'$0.99'
        : store.subscriptionPrice ?? r'$2.99';

    final perks = limited
        ? [
            'All ${p.name} lines, every turn and every reroute',
            'Yours to keep after the season ends',
            'One payment. No subscription.',
          ]
        : [
            'Every voice in the garage, plus new ones as they arrive',
            'Santa rides along for the holidays',
            'Cancel anytime in your store settings',
          ];

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Bk.s4, 0, Bk.s4, Bk.s6),
          children: [
            Center(
              child: Container(
                width: 112,
                height: 112,
                padding: const EdgeInsets.all(Bk.s4),
                decoration: BoxDecoration(
                  color: p.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.outline, width: Bk.strokeThick),
                ),
                child: CustomPaint(painter: VehiclePainter(p.vehicle, c.surface)),
              ),
            ),
            const SizedBox(height: Bk.s4),
            Text(
              limited ? '${p.name} is here\nfor the holidays' : 'Unlock ${p.name}\nand the whole crew',
              textAlign: TextAlign.center,
              style: Bk.display(34, c.ink),
            ),
            if (limited) ...[
              const SizedBox(height: Bk.s2),
              const Center(child: Badge2('LIMITED')),
            ],
            const SizedBox(height: Bk.s6),
            StickerCard(
              child: Column(
                children: [
                  for (final line in perks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Bk.s2),
                      child: Row(children: [
                        const Icon(Icons.check_circle_rounded, color: Bk.mint),
                        const SizedBox(width: Bk.s3),
                        Expanded(
                          child: Text(line,
                              style: Bk.sans(16, FontWeight.w700, c.ink)),
                        ),
                      ]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Bk.s6),
            if (_busy)
              const Center(child: CircularProgressIndicator())
            else
              StickerButton(
                label: limited ? 'Get ${p.name} for $price' : 'Subscribe for $price/month',
                icon: limited ? Icons.card_giftcard_rounded : Icons.lock_open_rounded,
                onPressed: store.available
                    ? () => _run(limited ? () => store.buy(p) : store.subscribe)
                    : null,
              ),
            if (!store.available)
              Padding(
                padding: const EdgeInsets.only(top: Bk.s3),
                child: Text('Connecting to the store...',
                    textAlign: TextAlign.center,
                    style: Bk.sans(14, FontWeight.w700, c.inkMuted)),
              ),
            const SizedBox(height: Bk.s3),
            TextButton(
              onPressed: _busy || !store.available ? null : _restore,
              child: Text('Restore purchases',
                  style: Bk.sans(15, FontWeight.w800, c.ink)),
            ),
            if (store.reviewCodeSupported)
              TextButton(
                onPressed: _busy ? null : _reviewCode,
                child: Text('Have a reviewer code?',
                    style: Bk.sans(13, FontWeight.w700, c.inkMuted)),
              ),
            if (!limited)
              Text(
                'Payment is charged to your Apple or Google account. The '
                'subscription renews every month at $price unless cancelled '
                'at least 24 hours before the period ends. Manage or cancel it '
                'in your account settings.',
                textAlign: TextAlign.center,
                style: Bk.sans(12, FontWeight.w600, c.inkMuted),
              ),
            const SizedBox(height: Bk.s2),
            // App Review rejects subscriptions without these two links.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () => _open(termsUrl),
                  child: Text('Terms of Use',
                      style: Bk.sans(13, FontWeight.w800, c.inkMuted)),
                ),
                Text('·', style: Bk.sans(13, FontWeight.w800, c.inkMuted)),
                TextButton(
                  onPressed: () => _open(privacyUrl),
                  child: Text('Privacy Policy',
                      style: Bk.sans(13, FontWeight.w800, c.inkMuted)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const _legal = 'https://claude.ai/artifact/8BfzY3sJTzAveuKj34Bson';
const termsUrl = '$_legal#terms';
const privacyUrl = '$_legal#privacy';

Future<void> _open(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
