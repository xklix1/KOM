import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';

/// Living 60fps Conquerors hero showcase stage:
/// - Rotating rarity energy ring & pulsing pedestal aura
/// - Rising glowing embers/sparks in rarity/class color
/// - Subtle organic idle breathing anchored at bottomCenter (boots stay planted)
/// - Dramatic slide + scale transition when switching heroes
/// - Golden shockwave burst when hero level/stars/skills increase
class HeroLivingStage extends StatefulWidget {
  const HeroLivingStage({
    required this.heroKey,
    required this.definition,
    required this.isUnlocked,
    required this.celebrationNonce,
    super.key,
  });

  final String heroKey;
  final HeroDefinition definition;
  final bool isUnlocked;
  final int celebrationNonce;

  @override
  State<HeroLivingStage> createState() => _HeroLivingStageState();
}

class _HeroLivingStageState extends State<HeroLivingStage>
    with TickerProviderStateMixin {
  late final AnimationController _ambientCtrl;
  late final AnimationController _burstCtrl;

  @override
  void initState() {
    super.initState();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didUpdateWidget(covariant HeroLivingStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.celebrationNonce != widget.celebrationNonce &&
        widget.celebrationNonce > 0) {
      _burstCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ambientCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color rarityColor = widget.definition.rarity.color;
    final Color classAccent = widget.definition.accentColor;

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // 1. Background rotating pedestal rune aura & rising sparks
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _ambientCtrl,
              builder: (BuildContext _, Widget? _) {
                return CustomPaint(
                  painter: _HeroAuraAndParticlesPainter(
                    t: _ambientCtrl.value,
                    rarityColor: rarityColor,
                    accentColor: classAccent,
                    isUnlocked: widget.isUnlocked,
                  ),
                );
              },
            ),
          ),

          // 2. Living breathing hero portrait with dramatic hero-switch transition
          Positioned(
            top: 6,
            left: 48,
            right: 48,
            bottom: 4,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) {
                final Animation<Offset> slide = Tween<Offset>(
                  begin: const Offset(0.08, 0.0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: slide,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.94, end: 1.0)
                          .animate(animation),
                      child: child,
                    ),
                  ),
                );
              },
              child: AnimatedBuilder(
                key: ValueKey<String>(widget.heroKey),
                animation: _ambientCtrl,
                builder: (BuildContext _, Widget? child) {
                  // 2 calm breaths per 6s cycle (3s per breath)
                  final double breath =
                      math.sin(_ambientCtrl.value * math.pi * 4.0);
                  final double scaleY = 1.0 + (breath * 0.013);
                  final double scaleX = 1.0 - (breath * 0.004);
                  final double floatY = -breath * 2.4;
                  return Transform.translate(
                    offset: Offset(0, floatY),
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                      child: child,
                    ),
                  );
                },
                child: Opacity(
                  opacity: widget.isUnlocked ? 1.0 : 0.48,
                  child: Image.asset(
                    widget.definition.assetPath,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        Center(
                      child: HeroPortraitAvatar(
                        heroKey: widget.heroKey,
                        size: 140,
                        isLocked: !widget.isUnlocked,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3. One-shot Golden Upgrade / Star-Up Celebration Shockwave
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _burstCtrl,
              builder: (BuildContext _, Widget? _) {
                if (!_burstCtrl.isAnimating && _burstCtrl.value == 0.0) {
                  return const SizedBox.shrink();
                }
                if (_burstCtrl.value >= 1.0) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _HeroCelebrationBurstPainter(
                    progress: _burstCtrl.value,
                    color: rarityColor,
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

class _HeroAuraAndParticlesPainter extends CustomPainter {
  const _HeroAuraAndParticlesPainter({
    required this.t,
    required this.rarityColor,
    required this.accentColor,
    required this.isUnlocked,
  });

  final double t;
  final Color rarityColor;
  final Color accentColor;
  final bool isUnlocked;

  @override
  void paint(Canvas canvas, Size size) {
    final double tau = t * math.pi * 2.0;
    final double intensity = isUnlocked ? 1.0 : 0.35;
    final Offset pedestalCenter = Offset(size.width * 0.5, size.height * 0.88);
    final double ringW = math.min(size.width * 0.62, 230.0);
    final double ringH = ringW * 0.24;

    // 1. Pulsing glowing ellipse on stone pedestal
    final double pulse = 0.85 + 0.15 * math.sin(tau * 2.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: pedestalCenter,
        width: ringW * pulse,
        height: ringH * pulse,
      ),
      Paint()
        ..color = rarityColor.withValues(alpha: 0.16 * intensity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // 2. Rotating segmented tech-gold halo ring around pedestal
    final Paint ringPaint = Paint()
      ..color = rarityColor.withValues(alpha: 0.52 * intensity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (int seg = 0; seg < 6; seg++) {
      final double startA = tau + (seg * math.pi / 3.0);
      canvas.drawArc(
        Rect.fromCenter(
          center: pedestalCenter,
          width: ringW * 0.94,
          height: ringH * 0.94,
        ),
        startA,
        0.38,
        false,
        ringPaint,
      );
    }

    // 3. Soft vertical spotlight beam behind hero
    final Rect beamRect = Rect.fromLTWH(
      size.width * 0.26,
      0,
      size.width * 0.48,
      size.height * 0.92,
    );
    canvas.drawRect(
      beamRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[
            rarityColor.withValues(alpha: 0.16 * intensity),
            accentColor.withValues(alpha: 0.05 * intensity),
            const Color(0x00000000),
          ],
        ).createShader(beamRect),
    );

    // 4. 14 Rising glowing sparks/embers floating upward
    for (int i = 0; i < 14; i++) {
      final double p = (t * (1.0 + (i % 3) * 0.5) + i * 0.137) % 1.0;
      final double spreadX = ((i * 73) % 100) / 100.0;
      final double x = size.width * (0.18 + spreadX * 0.64) +
          math.sin(tau * 2.0 + i) * 10.0;
      final double y = size.height * (0.94 - p * 0.88);
      final double alpha = math.sin(p * math.pi) * 0.72 * intensity;
      final double r = (i.isEven ? 2.4 : 1.7) * (1.0 - p * 0.4);
      final Color sparkColor = i % 3 == 0 ? AppColors.goldBright : rarityColor;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = sparkColor.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroAuraAndParticlesPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.rarityColor != rarityColor ||
      oldDelegate.isUnlocked != isUnlocked;
}

class _HeroCelebrationBurstPainter extends CustomPainter {
  const _HeroCelebrationBurstPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.52);
    final double eased = Curves.easeOutCubic.transform(progress);
    final double alpha = (1.0 - eased).clamp(0.0, 1.0);
    final double r = 24.0 + eased * (size.width * 0.48);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 * (1.0 - eased * 0.6),
    );
    for (int i = 0; i < 10; i++) {
      final double a = (i / 10.0) * math.pi * 2.0 + eased * 0.6;
      final double d = 18.0 + eased * 110.0;
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d),
        3.6 * alpha,
        Paint()..color = AppColors.goldBright.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroCelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
