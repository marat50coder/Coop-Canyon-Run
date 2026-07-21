import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/assets.dart';
import '../services/audio.dart';
import '../services/player.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'achievements_screen.dart';
import 'collection_screen.dart';
import 'daily_drop_screen.dart';
import 'daily_spin_screen.dart';
import 'game_screen.dart';
import 'locations_screen.dart';
import 'records_screen.dart';
import 'how_to_play_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import 'tasks_screen.dart';
import 'webview_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _idle;

  @override
  void initState() {
    super.initState();
    AudioService.instance.playMusic(AudioService.ambience);
    _idle = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat();
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) setState(() {});
    Player.instance.reloadTasksIfNewDay();
  }

  @override
  Widget build(BuildContext context) {
    final ui.Image? bg = GameAssets.instance.image('menu_bg_portrait') ??
        GameAssets.instance.image('menu_bg_landscape');
    final p = Player.instance;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (bg != null)
            RawImage(image: bg, fit: BoxFit.cover)
          else
            Container(decoration: skyGradient()),
          Container(color: Colors.black.withValues(alpha: 0.12)),
          SafeArea(
            child: AnimatedBuilder(
              animation: p,
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.settings,
                          onTap: () => _go(const SettingsScreen()),
                        ),
                        const SizedBox(width: 8),
                        RoundIconButton(
                          icon: Icons.help_outline_rounded,
                          onTap: () => _go(const HowToPlayScreen()),
                        ),
                        const Spacer(),
                        CurrencyPill(iconKey: 'item_00', amount: p.coins),
                        const SizedBox(width: 8),
                        CurrencyPill(iconKey: 'item_01', amount: p.eggs),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          AnimatedBuilder(
                            animation: _idle,
                            builder: (context, child) {
                              final t = _idle.value * 2 * pi;
                              return Transform.translate(
                                offset: Offset(0, sin(t) * 6),
                                child: Transform.scale(
                                  scale: 1 + sin(t) * 0.015,
                                  child: child,
                                ),
                              );
                            },
                            child: SpriteImage('game_name',
                                width: MediaQuery.of(context).size.width * 0.7),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('Best: ${p.bestDistance} m',
                                style: AppText.title(18)),
                          ),
                          const SizedBox(height: 16),
                          AnimatedBuilder(
                            animation: _idle,
                            builder: (context, child) {
                              final pulse =
                                  1 + (sin(_idle.value * 2 * pi) * 0.5 + 0.5) * 0.04;
                              return Transform.scale(scale: pulse, child: child);
                            },
                            child: CartoonButton(
                              label: 'PLAY',
                              icon: Icons.play_arrow_rounded,
                              width: 260,
                              height: 74,
                              fontSize: 30,
                              onTap: () => _go(const GameScreen()),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _grid(),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _linkButton('Privacy Policy', () {
                                _go(const WebViewScreen(
                                  title: 'Privacy Policy',
                                  url:
                                      'https://coopcanyonrunn.com/privacy-policy.html',
                                  whiteBackground: true,
                                ));
                              }),
                              const SizedBox(width: 12),
                              _linkButton('Support', () {
                                _go(const WebViewScreen(
                                  title: 'Support',
                                  url: 'https://coopcanyonrunn.com/support.html',
                                ));
                              }),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    final p = Player.instance;
    final tiles = <Widget>[
      _tile(Icons.storefront, 'Shop', const Color(0xFF7E57C2),
          () => _go(const ShopScreen())),
      _tile(Icons.map, 'Locations', const Color(0xFF26A69A),
          () => _go(const LocationsScreen())),
      _tile(Icons.card_giftcard, 'Daily Drop', const Color(0xFFEF5350),
          () => _go(const DailyDropScreen()),
          badge: p.dailyDropAvailable),
      _tile(Icons.casino, 'Daily Spin', const Color(0xFFFFA726),
          () => _go(const DailySpinScreen()),
          badge: p.spinAvailable),
      _tile(Icons.checklist, 'Tasks', const Color(0xFF42A5F5),
          () => _go(const TasksScreen())),
      _tile(Icons.emoji_events, 'Achievements', const Color(0xFFFFCA28),
          () => _go(const AchievementsScreen())),
      _tile(Icons.collections, 'Collection', const Color(0xFFEC407A),
          () => _go(const CollectionScreen())),
      _tile(Icons.bar_chart, 'Records', const Color(0xFF66BB6A),
          () => _go(const RecordsScreen())),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: tiles,
    );
  }

  Widget _tile(IconData icon, String label, Color color, VoidCallback onTap,
      {bool badge = false}) {
    return GestureDetector(
      onTap: () {
        AudioService.instance.sfx(AudioService.build, volume: 0.4);
        onTap();
      },
      child: SizedBox(
        width: 78,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Color.lerp(color, Colors.black, 0.4)!,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 34),
                ),
                if (badge)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.priority_high,
                          color: Colors.white, size: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(label,
                textAlign: TextAlign.center, style: AppText.title(12)),
          ],
        ),
      ),
    );
  }

  Widget _linkButton(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(label, style: AppText.body(14, color: Colors.white)),
    );
  }
}
