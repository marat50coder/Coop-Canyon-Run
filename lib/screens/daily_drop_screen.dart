import 'package:flutter/material.dart';

import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class DailyDropScreen extends StatefulWidget {
  const DailyDropScreen({super.key});

  @override
  State<DailyDropScreen> createState() => _DailyDropScreenState();
}

class _DailyDropScreenState extends State<DailyDropScreen> {
  Future<void> _claim() async {
    final p = Player.instance;
    if (!p.dailyDropAvailable) return;
    final reward = p.claimDailyDrop();
    AudioService.instance.sfx(AudioService.complete);
    setState(() {});
    if (!mounted) return;
    await showRewardDialog(
      context,
      title: 'Daily Drop',
      message: 'You received $reward coins!'
          '${p.dailyDropStreak % 7 == 0 ? '\n+1 Golden Egg bonus!' : ''}',
      iconKey: 'item_00',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return MenuScaffold(
      title: 'Daily Drop',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Panel(
              child: Column(
                children: [
                  Text('Come back every day for bigger rewards!',
                      textAlign: TextAlign.center, style: AppText.body(16)),
                  const SizedBox(height: 8),
                  Text('Current streak: ${p.dailyDropStreak} day(s)',
                      style: AppText.body(15, color: AppColors.rock)),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: List.generate(7, (i) => _dayTile(i)),
                  ),
                  const SizedBox(height: 20),
                  CartoonButton(
                    label: p.dailyDropAvailable ? 'Claim' : 'Come back tomorrow',
                    width: 260,
                    icon: p.dailyDropAvailable ? Icons.card_giftcard : Icons.check,
                    enabled: p.dailyDropAvailable,
                    onTap: _claim,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayTile(int i) {
    final p = Player.instance;
    final day = i + 1;
    final reward = 100 + i * 75;
    final claimedDays = p.dailyDropStreak;
    final isClaimed = day <= claimedDays && !p.dailyDropAvailable ||
        day < claimedDays;
    final isEgg = day == 7;
    return Container(
      width: 84,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: isClaimed
            ? AppColors.grass.withValues(alpha: 0.85)
            : AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Column(
        children: [
          Text('Day $day',
              style: AppText.body(13, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          SpriteImage(isEgg ? 'item_01' : 'item_00', width: 34, height: 34),
          const SizedBox(height: 2),
          Text(isEgg ? '+1 Egg' : '+$reward',
              style: AppText.body(12)),
        ],
      ),
    );
  }
}
