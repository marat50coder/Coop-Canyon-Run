import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  @override
  void initState() {
    super.initState();
    Player.instance.reloadTasksIfNewDay();
  }

  void _claim(int i) {
    final reward = Player.instance.claimTask(i);
    if (reward > 0) {
      AudioService.instance.sfx(AudioService.complete);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return MenuScaffold(
      title: 'Daily Tasks',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            child: Text(
              'Complete tasks to earn coins. New tasks arrive every day!',
              textAlign: TextAlign.center,
              style: AppText.body(15),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < p.taskDefs.length; i++) _taskCard(i),
        ],
      ),
    );
  }

  Widget _taskCard(int i) {
    final p = Player.instance;
    final def = kDailyTaskPool[p.taskDefs[i]];
    final progress = p.taskProgress[i].clamp(0, def.target);
    final ratio = def.target == 0 ? 1.0 : progress / def.target;
    final complete = p.taskComplete(i);
    final claimed = p.taskClaimed[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(def.description,
                      style: AppText.body(16, weight: FontWeight.w900)),
                ),
                Row(
                  children: [
                    const Icon(Icons.monetization_on,
                        color: AppColors.gold, size: 20),
                    const SizedBox(width: 4),
                    Text('+${def.reward}', style: AppText.body(15)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            FillBar(value: ratio, height: 20, color: AppColors.grass),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$progress / ${def.target}', style: AppText.body(14)),
                if (claimed)
                  Text('Claimed',
                      style: AppText.body(14, color: AppColors.grassDark))
                else
                  CartoonButton(
                    label: 'Claim',
                    height: 38,
                    fontSize: 14,
                    color: complete ? AppColors.gold : Colors.grey,
                    enabled: complete,
                    onTap: () => _claim(i),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
