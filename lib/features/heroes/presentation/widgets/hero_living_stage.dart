import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';

/// Cinematic 60fps hero showcase stage:
/// - Natural poised commander breathing anchored at bottomCenter (boots planted)
/// - Soft volumetric floor mist & studio key-light beam
/// - Depth-of-field blurred bokeh dust motes drifting slowly upward
/// - Subtle diagonal metallic rim-light sheen sweeping periodically
/// - Dramatic slide + scale transition when switching heroes
/// - Cinematic blurred shockwave & golden dust burst on level/star/skill upgrade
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
      duration: const Duration(seconds: 8),
    )..repeat();
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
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
          // 1. Studio key-light beam, volumetric pedestal haze, & far bokeh dust
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _ambientCtrl,
              builder: (BuildContext _, Widget? _) {
                return CustomPaint(
                  painter: _HeroCinematicBackdropPainter(
                    t: _ambientCtrl.value,
                    rarityColor: rarityColor,
                    accentColor: classAccent,
                    isUnlocked: widget.isUnlocked,
                  ),
                );
              },
            ),
          ),

          // 2. Natural poised breathing hero portrait with smooth switch transition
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
                  begin: const Offset(0.06, 0.0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: slide,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.96, end: 1.0)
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
                  // Slow, realistic 4-second breathing cycle (2 breaths per 8s)
                  final double breath =
                      math.sin(_ambientCtrl.value * math.pi * 4.0);
                  final double scaleY = 1.0 + (breath * 0.0075);
                  final double scaleX = 1.0 - (breath * 0.0020);
                  final double floatY = -breath * 1.1;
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

          // 3. Foreground cinematic lens bokeh dust & subtle rim-light sheen
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _ambientCtrl,
              builder: (BuildContext _, Widget? _) {
                return CustomPaint(
                  painter: _HeroForegroundAtmospherePainter(
                    t: _ambientCtrl.value,
                    rarityColor: rarityColor,
                    isUnlocked: widget.isUnlocked,
                  ),
                );
              },
            ),
          ),

          // 4. One-shot Cinematic Upgrade / Star-Up Shockwave Burst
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

class _HeroCinematicBackdropPainter extends CustomPainter {
  const _HeroCinematicBackdropPainter({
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
    final double intensity = isUnlocked ? 1.0 : 0.32;
    final Offset pedestalCenter = Offset(size.width * 0.5, size.height * 0.90);
    final double ringW = math.min(size.width * 0.72, 260.0);
    final double ringH = ringW * 0.22;

    // 1. Soft angled volumetric studio key-light behind commander
    final Rect beamRect = Rect.fromLTWH(
      size.width * 0.16,
      0,
      size.width * 0.68,
      size.height * 0.96,
    );
    final double lightBreath = 0.88 + 0.12 * math.sin(tau * 2.0);
    canvas.drawRect(
      beamRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.18, -0.35),
          radius: 0.95,
          colors: <Color>[
            rarityColor.withValues(alpha: 0.16 * intensity * lightBreath),
            accentColor.withValues(alpha: 0.06 * intensity * lightBreath),
            const Color(0x00000000),
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(beamRect),
    );

    // 2. Soft low-lying volumetric pedestal haze hugging the base
    final double mistShift = math.sin(tau) * 14.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: pedestalCenter + Offset(mistShift, 2.0),
        width: ringW * 1.12,
        height: ringH * 1.45,
      ),
      Paint()
        ..color = rarityColor.withValues(alpha: 0.16 * intensity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22.0),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: pedestalCenter + Offset(-mistShift * 0.7, 4.0),
        width: ringW * 0.78,
        height: ringH * 0.90,
      ),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.08 * intensity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14.0),
    );

    // 3. Soft distant bokeh dust motes drifting upward behind the commander
    for (int i = 0; i < 10; i++) {
      final double p = (t * (0.75 + (i % 3) * 0.25) + i * 0.113) % 1.0;
      final double spreadX = ((i * 67 + 19) % 100) / 100.0;
      final double x = size.width * (0.14 + spreadX * 0.72) +
          math.sin(tau * 1.5 + i) * 14.0;
      final double y = size.height * (0.94 - p * 0.86);
      final double alpha = math.sin(p * math.pi) * 0.36 * intensity;
      final double r = 2.6 + (i % 3) * 1.4;
      final Color col = i % 3 == 0 ? AppColors.goldBright : rarityColor;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = col.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.5 + (i % 3) * 1.2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroCinematicBackdropPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.rarityColor != rarityColor ||
      oldDelegate.isUnlocked != isUnlocked;
}

class _HeroForegroundAtmospherePainter extends CustomPainter {
  const _HeroForegroundAtmospherePainter({
    required this.t,
    required this.rarityColor,
    required this.isUnlocked,
  });

  final double t;
  final Color rarityColor;
  final bool isUnlocked;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isUnlocked) {
      return;
    }
    final double tau = t * math.pi * 2.0;

    // 1. Out-of-focus foreground lens bokeh dust motes for true 3D camera depth
    for (int i = 0; i < 5; i++) {
      final double p = (t * (1.0 + (i % 2) * 0.5) + i * 0.21) % 1.0;
      final double x = size.width * (0.12 + ((i * 43 + 11) % 76) / 100.0) +
          math.cos(tau + i * 1.7) * 18.0;
      final double y = size.height * (0.96 - p * 0.92);
      final double alpha = math.sin(p * math.pi) * 0.22;
      final double r = 5.0 + (i % 3) * 2.5;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = (i.isEven ? const Color(0xFFFFF3C4) : rarityColor)
              .withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
      );
    }

    // 2. Subtle periodic diagonal metallic light sheen sweeping across stage
    // Fires smoothly during [0.0..0.28] of each 8s cycle, resting cleanly the rest
    if (t < 0.28) {
      final double sweepT = t / 0.28;
      final double xPos = -size.width * 0.4 + sweepT * (size.width * 1.8);
      final double alpha = math.sin(sweepT * math.pi) * 0.11;
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.translate(xPos, 0);
      canvas.rotate(0.32);
      final Rect sheenRect = Rect.fromLTWH(-46.0, -40.0, 92.0, size.height + 80.0);
      canvas.drawRect(
        sheenRect,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0x00FFFFFF),
              const Color(0xFFFFFFFF).withValues(alpha: alpha),
              const Color(0x00FFFFFF),
            ],
          ).createShader(sheenRect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _HeroForegroundAtmospherePainter oldDelegate) =>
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
    final Offset center = Offset(size.width * 0.5, size.height * 0.54);
    final double eased = Curves.easeOutCubic.transform(progress);
    final double alpha = (1.0 - eased).clamp(0.0, 1.0);
    final double r = 28.0 + eased * (size.width * 0.52);

    // Soft blurred cinematic flash & expanding shockwave halo
    canvas.drawCircle(
      center,
      r * 0.65,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22.0),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = color.withValues(alpha: alpha * 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * (1.0 - eased * 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    for (int i = 0; i < 12; i++) {
      final double a = (i / 12.0) * math.pi * 2.0 + eased * 0.45;
      final double d = 22.0 + eased * 124.0;
      canvas.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d),
        3.2 * alpha,
        Paint()
          ..color = AppColors.goldBright.withValues(alpha: alpha * 0.92)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroCelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
