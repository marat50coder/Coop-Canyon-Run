import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/assets.dart';
import '../services/player.dart';
import 'theme.dart';
import 'widgets.dart';

/// Shared page chrome for all menu screens: parallax canyon background,
/// a wooden title banner, a back button and the currency display.
class MenuScaffold extends StatelessWidget {
  const MenuScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showCurrency = true,
    this.showBack = true,
  });

  final String title;
  final Widget child;
  final bool showCurrency;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final ui.Image? bg = GameAssets.instance.image('menu_bg_portrait') ??
        GameAssets.instance.image('menu_bg_landscape');
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (bg != null)
            RawImage(image: bg, fit: BoxFit.cover)
          else
            Container(decoration: skyGradient()),
          Container(color: Colors.black.withValues(alpha: 0.18)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Row(
                    children: [
                      if (showBack)
                        RoundIconButton(
                          icon: Icons.arrow_back,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: BannerTitle(title),
                          ),
                        ),
                      ),
                      if (showCurrency)
                        AnimatedBuilder(
                          animation: Player.instance,
                          builder: (_, _) => Row(
                            children: [
                              CurrencyPill(
                                  iconKey: 'item_00',
                                  amount: Player.instance.coins),
                              const SizedBox(width: 6),
                              CurrencyPill(
                                  iconKey: 'item_01',
                                  amount: Player.instance.eggs),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
