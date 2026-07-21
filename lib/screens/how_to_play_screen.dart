import 'package:flutter/material.dart';

import '../ui/theme.dart';
import '../ui/widgets.dart';

class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  final PageController _pages = PageController();
  int _current = 0;

  static const _slides = [
    _Slide(
      icon: Icons.directions_run,
      color: Color(0xFF42A5F5),
      title: 'Auto-Runner',
      body:
          'Your chicken runs automatically through the canyon. '
          'You control how it crosses every gap — timing and method are everything!',
    ),
    _Slide(
      icon: Icons.timer,
      color: Color(0xFFFFCA28),
      title: 'Timing Bar',
      body:
          'A timing bar appears at the bottom as a gap approaches. '
          'The white marker sweeps left to right.\n\n'
          '🟩 Green zone — Good crossing\n'
          '🟨 Yellow zone — Perfect! (+15 coins bonus)\n\n'
          'Tap too early or too late and the chicken falls!',
    ),
    _Slide(
      icon: Icons.extension,
      color: Color(0xFF66BB6A),
      title: 'Pick the Right Method',
      body:
          'Each gap requires a specific crossing method. '
          'Watch which button glows with a gold border — that is the correct one.\n\n'
          '• Short Bridge — narrow gaps\n'
          '• Long Bridge — wide gaps\n'
          '• Trampoline — tall bouncy gaps\n'
          '• Rope — extra-wide chasms',
    ),
    _Slide(
      icon: Icons.monetization_on,
      color: Color(0xFFFFA726),
      title: 'Coins & Eggs',
      body:
          'Collect coins hovering above platforms and across gaps. '
          'Rare golden eggs appear for bonus rewards.\n\n'
          'Spend coins in the Shop to unlock new chicken skins and locations!',
    ),
    _Slide(
      icon: Icons.trending_up,
      color: Color(0xFFEF5350),
      title: 'Speed Up!',
      body:
          'The canyon gets faster the further you run. '
          'Gaps become wider and trickier — stay sharp and react fast.\n\n'
          'Beat your best distance and climb the records!',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_current < _slides.length - 1) {
      _pages.nextPage(
          duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _prev() {
    if (_current > 0) {
      _pages.previousPage(
          duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.close,
                    onTap: () => Navigator.of(context).pop(),
                    size: 44,
                  ),
                  const Spacer(),
                  Text('How to Play', style: AppText.title(22)),
                  const Spacer(),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            // Dots
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _current;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? _slides[_current].color
                          : Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
            // Pages
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _current = i),
                itemBuilder: (_, i) => _SlidePage(slide: _slides[i]),
              ),
            ),
            // Navigation buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Row(
                children: [
                  if (_current > 0)
                    Expanded(
                      child: CartoonButton(
                        label: 'Back',
                        icon: Icons.chevron_left,
                        color: Colors.white.withValues(alpha: 0.2),
                        onTap: _prev,
                      ),
                    )
                  else
                    const Expanded(child: SizedBox()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CartoonButton(
                      label:
                          _current < _slides.length - 1 ? 'Next' : 'Got it!',
                      icon: _current < _slides.length - 1
                          ? Icons.chevron_right
                          : Icons.check,
                      onTap: _next,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: slide.color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(color: slide.color, width: 3),
            ),
            child: Icon(slide.icon, color: slide.color, size: 58),
          ),
          const SizedBox(height: 28),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: AppText.title(26, color: slide.color),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12), width: 1),
            ),
            child: Text(
              slide.body,
              textAlign: TextAlign.center,
              style: AppText.body(16, color: Colors.white)
                  .copyWith(height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _Slide {
  const _Slide({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String body;
}
