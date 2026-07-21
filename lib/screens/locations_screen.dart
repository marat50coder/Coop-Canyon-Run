import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class LocationsScreen extends StatefulWidget {
  const LocationsScreen({super.key});

  @override
  State<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends State<LocationsScreen> {
  void _onTap(GameLocation loc) {
    final p = Player.instance;
    if (p.unlockedLocations.contains(loc.index)) {
      p.selectLocation(loc.index);
      setState(() {});
      return;
    }
    if (p.buyLocation(loc)) {
      AudioService.instance.sfx(AudioService.complete);
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Not enough coins'),
            duration: Duration(seconds: 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Locations',
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: kLocations.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _card(kLocations[i]),
        ),
      ),
    );
  }

  Widget _card(GameLocation loc) {
    final p = Player.instance;
    final owned = p.unlockedLocations.contains(loc.index);
    final selected = p.selectedLocation == loc.index;
    return Panel(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 120,
              height: 74,
              child: SpriteImage(loc.bgAsset, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(loc.name,
                    style: AppText.body(18, weight: FontWeight.w900)),
                const SizedBox(height: 6),
                if (selected)
                  Text('Active',
                      style: AppText.body(15, color: AppColors.grassDark))
                else if (owned)
                  Text('Unlocked',
                      style: AppText.body(15, color: AppColors.rock)),
              ],
            ),
          ),
          if (selected)
            const Icon(Icons.check_circle,
                color: AppColors.grassDark, size: 36)
          else if (owned)
            CartoonButton(
                label: 'Use', height: 42, fontSize: 15, onTap: () => _onTap(loc))
          else
            CartoonButton(
              label: '${loc.price}',
              icon: Icons.monetization_on,
              height: 42,
              fontSize: 15,
              color: AppColors.gold,
              onTap: () => _onTap(loc),
            ),
        ],
      ),
    );
  }
}
