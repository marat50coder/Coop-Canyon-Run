import 'package:flutter/material.dart';

import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Treasure collection: every collectible sprite is revealed as the player
/// hits lifetime milestones. Purely cosmetic progression.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  static const List<_Entry> _entries = [
    _Entry(0, 'Chicken Coin', _Kind.coins, 0),
    _Entry(12, 'Star Token', _Kind.coins, 500),
    _Entry(13, 'Gold Gem', _Kind.coins, 1500),
    _Entry(14, 'Amethyst Coin', _Kind.coins, 3000),
    _Entry(15, 'Royal Coin', _Kind.coins, 6000),
    _Entry(16, 'Ruby Pouch', _Kind.coins, 9000),
    _Entry(17, 'Sapphire Pouch', _Kind.coins, 12000),
    _Entry(1, 'Golden Egg', _Kind.eggs, 1),
    _Entry(2, 'Cream Egg', _Kind.eggs, 3),
    _Entry(3, 'Purple Egg', _Kind.eggs, 6),
    _Entry(4, 'Emerald Egg', _Kind.eggs, 10),
    _Entry(5, 'Ruby Egg', _Kind.eggs, 15),
    _Entry(6, 'Amber Feather', _Kind.gaps, 20),
    _Entry(7, 'Sky Feather', _Kind.gaps, 80),
    _Entry(8, 'Violet Feather', _Kind.gaps, 200),
    _Entry(9, 'Gold Star', _Kind.gaps, 400),
    _Entry(10, 'Rainbow Star', _Kind.gaps, 800),
    _Entry(11, 'Mystic Star', _Kind.gaps, 1500),
  ];

  bool _discovered(_Entry e, Player p) {
    switch (e.kind) {
      case _Kind.coins:
        return p.coinsCollected >= e.threshold;
      case _Kind.eggs:
        return p.eggsCollected >= e.threshold;
      case _Kind.gaps:
        return p.obstaclesCleared >= e.threshold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    final discovered = _entries.where((e) => _discovered(e, p)).length;
    final ratio = discovered / _entries.length;
    return MenuScaffold(
      title: 'Collection',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Panel(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text('Collected $discovered / ${_entries.length}',
                      style: AppText.body(16, weight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  FillBar(value: ratio, height: 18, color: AppColors.gold),
                ],
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(14),
              gridDelegate:
                  const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                childAspectRatio: 0.82,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _entries.length,
              itemBuilder: (context, i) {
                final e = _entries[i];
                final got = _discovered(e, p);
                return Panel(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Expanded(
                        child: got
                            ? SpriteImage(
                                'item_${e.index.toString().padLeft(2, '0')}')
                            : const Icon(Icons.lock,
                                color: Colors.black26, size: 40),
                      ),
                      const SizedBox(height: 4),
                      Text(got ? e.name : '???',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12, weight: FontWeight.w800)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

enum _Kind { coins, eggs, gaps }

class _Entry {
  const _Entry(this.index, this.name, this.kind, this.threshold);
  final int index;
  final String name;
  final _Kind kind;
  final int threshold;
}
