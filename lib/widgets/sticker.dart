import 'package:flutter/material.dart';

import '../theme/backseat_theme.dart';

/// Card with the cartoon outline and the hard offset "sticker" shadow.
class StickerCard extends StatelessWidget {
  const StickerCard({
    super.key,
    required this.child,
    this.color,
    this.selected = false,
    this.padding = const EdgeInsets.all(Bk.s4),
    this.radius = Bk.rLg,
  });

  final Widget child;
  final Color? color;
  final bool selected;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
            color: selected ? Bk.sky : c.outline,
            width: selected ? 4 : Bk.strokeThick),
        boxShadow: [
          BoxShadow(color: c.outline, offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

/// Primary button: sun yellow, ink text, sinks 3px when pressed.
class StickerButton extends StatefulWidget {
  const StickerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = Bk.sun,
    this.textColor = Bk.ink,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final Color textColor;
  final bool expand;

  @override
  State<StickerButton> createState() => _StickerButtonState();
}

class _StickerButtonState extends State<StickerButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    final enabled = widget.onPressed != null;
    final shadow = _down ? 1.0 : 4.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onPressed!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
          constraints: const BoxConstraints(minHeight: Bk.tapMin),
          padding: const EdgeInsets.symmetric(horizontal: Bk.s6),
          decoration: BoxDecoration(
            // Disabled: plain surface, muted text, no colour wash.
            color: enabled ? widget.color : c.surface,
            borderRadius: BorderRadius.circular(Bk.rMd),
            border: Border.all(color: c.outline, width: Bk.strokeThick),
            boxShadow: enabled
                ? [BoxShadow(color: c.outline, offset: Offset(0, shadow))]
                : const [],
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon,
                    color: enabled ? widget.textColor : c.inkMuted, size: 22),
                const SizedBox(width: Bk.s2),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: Bk.sans(18, FontWeight.w800,
                      enabled ? widget.textColor : c.inkMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small pill badge, e.g. LIMITED on seasonal voices.
class Badge2 extends StatelessWidget {
  const Badge2(this.text, {super.key, this.color = Bk.tomato});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = BkColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Bk.s2, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.outline, width: Bk.strokeThin),
      ),
      child: Text(text, style: Bk.sans(12, FontWeight.w800, Bk.ink)),
    );
  }
}
