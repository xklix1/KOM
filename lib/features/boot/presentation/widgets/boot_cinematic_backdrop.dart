import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';

/// Full-bleed illustrated key art backdrop brought to life with smooth 60fps
/// Ken Burns camera drift, sweeping volumetric light beams, and rising golden
/// tactical ember particles.
class BootCinematicBackdrop extends StatefulWidget {
  const BootCinematicBackdrop({super.key});

  @override
  State<BootCinematicBackdrop> createState() => _BootCinematicBackdropState();
}

class _BootCinematicBackdropState extends State<BootCinematicBackdrop>
    with TickerProviderStateMixin {
  late final AnimationController _cameraController;
  late final AnimationController _fxController;

  @override
  void initState() {
    super.initState();
    _cameraController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
    _fxController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _fxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF0A0E17)),
          // 1. Cinematic Ken Burns zoom + gentle horizontal camera pan
          AnimatedBuilder(
            animation: _cameraController,
            builder: (BuildContext context, Widget? child) {
              final double t = Curves.easeInOutSine.transform(
                _cameraController.value,
              );
              final double scale = 1.03 + (t * 0.085);
              final double dx = (t - 0.5) * 18.0;
              final double dy = math.sin(t * math.pi) * -6.0;
              return Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: const Alignment(0, -0.15),
                  child: child,
                ),
              );
            },
            child: Image.asset(
              'assets/images/boot/boot_key_art.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.15),
              gaplessPlayback: true,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) {
                return const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        AppColors.bgNightSky,
                        AppColors.bgCityGround,
                        AppColors.bgNightSky,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // 2. Living atmospheric light sweeps, horizon pulse & rising embers
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _fxController,
              builder: (BuildContext context, Widget? _) {
                return CustomPaint(
                  painter: _BootLivingAtmospherePainter(
                    phase: _fxController.value,
                  ),
                );
              },
            ),
          ),

          // 3. Soft top atmospheric shadow for version labels and support emblem.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.bgNightSky.withValues(alpha: 0.68),
                  AppColors.bgNightSky.withValues(alpha: 0.16),
                  Colors.transparent,
                ],
                stops: const <double>[0.0, 0.18, 0.34],
              ),
            ),
          ),

          // 4. Deep bottom vignette so frameless loading bar & tips remain crisp.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.transparent,
                  const Color(0xFF070B14).withValues(alpha: 0.42),
                  const Color(0xFF070B14).withValues(alpha: 0.86),
                  const Color(0xFF060911),
                ],
                stops: const <double>[0.58, 0.74, 0.89, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BootLivingAtmospherePainter extends CustomPainter {
  const _BootLivingAtmospherePainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // A. Sweeping volumetric tactical spotlight across the sky
    final double beamX = w * (-0.25 + (phase * 1.5));
    final Paint beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AppColors.goldBright.withValues(alpha: 0.0),
          AppColors.goldBright.withValues(alpha: 0.09),
          AppColors.neonTechAccent.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(beamX - 90, 0, 180, h * 0.72));

    final Path beamPath = Path()
      ..moveTo(beamX - 24, 0)
      ..lineTo(beamX + 44, 0)
      ..lineTo(beamX + 135, h * 0.72)
      ..lineTo(beamX - 85, h * 0.72)
      ..close();
    canvas.drawPath(beamPath, beamPaint);

    // B. Subtle pulsing warm horizon aura
    final double pulse = 0.5 + 0.5 * math.sin(phase * math.pi * 2);
    final Paint auraPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, 0.42),
        radius: 0.72,
        colors: <Color>[
          AppColors.goldPrimary.withValues(alpha: 0.14 + pulse * 0.07),
          AppColors.neonTechAccent.withValues(alpha: 0.05 + pulse * 0.03),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), auraPaint);

    // C. 28 rising golden embers & cyan tactical dust motes
    const int count = 28;
    for (int i = 0; i < count; i++) {
      final double seed = (i * 0.3719) % 1.0;
      final double speed = 0.65 + (i % 4) * 0.22;
      final double progress = (phase * speed + seed) % 1.0;
      final double y = h * (0.95 - progress * 0.85);
      final double baseX = w * (((i * 0.193) + 0.07) % 0.92 + 0.04);
      final double sway =
          math.sin((progress * math.pi * 3.0) + i * 1.1) * (10.0 + (i % 3) * 6.0);
      final double x = baseX + sway;

      final double fadeIn = (progress / 0.15).clamp(0.0, 1.0);
      final double fadeOut = ((1.0 - progress) / 0.22).clamp(0.0, 1.0);
      final double twinkle =
          0.55 + 0.45 * math.sin(phase * math.pi * 6.0 + i * 2.3);
      final double alpha = (fadeIn * fadeOut * twinkle * 0.82).clamp(0.0, 0.85);
      final double radius = 1.4 + (i % 3) * 0.95;
      final Color particleColor = i % 5 == 0
          ? AppColors.neonTechAccent
          : (i % 2 == 0 ? AppColors.goldBright : const Color(0xFFFFA94D));

      canvas.drawCircle(
        Offset(x, y),
        radius * 2.3,
        Paint()..color = particleColor.withValues(alpha: alpha * 0.24),
      );
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = particleColor.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BootLivingAtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
