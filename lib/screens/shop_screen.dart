import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  void _onBuy(ChickenSkin skin) {
    final p = Player.instance;
    if (p.unlockedSkins.contains(skin.index)) {
      p.selectSkin(skin.index);
      setState(() {});
      return;
    }
    final ok = p.buySkin(skin);
    if (ok) {
      AudioService.instance.sfx(AudioService.complete);
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(skin.currency == Currency.coins
              ? 'Not enough coins'
              : 'Not enough golden eggs'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Chicken Shop',
      child: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          childAspectRatio: 0.74,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: kSkins.length,
        itemBuilder: (context, i) => _card(kSkins[i]),
      ),
    );
  }

  Widget _card(ChickenSkin skin) {
    final p = Player.instance;
    final owned = p.unlockedSkins.contains(skin.index);
    final selected = p.selectedSkin == skin.index;
    return Panel(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Expanded(
            child: SpriteImage(skin.stayAsset, fit: BoxFit.contain),
          ),
          const SizedBox(height: 4),
          Text(skin.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(15, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          if (selected)
            _tag('Selected', AppColors.grassDark)
          else if (owned)
            CartoonButton(
              label: 'Select',
              height: 40,
              fontSize: 15,
              onTap: () => _onBuy(skin),
            )
          else
            CartoonButton(
              label: skin.price == 0 ? 'Free' : '${skin.price}',
              icon: skin.currency == Currency.coins
                  ? Icons.monetization_on
                  : Icons.egg,
              height: 40,
              fontSize: 15,
              color: skin.currency == Currency.coins
                  ? AppColors.gold
                  : AppColors.rock,
              onTap: () => _onBuy(skin),
            ),
        ],
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(text, style: AppText.title(15)),
    );
  }
}
