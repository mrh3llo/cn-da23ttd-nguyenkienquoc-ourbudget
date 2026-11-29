import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class LaunchSplash extends StatefulWidget {
  const LaunchSplash({super.key});

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Semantics(
        label: 'Đang mở OurBudget',
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: AnimatedBuilder(
            animation: _motion,
            child: Image.asset(
              'assets/icons/our-budget-wordmark.png',
              width: 230,
              excludeFromSemantics: true,
            ),
            builder: (context, logo) {
              if (MediaQuery.disableAnimationsOf(context)) return logo!;
              final float = math.sin(_motion.value * 2 * math.pi);
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                child: logo,
                builder: (context, progress, logo) => Opacity(
                  opacity: progress,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - progress) - 7 * float),
                    child: Transform.scale(
                      scale: 0.92 + 0.08 * progress,
                      child: logo,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
