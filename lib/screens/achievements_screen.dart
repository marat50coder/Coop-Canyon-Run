import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  void _claim(Achievement a) {
    final reward = Player.instance.claimAchievement(a);
    if (reward > 0) {
      AudioService.instance.sfx(AudioService.complete);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return MenuScaffold(
      title: 'Achievements',
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: kAchievements.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _card(kAchievements[i]),
        ),
      ),
    );
  }

  Widget _card(Achievement a) {
    final p = Player.instance;
    final value = p.statValue(a.stat).clamp(0, a.target);
    final ratio = a.target == 0 ? 1.0 : value / a.target;
    final done = p.achievementDone(a);
    final claimed = p.claimedAchievements.contains(a.id);
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                claimed ? Icons.emoji_events : Icons.emoji_events_outlined,
                color: claimed ? AppColors.gold : AppColors.rock,
                size: 30,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(a.title,
                    style: AppText.body(17, weight: FontWeight.w900)),
              ),
              Row(
                children: [
                  const Icon(Icons.monetization_on,
                      color: AppColors.gold, size: 18),
                  const SizedBox(width: 4),
                  Text('+${a.reward}', style: AppText.body(14)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          FillBar(value: ratio, height: 18, color: AppColors.gold),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$value / ${a.target}', style: AppText.body(13)),
              if (claimed)
                Text('Claimed',
                    style: AppText.body(13, color: AppColors.grassDark))
              else
                CartoonButton(
                  label: 'Claim',
                  height: 34,
                  fontSize: 13,
                  color: done ? AppColors.gold : Colors.grey,
                  enabled: done,
                  onTap: () => _claim(a),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
