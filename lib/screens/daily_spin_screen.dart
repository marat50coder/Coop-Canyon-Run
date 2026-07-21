import 'dart:math';

import 'package:flutter/material.dart';

import '../services/audio.dart';
import '../services/player.dart';
import '../ui/menu_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class _Prize {
  const _Prize(this.coins, this.eggs, this.label, this.color);
  final int coins;
  final int eggs;
  final String label;
  final Color color;
}

const List<_Prize> _prizes = [
  _Prize(50, 0, '50', Color(0xFFFFCA28)),
  _Prize(100, 0, '100', Color(0xFF66BB6A)),
  _Prize(0, 1, 'Egg', Color(0xFFEF5350)),
  _Prize(200, 0, '200', Color(0xFF42A5F5)),
  _Prize(75, 0, '75', Color(0xFFFFA726)),
  _Prize(300, 0, '300', Color(0xFF7E57C2)),
  _Prize(150, 0, '150', Color(0xFF26A69A)),
  _Prize(500, 0, '500', Color(0xFFEC407A)),
];

class DailySpinScreen extends StatefulWidget {
  const DailySpinScreen({super.key});

  @override
  State<DailySpinScreen> createState() => _DailySpinScreenState();
}

class _DailySpinScreenState extends State<DailySpinScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  double _angle = 0;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4200));
    _c.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    final p = Player.instance;
    if (_spinning || !p.spinAvailable) return;
    _spinning = true;
    final seg = 2 * pi / _prizes.length;
    final win = Random().nextInt(_prizes.length);
    final target = 2 * pi * 5 - (win + 0.5) * seg;
    final begin = _angle % (2 * pi);
    final anim = Tween<double>(begin: begin, end: target).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    void listener() => _angle = anim.value;
    anim.addListener(listener);
    AudioService.instance.sfx(AudioService.rope, volume: 0.6);
    await _c.forward(from: 0);
    anim.removeListener(listener);

    final prize = _prizes[win];
    p.addCoins(prize.coins);
    if (prize.eggs > 0) p.addEggs(prize.eggs);
    p.markSpun();
    AudioService.instance.sfx(AudioService.complete);
    _spinning = false;
    if (!mounted) return;
    setState(() {});
    await showRewardDialog(
      context,
      title: 'You won!',
      message: prize.eggs > 0
          ? '+${prize.eggs} Golden Egg'
          : '+${prize.coins} coins',
      iconKey: prize.eggs > 0 ? 'item_01' : 'item_00',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return MenuScaffold(
      title: 'Daily Spin',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              SizedBox(
                width: 300,
                height: 320,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: _angle,
                      child: CustomPaint(
                        size: const Size(280, 280),
                        painter: _WheelPainter(),
                      ),
                    ),
                    // hub
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.cream,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                    ),
                    // pointer
                    Positioned(
                      top: 4,
                      child: Icon(Icons.arrow_drop_down,
                          size: 54, color: AppColors.danger),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CartoonButton(
                label: p.spinAvailable ? 'SPIN' : 'Come back tomorrow',
                width: 260,
                icon: p.spinAvailable ? Icons.casino : Icons.check,
                enabled: p.spinAvailable && !_spinning,
                onTap: _spin,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final seg = 2 * pi / _prizes.length;
    for (var i = 0; i < _prizes.length; i++) {
      final start = -pi / 2 + i * seg;
      final paint = Paint()..color = _prizes[i].color;
      canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius), start, seg, true, paint);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        seg,
        true,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white
          ..strokeWidth = 3,
      );
      // label
      final mid = start + seg / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: _prizes[i].label,
          style: AppText.title(18),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lp = Offset(
        center.dx + cos(mid) * radius * 0.62 - tp.width / 2,
        center.dy + sin(mid) * radius * 0.62 - tp.height / 2,
      );
      tp.paint(canvas, lp);
    }
    // outer ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = AppColors.wood
        ..strokeWidth = 8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
