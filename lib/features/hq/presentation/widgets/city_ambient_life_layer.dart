import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';

/// Renders 60fps living ambient details across the 3D Isometric RTS city:
/// - Parade Ground soldier platoons & patrolling squad
/// - Armored patrol vehicles cruising military citadel roads
/// - Scout patrol helicopter with spinning rotors & ground shadow
/// - River & waterfall shimmer / mist foam
/// - Industrial chimney smoke (Iron Foundry & Oil Refinery) + Solar/Tech glints
/// - Soft drifting clouds & soaring bird flock
/// - Golden construction sparks on currently upgrading buildings
class CityAmbientLifeLayer extends StatefulWidget {
  const CityAmbientLifeLayer({
    required this.buildings,
    required this.serverNowUtc,
    this.foregroundOnly = false,
    super.key,
  });

  final List<PlayerBuilding> buildings;
  final DateTime serverNowUtc;
  final bool foregroundOnly;

  @override
  State<CityAmbientLifeLayer> createState() => _CityAmbientLifeLayerState();
}

class _CityAmbientLifeLayerState extends State<CityAmbientLifeLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Set<String> builtKeys = <String>{
      for (final PlayerBuilding b in widget.buildings) b.buildingKey,
    };
    final List<Offset> upgradingPositions = <Offset>[
      for (final PlayerBuilding b in widget.buildings)
        if (b.isUpgradingAt(widget.serverNowUtc)) b.definition.mapPosition,
    ];

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext _, Widget? _) {
            return CustomPaint(
              size: const Size(
                CityDistrictLayout.worldWidth,
                CityDistrictLayout.worldHeight,
              ),
              painter: widget.foregroundOnly
                  ? _CitySkyAndFxPainter(
                      t: _controller.value,
                      builtKeys: builtKeys,
                      upgradingPositions: upgradingPositions,
                    )
                  : _CityGroundLifePainter(
                      t: _controller.value,
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Drawn BELOW building sprites: river shimmer, waterfall mist,
/// parade ground platoons, and road vehicle patrols.
class _CityGroundLifePainter extends CustomPainter {
  const _CityGroundLifePainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final double tau = t * math.pi * 2.0;
    _drawWaterAndWaterfalls(canvas, tau);
    _drawParadeGroundGarrison(canvas, tau);
    _drawMilitaryRoadPatrols(canvas, t, tau);
  }

  void _drawWaterAndWaterfalls(Canvas canvas, double tau) {
    // 1. River shimmer glints along the lower turquoise river curve
    const List<Offset> riverPoints = <Offset>[
      Offset(210, 2125),
      Offset(365, 2065),
      Offset(610, 1985),
      Offset(840, 1925),
      Offset(1070, 1855),
      Offset(1310, 1755),
      Offset(1455, 1685),
    ];
    for (int i = 0; i < riverPoints.length; i++) {
      final double phase = (t * 6.0 + i * 0.23) % 1.0;
      final double alpha = math.sin(phase * math.pi) * 0.52;
      final Offset p = riverPoints[i] + Offset(phase * 26.0 - 13.0, -phase * 8.0);
      canvas.drawLine(
        p + const Offset(-16, 4),
        p + const Offset(16, -4),
        Paint()
          ..color = const Color(0xFFE0F7FA).withValues(alpha: alpha)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // 2. Top-right cliff waterfall mist (~1340, 220) & bottom-left waterfall mist (~85, 2190)
    const List<Offset> waterfalls = <Offset>[
      Offset(1328, 228),
      Offset(86, 2190),
    ];
    for (int w = 0; w < waterfalls.length; w++) {
      final Offset base = waterfalls[w];
      for (int i = 0; i < 4; i++) {
        final double p = (t * 8.0 + i * 0.25 + w * 0.4) % 1.0;
        final double r = 8.0 + p * 22.0;
        final double alpha = (1.0 - p) * 0.42;
        canvas.drawCircle(
          base + Offset(math.sin(tau * 2 + i) * 7.0, p * 10.0),
          r,
          Paint()..color = const Color(0xFFE0F2FE).withValues(alpha: alpha),
        );
      }
    }
  }

  void _drawParadeGroundGarrison(Canvas canvas, double tau) {
    // Parade Ground is the large concrete diamond on the right of Sector 2 (~1160, 1370)
    final double bob = math.sin(tau * 12.0) * 1.4;
    final Paint shadow = Paint()..color = const Color(0xFF000000).withValues(alpha: 0.30);
    final Paint uniformDark = Paint()..color = const Color(0xFF1E293B);
    final Paint helmetGold = Paint()..color = AppColors.goldBright;
    final Paint helmetCyan = Paint()..color = AppColors.neonTechAccent;

    // Draw 3 neat soldier formation blocks (3x3 squads) standing at attention
    const List<Offset> squadCenters = <Offset>[
      Offset(1085, 1335),
      Offset(1215, 1320),
      Offset(1155, 1410),
    ];
    for (int s = 0; s < squadCenters.length; s++) {
      final Offset c = squadCenters[s];
      final Paint helmet = s == 1 ? helmetCyan : helmetGold;
      for (int row = 0; row < 3; row++) {
        for (int col = 0; col < 3; col++) {
          final double sx = c.dx + (col - row) * 11.5;
          final double sy = c.dy + (col + row) * 6.2;
          final double localBob = ((row + col).isEven ? bob : -bob) * 0.55;
          canvas.drawOval(
            Rect.fromCenter(center: Offset(sx, sy + 3.5), width: 7.5, height: 4.0),
            shadow,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(sx, sy + localBob), width: 5.5, height: 7.0),
              const Radius.circular(1.8),
            ),
            uniformDark,
          );
          canvas.drawCircle(Offset(sx, sy - 4.2 + localBob), 2.5, helmet);
        }
      }
    }

    // 1 patrolling officer walking back and forth in front of the formations
    final double patrolWave = math.sin(tau * 3.0);
    final Offset officerPos = Offset(
      1155.0 + patrolWave * 58.0,
      1455.0 - patrolWave * 28.0,
    );
    final double stepBob = math.sin(tau * 24.0).abs() * 2.0;
    canvas.drawOval(
      Rect.fromCenter(center: officerPos + const Offset(0, 4.5), width: 10, height: 5),
      shadow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: officerPos + Offset(0, -stepBob), width: 6.5, height: 8.5),
        const Radius.circular(2.0),
      ),
      Paint()..color = const Color(0xFF991B1B),
    );
    canvas.drawCircle(officerPos + Offset(0, -5.5 - stepBob), 3.0, helmetGold);
  }

  void _drawMilitaryRoadPatrols(Canvas canvas, double t, double tau) {
    // Paved avenue loop inside Military Citadel connecting gate -> barracks -> parade ground
    const List<Offset> roadWaypoints = <Offset>[
      Offset(768, 1280),
      Offset(768, 1410),
      Offset(935, 1495),
      Offset(1120, 1580),
      Offset(935, 1495),
      Offset(768, 1410),
      Offset(540, 1525),
      Offset(375, 1435),
      Offset(540, 1525),
      Offset(768, 1410),
    ];

    for (int v = 0; v < 2; v++) {
      final double progress = (t * 2.0 + v * 0.5) % 1.0;
      final double scaled = progress * (roadWaypoints.length - 1);
      final int idx = scaled.floor().clamp(0, roadWaypoints.length - 2);
      final double localT = scaled - idx;
      final Offset a = roadWaypoints[idx];
      final Offset b = roadWaypoints[idx + 1];
      final Offset pos = Offset.lerp(a, b, localT) ?? a;
      final double angle = math.atan2(b.dy - a.dy, b.dx - a.dx);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle);

      // Soft shadow
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-1, 3), width: 22, height: 12),
        Paint()..color = const Color(0xFF000000).withValues(alpha: 0.34),
      );
      // Armored patrol vehicle body
      final RRect body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 19, height: 10),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFF334155));
      canvas.drawRRect(
        body,
        Paint()
          ..color = const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      // Gold or cyan roof tactical stripe
      canvas.drawRect(
        Rect.fromCenter(center: const Offset(-1, 0), width: 7, height: 5.5),
        Paint()..color = v == 0 ? AppColors.goldBright : AppColors.neonTechAccent,
      );
      // Subtle headlights beam
      canvas.drawCircle(
        const Offset(10.5, -2.5),
        1.8,
        Paint()..color = const Color(0xFFFEF08A).withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        const Offset(10.5, 2.5),
        1.8,
        Paint()..color = const Color(0xFFFEF08A).withValues(alpha: 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CityGroundLifePainter oldDelegate) =>
      oldDelegate.t != t;
}

/// Drawn ABOVE building sprites: industrial smoke, construction sparks,
/// scout helicopter patrol, drifting sunlit clouds, and soaring birds.
class _CitySkyAndFxPainter extends CustomPainter {
  const _CitySkyAndFxPainter({
    required this.t,
    required this.builtKeys,
    required this.upgradingPositions,
  });

  final double t;
  final Set<String> builtKeys;
  final List<Offset> upgradingPositions;

  @override
  void paint(Canvas canvas, Size size) {
    final double tau = t * math.pi * 2.0;
    _drawIndustrialSmokeAndEnergy(canvas, tau);
    _drawConstructionSparks(canvas, tau);
    _drawPatrolHelicopter(canvas, tau);
    _drawSoaringBirds(canvas, size, tau);
    _drawDriftingClouds(canvas, size);
  }

  void _drawIndustrialSmokeAndEnergy(Canvas canvas, double tau) {
    // Chimney smoke rising from Iron Foundry & Oil Refinery if built
    final List<Offset> chimneys = <Offset>[
      if (builtKeys.contains('iron_foundry')) const Offset(925, 2078),
      if (builtKeys.contains('iron_foundry')) const Offset(972, 2088),
      if (builtKeys.contains('oil_refinery')) const Offset(895, 2412),
    ];

    for (int c = 0; c < chimneys.length; c++) {
      final Offset origin = chimneys[c];
      for (int i = 0; i < 5; i++) {
        final double p = (t * 4.5 + i * 0.20 + c * 0.33) % 1.0;
        final double dx = p * 34.0 + math.sin(tau * 3.0 + i) * 6.0;
        final double dy = -p * 78.0;
        final double r = 6.0 + p * 18.0;
        final double alpha = (1.0 - p) * 0.28;
        canvas.drawCircle(
          origin + Offset(dx, dy),
          r,
          Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: alpha),
        );
      }
    }

    // Subtle pulsing energy halo on Solar Power & Research Center if built
    final List<Offset> techNodes = <Offset>[
      if (builtKeys.contains('solar_power')) const Offset(1236, 2310),
      if (builtKeys.contains('research_center')) const Offset(284, 515),
    ];
    for (int n = 0; n < techNodes.length; n++) {
      final double p = (t * 6.0 + n * 0.5) % 1.0;
      final double r = 14.0 + p * 36.0;
      final double alpha = (1.0 - p) * 0.38;
      canvas.drawCircle(
        techNodes[n],
        r,
        Paint()
          ..color = AppColors.neonTechAccent.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  void _drawConstructionSparks(Canvas canvas, double tau) {
    for (final Offset center in upgradingPositions) {
      for (int i = 0; i < 8; i++) {
        final double p = (t * 10.0 + i * 0.125) % 1.0;
        final double a = (i * math.pi / 4.0) + tau * 1.5;
        final double dist = 16.0 + p * 44.0;
        final Offset spark = center +
            Offset(math.cos(a) * dist, -20.0 - p * 36.0 + math.sin(a) * dist * 0.4);
        canvas.drawCircle(
          spark,
          3.2 * (1.0 - p * 0.5),
          Paint()
            ..color = (i.isEven ? AppColors.goldBright : AppColors.neonTechAccent)
                .withValues(alpha: (1.0 - p) * 0.9),
        );
      }
    }
  }

  void _drawPatrolHelicopter(Canvas canvas, double tau) {
    // Smooth figure-8 patrol loop over Upper Plateau & Military Citadel
    final double cx = 768.0 + math.sin(tau) * 440.0;
    final double cy = 960.0 + math.sin(tau * 2.0) * 320.0;
    final double vx = math.cos(tau) * 440.0;
    final double vy = math.cos(tau * 2.0) * 640.0;
    final double angle = math.atan2(vy, vx);

    // Distant soft shadow on ground below chopper
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 38, cy + 54), width: 34, height: 18),
      Paint()..color = const Color(0xFF000000).withValues(alpha: 0.16),
    );

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(angle);

    // Tail boom & tail rotor
    canvas.drawLine(
      const Offset(-4, 0),
      const Offset(-24, 0),
      Paint()
        ..color = const Color(0xFF1E293B)
        ..strokeWidth = 3.2,
    );
    canvas.drawLine(
      const Offset(-23, -5),
      const Offset(-23, 5),
      Paint()
        ..color = AppColors.goldBright
        ..strokeWidth = 2.0,
    );

    // Fuselage body
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(2, 0), width: 22, height: 11),
      Paint()..color = const Color(0xFF334155),
    );
    // Tinted glass cockpit
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(7, 0), width: 10, height: 7.5),
      Paint()..color = AppColors.neonTechAccent.withValues(alpha: 0.85),
    );

    // Fast spinning main rotor disc + blades
    final double rotorA = tau * 38.0;
    canvas.drawCircle(
      const Offset(2, 0),
      19.0,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14),
    );
    for (int b = 0; b < 2; b++) {
      final double ba = rotorA + b * math.pi * 0.5;
      canvas.drawLine(
        Offset(2 + math.cos(ba) * 19, math.sin(ba) * 19),
        Offset(2 - math.cos(ba) * 19, -math.sin(ba) * 19),
        Paint()
          ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.75)
          ..strokeWidth = 1.8,
      );
    }
    canvas.restore();
  }

  void _drawSoaringBirds(Canvas canvas, Size size, double tau) {
    final double progress = (t * 1.5 + 0.15) % 1.0;
    final double baseX = -80.0 + progress * (size.width + 180.0);
    final double baseY = 480.0 + math.sin(tau * 2.0) * 70.0;
    final double flap = math.sin(tau * 34.0) * 3.8;
    final Paint birdPaint = Paint()
      ..color = const Color(0xFF1E293B).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    const List<Offset> flockOffsets = <Offset>[
      Offset(0, 0),
      Offset(-22, -14),
      Offset(-20, 15),
      Offset(-44, -26),
      Offset(-42, 28),
    ];
    for (int i = 0; i < flockOffsets.length; i++) {
      final Offset p = Offset(baseX, baseY) + flockOffsets[i];
      final double f = i.isEven ? flap : -flap;
      final Path wing = Path()
        ..moveTo(p.dx - 7, p.dy - f)
        ..quadraticBezierTo(p.dx - 2, p.dy - 3, p.dx, p.dy)
        ..quadraticBezierTo(p.dx + 2, p.dy - 3, p.dx + 7, p.dy - f);
      canvas.drawPath(wing, birdPaint);
    }
  }

  void _drawDriftingClouds(Canvas canvas, Size size) {
    const List<({double y, double speed, double scale, double offset})> clouds =
        <({double y, double speed, double scale, double offset})>[
      (y: 340, speed: 1.0, scale: 1.25, offset: 0.10),
      (y: 1280, speed: 1.0, scale: 1.05, offset: 0.55),
      (y: 2200, speed: 1.0, scale: 1.15, offset: 0.82),
    ];

    for (final ({double y, double speed, double scale, double offset}) c
        in clouds) {
      final double p = (t * c.speed + c.offset) % 1.0;
      final double cx = -240.0 + p * (size.width + 480.0);
      final double cy = c.y;
      final double s = c.scale;
      final Paint cloudShadow = Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.11);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: 220 * s, height: 68 * s),
        cloudShadow,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - 52 * s, cy + 12 * s),
          width: 140 * s,
          height: 50 * s,
        ),
        cloudShadow,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + 58 * s, cy + 10 * s),
          width: 150 * s,
          height: 52 * s,
        ),
        cloudShadow,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CitySkyAndFxPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.upgradingPositions.length !=
          upgradingPositions.length ||
      oldDelegate.builtKeys.length != builtKeys.length;
}
