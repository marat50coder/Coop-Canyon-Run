import 'package:flutter/material.dart';

import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'webview_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return MenuScaffold(
      title: 'Settings',
      showCurrency: false,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Panel(
            child: Column(
              children: [
                _switchRow(
                  Icons.volume_up,
                  'Sound Effects',
                  p.soundOn,
                  (v) {
                    p.setSound(v);
                    setState(() {});
                  },
                ),
                const Divider(color: Colors.black12),
                _switchRow(
                  Icons.music_note,
                  'Music',
                  p.musicOn,
                  (v) {
                    p.setMusic(v);
                    AudioService.instance.refreshMusic();
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              children: [
                _linkRow(Icons.privacy_tip, 'Privacy Policy', () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const WebViewScreen(
                      title: 'Privacy Policy',
                      url: 'https://coopcanyonrunn.com/privacy-policy.html',
                      whiteBackground: true,
                    ),
                  ));
                }),
                const Divider(color: Colors.black12),
                _linkRow(Icons.support_agent, 'Support', () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const WebViewScreen(
                      title: 'Support',
                      url: 'https://coopcanyonrunn.com/support.html',
                    ),
                  ));
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About', style: AppText.body(18, weight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text('Coop Canyon Run', style: AppText.body(15)),
                Text('Version 1.0.0', style: AppText.body(14)),
                const SizedBox(height: 4),
                Text('App ID: 6792517590',
                    style: AppText.body(13, color: AppColors.rock)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: CartoonButton(
              label: 'Reset Progress',
              width: 240,
              color: AppColors.danger,
              icon: Icons.delete_forever,
              onTap: _confirmReset,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Panel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Reset all progress?',
                  style: AppText.title(22, color: AppColors.ink)),
              const SizedBox(height: 10),
              Text('This will erase coins, eggs and unlocks.',
                  textAlign: TextAlign.center, style: AppText.body(15)),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CartoonButton(
                      label: 'Cancel',
                      width: 110,
                      color: AppColors.grass,
                      onTap: () => Navigator.pop(context, false)),
                  CartoonButton(
                      label: 'Reset',
                      width: 110,
                      color: AppColors.danger,
                      onTap: () => Navigator.pop(context, true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      await Player.instance.resetAll();
      if (mounted) setState(() {});
    }
  }

  Widget _switchRow(
      IconData icon, String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Icon(icon, color: AppColors.rock, size: 26),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: AppText.body(17))),
        Switch(
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _linkRow(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: AppColors.rock, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: AppText.body(17))),
            const Icon(Icons.chevron_right, color: AppColors.rock),
          ],
        ),
      ),
    );
  }
}
