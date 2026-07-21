import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/assets.dart';
import '../services/audio.dart';
import 'theme.dart';

/// Draws a preloaded [ui.Image] by key with a given [BoxFit].
class SpriteImage extends StatelessWidget {
  const SpriteImage(
    this.assetKey, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  final String assetKey;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final ui.Image? img = GameAssets.instance.image(assetKey);
    if (img == null) {
      return SizedBox(width: width, height: height);
    }
    return SizedBox(
      width: width,
      height: height,
      child: RawImage(image: img, fit: fit, alignment: alignment),
    );
  }
}

/// Chunky cartoon button with a bevel and press feedback.
class CartoonButton extends StatefulWidget {
  const CartoonButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = AppColors.grass,
    this.icon,
    this.width,
    this.height = 62,
    this.fontSize = 22,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final IconData? icon;
  final double? width;
  final double height;
  final double fontSize;
  final bool enabled;

  @override
  State<CartoonButton> createState() => _CartoonButtonState();
}

class _CartoonButtonState extends State<CartoonButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.onTap != null;
    final base = enabled ? widget.color : Colors.grey.shade400;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              AudioService.instance.sfx(AudioService.build, volume: 0.5);
              widget.onTap!();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        width: widget.width,
        height: widget.height,
        transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(base, Colors.black, 0.35)!,
              offset: Offset(0, _down ? 2 : 5),
              blurRadius: 0,
            ),
          ],
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon,
                        color: Colors.white, size: widget.fontSize + 4),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: AppText.title(widget.fontSize),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small circular icon button (e.g. back / settings).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.iconColor = AppColors.ink,
    this.size = 48,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.instance.sfx(AudioService.build, volume: 0.4);
        onTap();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: Icon(icon, color: iconColor, size: size * 0.5),
      ),
    );
  }
}

/// Pill showing a currency amount with its sprite icon.
class CurrencyPill extends StatelessWidget {
  const CurrencyPill({super.key, required this.iconKey, required this.amount});

  final String iconKey;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpriteImage(iconKey, width: 28, height: 28),
          const SizedBox(width: 6),
          Text('$amount',
              style: AppText.body(18, weight: FontWeight.w900)),
        ],
      ),
    );
  }
}

/// Cream rounded panel used for dialogs and cards.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }
}

/// A section title with a wooden banner style.
class BannerTitle extends StatelessWidget {
  const BannerTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.wood, AppColors.woodDark],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cream, width: 3),
      ),
      child: Text(text, style: AppText.title(24)),
    );
  }
}

/// Simple animated progress bar filling left to right.
class FillBar extends StatelessWidget {
  const FillBar({
    super.key,
    required this.value,
    this.height = 26,
    this.color = AppColors.grass,
    this.background = const Color(0x55000000),
  });

  final double value; // 0..1
  final double height;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(height),
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [color, Color.lerp(color, Colors.white, 0.4)!],
                ),
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Shows a themed reward dialog.
Future<void> showRewardDialog(
  BuildContext context, {
  required String title,
  required String message,
  String iconKey = 'item_00',
}) {
  return showDialog(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: AppText.title(26, color: AppColors.ink)),
            const SizedBox(height: 12),
            SpriteImage(iconKey, width: 72, height: 72),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center, style: AppText.body(18)),
            const SizedBox(height: 18),
            CartoonButton(
              label: 'Nice!',
              width: 160,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
