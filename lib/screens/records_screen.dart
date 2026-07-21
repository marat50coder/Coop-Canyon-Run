import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    final rows = <List<dynamic>>[
      [Icons.emoji_events, 'Best Distance', '${p.bestDistance} m'],
      [Icons.timeline, 'Total Distance', '${p.totalDistance} m'],
      [Icons.sports_esports, 'Games Played', '${p.gamesPlayed}'],
      [Icons.landscape, 'Gaps Cleared', '${p.obstaclesCleared}'],
      [Icons.monetization_on, 'Coins Collected', '${p.coinsCollected}'],
      [Icons.egg, 'Golden Eggs Found', '${p.eggsCollected}'],
      [Icons.pets, 'Chickens Unlocked', '${p.unlockedSkins.length}/${kSkins.length}'],
      [Icons.map, 'Locations Unlocked', '${p.unlockedLocations.length}/${kLocations.length}'],
    ];
    return MenuScaffold(
      title: 'Records',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            child: Column(
              children: [
                for (final r in rows) ...[
                  _statRow(r[0] as IconData, r[1] as String, r[2] as String),
                  if (r != rows.last)
                    const Divider(color: Colors.black12, height: 18),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.rock, size: 26),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: AppText.body(17))),
        Text(value, style: AppText.body(17, weight: FontWeight.w900)),
      ],
    );
  }
}
