import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';

/// Shared decoded sprite cache for photorealistic 3D city ambient units
/// (tanks, APCs, supply convoys, and gunship patrol helicopter).
final class _CityUnitSpriteCache {
  static final Map<String, ui.Image> _images = <String, ui.Image>{};
  static final Set<String> _loading = <String>{};

  static ui.Image? get(String path) => _images[path];

  static Future<void> ensureLoaded(
    List<String> paths,
    VoidCallback onAnyLoaded,
  ) async {
    bool loadedAny = false;
    for (final String path in paths) {
      if (_images.containsKey(path) || _loading.contains(path)) {
        continue;
      }
      _loading.add(path);
      try {
        final ByteData data = await rootBundle.load(path);
        final ui.Codec codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(),
        );
        final ui.FrameInfo frame = await codec.getNextFrame();
        _images[path] = frame.image;
        loadedAny = true;
      } on Object catch (_) {
        // Headless widget tests without image codecs fall back safely.
      } finally {
        _loading.remove(path);
      }
    }
    if (loadedAny) {
      onAnyLoaded();
    }
  }
}

/// Renders cinematic 60fps photorealistic ambient life across the 3D RTS city:
/// - Ground layer (below buildings):
///   - Soft blurred river specular shimmer & waterfall spray mist
///   - Real 3D Battle Tanks & APCs stationed on the Parade Ground
///   - Real 3D Armored APC patrolling the Military Citadel avenue
///   - Real 3D Armored Supply Convoy truck running industrial district logistics
/// - Foreground layer (above buildings):
///   - Volumetric golden-hour sunbeams matching top-left 3D lighting
///   - Soft Gaussian-blurred drifting cloud shadows gliding over the islands
///   - Wind-sheared blurred smoke plumes rising from Iron Foundry & Oil Refinery
///   - Real 3D Attack Gunship Helicopter flying patrol with distant shadow & rotor blur
///   - Subtle warm welding sparks & work-light glow on upgrading buildings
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
      duration: const Duration(seconds: 32),
    )..repeat();

    final List<String> needed = widget.foregroundOnly
        ? const <String>[GameAssets.cityChopper3d]
        : const <String>[
            GameAssets.marchTank3d,
            GameAssets.marchApc3d,
            GameAssets.marchConvoy3d,
          ];
    unawaited(
      _CityUnitSpriteCache.ensureLoaded(needed, () {
        if (mounted) {
          setState(() {});
        }
      }),
    );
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
                      chopperImage:
                          _CityUnitSpriteCache.get(GameAssets.cityChopper3d),
                    )
                  : _CityGroundLifePainter(
                      t: _controller.value,
                      tankImage:
                          _CityUnitSpriteCache.get(GameAssets.marchTank3d),
                      apcImage:
                          _CityUnitSpriteCache.get(GameAssets.marchApc3d),
                      convoyImage:
                          _CityUnitSpriteCache.get(GameAssets.marchConvoy3d),
                    ),
            );
          },
        ),
      ),
    );
  }
}

void _drawRealIsometricSprite({
  required Canvas canvas,
  required ui.Image image,
  required Offset center,
  required double size,
  required bool flipX,
  double slopeTilt = 0.0,
  double bobY = 0.0,
  Offset shadowOffset = const Offset(3.0, 10.0),
  double shadowAlpha = 0.36,
  double shadowBlur = 7.0,
  double opacity = 1.0,
}) {
  // Soft Gaussian-blurred isometric contact / altitude shadow
  canvas.drawOval(
    Rect.fromCenter(
      center: center + shadowOffset,
      width: size * 0.78,
      height: size * 0.36,
    ),
    Paint()
      ..color = const Color(0xFF060A10).withValues(alpha: shadowAlpha * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur),
  );

  canvas.save();
  canvas.translate(center.dx, center.dy + bobY);
  if (flipX) {
    canvas.scale(-1.0, 1.0);
  }
  if (slopeTilt.abs() > 0.004) {
    canvas.rotate(slopeTilt);
  }
  final Rect src = Rect.fromLTWH(
    0,
    0,
    image.width.toDouble(),
    image.height.toDouble(),
  );
  final Rect dst = Rect.fromCenter(
    center: Offset.zero,
    width: size,
    height: size,
  );
  canvas.drawImageRect(
    image,
    src,
    dst,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity),
  );
  canvas.restore();
}

/// Drawn BELOW building sprites: realistic blurred water reflections,
/// waterfall mist, 3D Parade Ground armored garrison, and 3D road patrols.
class _CityGroundLifePainter extends CustomPainter {
  const _CityGroundLifePainter({
    required this.t,
    required this.tankImage,
    required this.apcImage,
    required this.convoyImage,
  });

  final double t;
  final ui.Image? tankImage;
  final ui.Image? apcImage;
  final ui.Image? convoyImage;

  @override
  void paint(Canvas canvas, Size size) {
    final double tau = t * math.pi * 2.0;
    _drawWaterSpecularAndMist(canvas, tau);
    _drawParadeGroundArmor(canvas, tau);
    _drawRoadVehiclePatrols(canvas, tau);
  }

  void _drawWaterSpecularAndMist(Canvas canvas, double tau) {
    // 1. Soft sunlit specular water ripples along the lower turquoise river
    const List<Offset> riverPoints = <Offset>[
      Offset(215, 2125),
      Offset(390, 2055),
      Offset(615, 1982),
      Offset(845, 1922),
      Offset(1075, 1852),
      Offset(1315, 1752),
      Offset(1445, 1690),
    ];
    for (int i = 0; i < riverPoints.length; i++) {
      final double phase = (t * 4.0 + i * 0.19) % 1.0;
      final double alpha = math.sin(phase * math.pi) * 0.34;
      final Offset p = riverPoints[i] + Offset(phase * 28.0 - 14.0, -phase * 8.0);
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 42.0, height: 8.0),
        Paint()
          ..color = const Color(0xFFE0F7FA).withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
      );
    }

    // 2. Soft billowing plunge-pool mist at both cliff waterfalls
    const List<Offset> waterfalls = <Offset>[
      Offset(1328, 232),
      Offset(88, 2188),
    ];
    for (int w = 0; w < waterfalls.length; w++) {
      final Offset base = waterfalls[w];
      for (int i = 0; i < 4; i++) {
        final double p = (t * 5.0 + i * 0.25 + w * 0.37) % 1.0;
        final double r = 14.0 + p * 26.0;
        final double alpha = math.sin(p * math.pi) * 0.28;
        canvas.drawCircle(
          base + Offset(math.sin(tau * 2.0 + i) * 9.0, p * 14.0 - 4.0),
          r,
          Paint()
            ..color = const Color(0xFFEFF6FF).withValues(alpha: alpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0),
        );
      }
    }
  }

  void _drawParadeGroundArmor(Canvas canvas, double tau) {
    // Parade Ground concrete plaza on the right of Military Citadel (~1160, 1370)
    final ui.Image? tank = tankImage;
    final ui.Image? apc = apcImage;
    if (tank == null && apc == null) {
      return;
    }

    final double idleHum = math.sin(tau * 22.0) * 0.35;

    // 2 Heavy 3D Battle Tanks + 2 Armored 3D APCs parked in crisp parade ranks
    final List<({Offset pos, ui.Image? img, double size, bool flipX, double phase})>
        parked = <({
          Offset pos,
          ui.Image? img,
          double size,
          bool flipX,
          double phase,
        })>[
      (pos: const Offset(1105, 1320), img: tank, size: 78.0, flipX: false, phase: 0.0),
      (pos: const Offset(1195, 1358), img: tank, size: 78.0, flipX: false, phase: 1.7),
      (pos: const Offset(1048, 1388), img: apc, size: 64.0, flipX: false, phase: 2.8),
      (pos: const Offset(1135, 1425), img: apc, size: 64.0, flipX: false, phase: 4.2),
    ];

    for (final ({
          Offset pos,
          ui.Image? img,
          double size,
          bool flipX,
          double phase,
        }) u in parked) {
      if (u.img == null) {
        continue;
      }
      _drawRealIsometricSprite(
        canvas: canvas,
        image: u.img!,
        center: u.pos,
        size: u.size,
        flipX: u.flipX,
        bobY: math.sin(tau * 20.0 + u.phase) * 0.28 + idleHum * 0.25,
        shadowOffset: Offset(3.0, u.size * 0.16),
        shadowAlpha: 0.34,
        shadowBlur: 6.0,
      );
    }
  }

  void _drawRoadVehiclePatrols(Canvas canvas, double tau) {
    // 1. Armored 3D APC patrolling the Military Citadel paved avenue loop
    if (apcImage != null) {
      const List<Offset> militaryRoad = <Offset>[
        Offset(768, 1275),
        Offset(768, 1412),
        Offset(935, 1495),
        Offset(1105, 1575),
        Offset(935, 1495),
        Offset(768, 1412),
        Offset(545, 1525),
        Offset(380, 1438),
        Offset(545, 1525),
        Offset(768, 1412),
      ];
      _drawPatrollingUnit(
        canvas: canvas,
        image: apcImage!,
        waypoints: militaryRoad,
        progress: (t * 1.0) % 1.0,
        size: 62.0,
        tau: tau,
      );
    }

    // 2. Armored 3D Supply Convoy running logistics in the Industrial Resource Bay
    if (convoyImage != null) {
      const List<Offset> industrialRoad = <Offset>[
        Offset(495, 2245),
        Offset(760, 2325),
        Offset(1055, 2405),
        Offset(1235, 2335),
        Offset(1055, 2405),
        Offset(760, 2325),
      ];
      _drawPatrollingUnit(
        canvas: canvas,
        image: convoyImage!,
        waypoints: industrialRoad,
        progress: (t * 1.0 + 0.42) % 1.0,
        size: 66.0,
        tau: tau,
      );
    }
  }

  void _drawPatrollingUnit({
    required Canvas canvas,
    required ui.Image image,
    required List<Offset> waypoints,
    required double progress,
    required double size,
    required double tau,
  }) {
    final double scaled = progress * (waypoints.length - 1);
    final int idx = scaled.floor().clamp(0, waypoints.length - 2);
    final double localT = scaled - idx;
    final Offset a = waypoints[idx];
    final Offset b = waypoints[idx + 1];
    final Offset pos = Offset.lerp(a, b, localT) ?? a;
    final Offset delta = b - a;
    final double dist = delta.distance;
    final Offset unitDir =
        dist > 0.001 ? delta / dist : const Offset(1.0, 0.4);
    final bool flipX = unitDir.dx < 0;
    final double slopeTilt = (unitDir.dy * 0.18) * (flipX ? -1.0 : 1.0);

    // Subtle soft road dust wake behind wheels
    for (int i = 0; i < 3; i++) {
      final double dp = ((t * 16.0) + i * 0.33) % 1.0;
      final Offset puff = pos - unitDir * (14.0 + dp * 24.0) + const Offset(0, 8.0);
      canvas.drawCircle(
        puff,
        4.5 + dp * 6.5,
        Paint()
          ..color = const Color(0xFFD6C7A3).withValues(alpha: (1.0 - dp) * 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0),
      );
    }

    _drawRealIsometricSprite(
      canvas: canvas,
      image: image,
      center: pos,
      size: size,
      flipX: flipX,
      slopeTilt: slopeTilt,
      bobY: math.sin(tau * 18.0) * 0.7,
      shadowOffset: Offset(3.0, size * 0.18),
      shadowAlpha: 0.38,
      shadowBlur: 6.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CityGroundLifePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.tankImage != tankImage ||
      oldDelegate.apcImage != apcImage ||
      oldDelegate.convoyImage != convoyImage;
}

/// Drawn ABOVE building sprites: volumetric golden-hour sunbeams, soft blurred
/// cloud shadows, wind-sheared chimney smoke, real 3D attack helicopter patrol,
/// and subtle realistic construction welding sparks.
class _CitySkyAndFxPainter extends CustomPainter {
  const _CitySkyAndFxPainter({
    required this.t,
    required this.builtKeys,
    required this.upgradingPositions,
    required this.chopperImage,
  });

  final double t;
  final Set<String> builtKeys;
  final List<Offset> upgradingPositions;
  final ui.Image? chopperImage;

  @override
  void paint(Canvas canvas, Size size) {
    final double tau = t * math.pi * 2.0;
    _drawIndustrialSmokePlumes(canvas, tau);
    _drawConstructionSparks(canvas, tau);
    _drawPatrolHelicopter3d(canvas, tau);
    _drawSoftCloudShadows(canvas, size);
    _drawVolumetricSunbeams(canvas, size, tau);
  }

  void _drawIndustrialSmokePlumes(Canvas canvas, double tau) {
    final List<Offset> chimneys = <Offset>[
      if (builtKeys.contains('iron_foundry')) const Offset(925, 2076),
      if (builtKeys.contains('iron_foundry')) const Offset(972, 2086),
      if (builtKeys.contains('oil_refinery')) const Offset(895, 2410),
    ];

    for (int c = 0; c < chimneys.length; c++) {
      final Offset origin = chimneys[c];
      for (int i = 0; i < 6; i++) {
        final double p = (t * 3.5 + i / 6.0 + c * 0.29) % 1.0;
        final double dx = p * 56.0 + math.sin(tau * 2.0 + i * 1.3) * 9.0;
        final double dy = -p * 112.0;
        final double r = 9.0 + p * 28.0;
        final double alpha = math.sin(p * math.pi) * 0.24;
        final Color tint = Color.lerp(
          const Color(0xFF94A3B8),
          const Color(0xFFE2E8F0),
          p,
        )!;
        canvas.drawCircle(
          origin + Offset(dx, dy),
          r,
          Paint()
            ..color = tint.withValues(alpha: alpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13.0),
        );
      }
    }
  }

  void _drawConstructionSparks(Canvas canvas, double tau) {
    for (final Offset center in upgradingPositions) {
      // Soft warm construction work-light aura
      final double flicker = 0.72 + 0.28 * math.sin(tau * 18.0);
      canvas.drawCircle(
        center + const Offset(0, -14),
        34.0,
        Paint()
          ..color = const Color(0xFFFFB74D).withValues(alpha: 0.18 * flicker)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16.0),
      );

      // Tiny hot welding sparks drifting gently upward
      for (int i = 0; i < 6; i++) {
        final double p = (t * 9.0 + i / 6.0) % 1.0;
        final double a = (i * math.pi / 3.0) + tau * 1.2;
        final double dist = 12.0 + p * 34.0;
        final Offset spark = center +
            Offset(
              math.cos(a) * dist,
              -16.0 - p * 32.0 + math.sin(a) * dist * 0.35,
            );
        canvas.drawCircle(
          spark,
          2.2 * (1.0 - p * 0.5),
          Paint()
            ..color = (i.isEven
                    ? const Color(0xFFFFF3C4)
                    : AppColors.goldBright)
                .withValues(alpha: (1.0 - p) * 0.85)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
        );
      }
    }
  }

  void _drawPatrolHelicopter3d(Canvas canvas, double tau) {
    final ui.Image? chopper = chopperImage;
    if (chopper == null) {
      return;
    }

    // Wide cinematic figure-8 air patrol over the Upper Plateau & Military Citadel
    final double cx = 768.0 + math.sin(tau) * 460.0;
    final double cy = 940.0 + math.sin(tau * 2.0) * 340.0;
    final double vx = math.cos(tau) * 460.0;
    final double vy = math.cos(tau * 2.0) * 680.0;
    final double speed = math.sqrt(vx * vx + vy * vy).clamp(1.0, 2000.0);
    final bool flipX = vx < 0;
    final double pitchTilt = ((vy / speed) * 0.16) * (flipX ? -1.0 : 1.0);
    final double hoverBob = math.sin(tau * 6.0) * 4.5;

    final Offset pos = Offset(cx, cy);
    const double chopperSize = 112.0;

    // Draw real 3D Gunship sprite with distant ground shadow for true altitude
    _drawRealIsometricSprite(
      canvas: canvas,
      image: chopper,
      center: pos,
      size: chopperSize,
      flipX: flipX,
      slopeTilt: pitchTilt,
      bobY: hoverBob,
      shadowOffset: const Offset(56.0, 88.0),
      shadowAlpha: 0.22,
      shadowBlur: 12.0,
    );

    // Subtle translucent high-RPM motion-blurred rotor disc over top hub
    final Offset rotorCenter = pos + Offset(flipX ? 4.0 : -4.0, -16.0 + hoverBob);
    final double pulse = 0.8 + 0.2 * math.sin(tau * 42.0);
    canvas.drawOval(
      Rect.fromCenter(center: rotorCenter, width: 92.0, height: 32.0),
      Paint()
        ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.12 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );
    final double bladeAngle = tau * 46.0;
    final Paint bladeBlur = Paint()
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.28)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    for (int b = 0; b < 2; b++) {
      final double a = bladeAngle + b * math.pi * 0.5;
      final double dx = math.cos(a) * 44.0;
      final double dy = math.sin(a) * 15.0;
      canvas.drawLine(
        rotorCenter + Offset(-dx, -dy),
        rotorCenter + Offset(dx, dy),
        bladeBlur,
      );
    }
  }

  void _drawSoftCloudShadows(Canvas canvas, Size size) {
    // Large, soft Gaussian-blurred cloud shadows drifting slowly across the islands
    const List<({double y, double scale, double offset})> shadows =
        <({double y, double scale, double offset})>[
      (y: 420, scale: 1.35, offset: 0.08),
      (y: 1380, scale: 1.15, offset: 0.52),
      (y: 2240, scale: 1.25, offset: 0.84),
    ];

    for (final ({double y, double scale, double offset}) s in shadows) {
      final double p = (t + s.offset) % 1.0;
      final double cx = -340.0 + p * (size.width + 680.0);
      final double cy = s.y + p * 120.0;
      final Paint shadowPaint = Paint()
        ..color = const Color(0xFF0A1424).withValues(alpha: 0.095)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 52.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: 360.0 * s.scale,
          height: 120.0 * s.scale,
        ),
        shadowPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + 95.0 * s.scale, cy + 28.0 * s.scale),
          width: 240.0 * s.scale,
          height: 92.0 * s.scale,
        ),
        shadowPaint,
      );
    }
  }

  void _drawVolumetricSunbeams(Canvas canvas, Size size, double tau) {
    // Warm golden-hour diagonal rays entering from top-left (~35 deg matching map shadows)
    final double shimmer = 0.82 + 0.18 * math.sin(tau * 2.0);
    canvas.save();
    canvas.rotate(0.56);

    const List<({double x, double width, double alpha})> rays =
        <({double x, double width, double alpha})>[
      (x: 240, width: 220, alpha: 0.055),
      (x: 780, width: 290, alpha: 0.045),
      (x: 1360, width: 240, alpha: 0.040),
    ];
    for (int i = 0; i < rays.length; i++) {
      final ({double x, double width, double alpha}) ray = rays[i];
      final double drift = math.sin(tau + i * 1.4) * 35.0;
      final Rect rect = Rect.fromLTWH(
        ray.x + drift,
        -600.0,
        ray.width,
        size.height * 1.45,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              const Color(0xFFFFF4D2).withValues(alpha: ray.alpha * shimmer),
              const Color(0xFFFFE09E)
                  .withValues(alpha: ray.alpha * 0.45 * shimmer),
              const Color(0x00000000),
            ],
            stops: const <double>[0.0, 0.48, 1.0],
          ).createShader(rect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CitySkyAndFxPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.chopperImage != chopperImage ||
      oldDelegate.upgradingPositions.length != upgradingPositions.length ||
      oldDelegate.builtKeys.length != builtKeys.length;
}
