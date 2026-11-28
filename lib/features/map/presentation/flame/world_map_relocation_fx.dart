import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

/// Deterministic seed particle used for rising vortex motes & touchdown sparks.
class RelocationSpark {
  const RelocationSpark({
    required this.angle,
    required this.orbitFactor,
    required this.radialReach,
    required this.riseFactor,
    required this.size,
    required this.phaseOffset,
    required this.isCyan,
  });

  final double angle;
  final double orbitFactor;
  final double radialReach;
  final double riseFactor;
  final double size;
  final double phaseOffset;
  final bool isCyan;
}

/// Active world-space city relocation animation state (departure + arrival).
class ActiveRelocationFx {
  ActiveRelocationFx({
    required this.event,
    required this.departStart,
    required this.departDuration,
    required this.arriveStart,
    required this.arriveDuration,
    required this.sparks,
  });

  factory ActiveRelocationFx.fromEvent({
    required CityRelocationVisualEvent event,
    required RelocationCameraTrack? cameraTrack,
  }) {
    final double departStart;
    const double departDuration = 0.68;
    final double arriveStart;
    const double arriveDuration = 0.88;

    if (!event.animateCamera || cameraTrack == null) {
      departStart = 0.0;
      arriveStart = event.fromCoord != null ? 0.18 : 0.0;
    } else if (cameraTrack.isNearPair) {
      departStart = 0.08;
      arriveStart = 0.62;
    } else {
      departStart = cameraTrack.departBeamStart;
      arriveStart = cameraTrack.arriveBeamStart;
    }

    final math.Random rng = math.Random(event.id * 997 + 17);
    final List<RelocationSpark> sparks = List<RelocationSpark>.generate(
      26,
      (int i) => RelocationSpark(
        angle: (i / 26.0) * math.pi * 2.0 + (rng.nextDouble() - 0.5) * 0.28,
        orbitFactor: 0.38 + rng.nextDouble() * 0.52,
        radialReach: 0.75 + rng.nextDouble() * 1.15,
        riseFactor: 0.65 + rng.nextDouble() * 1.15,
        size: 1.8 + rng.nextDouble() * 2.6,
        phaseOffset: rng.nextDouble() * math.pi * 2.0,
        isCyan: i % 3 == 1,
      ),
      growable: false,
    );

    return ActiveRelocationFx(
      event: event,
      departStart: departStart,
      departDuration: departDuration,
      arriveStart: arriveStart,
      arriveDuration: arriveDuration,
      sparks: sparks,
    );
  }

  final CityRelocationVisualEvent event;
  final double departStart;
  final double departDuration;
  final double arriveStart;
  final double arriveDuration;
  final List<RelocationSpark> sparks;

  double elapsed = 0.0;

  double get totalVisualEnd {
    final double dEnd =
        event.fromCoord != null ? (departStart + departDuration) : 0.0;
    final double aEnd =
        event.toCoord != null ? (arriveStart + arriveDuration) : 0.0;
    return math.max(dEnd, aEnd);
  }

  bool get isDone => elapsed >= totalVisualEnd;

  double? get departureProgress {
    if (event.fromCoord == null) {
      return null;
    }
    final double local = elapsed - departStart;
    if (local < 0.0 || local >= departDuration) {
      return null;
    }
    return (local / departDuration).clamp(0.0, 1.0);
  }

  double? get arrivalProgress {
    if (event.toCoord == null) {
      return null;
    }
    final double local = elapsed - arriveStart;
    if (local < 0.0 || local >= arriveDuration) {
      return null;
    }
    return (local / arriveDuration).clamp(0.0, 1.0);
  }

  /// Suppress static HQ draw at destination until touchdown completes (~0.56),
  /// preventing double-rendered castles while descending inside the beam.
  bool suppressesStaticNode(MapCoord coord) {
    final MapCoord? to = event.toCoord;
    if (to == null || to != coord) {
      return false;
    }
    final double local = elapsed - arriveStart;
    if (elapsed >= 0.0 && local < arriveDuration * 0.56) {
      return true;
    }
    return false;
  }

  void advance(double dt) {
    elapsed += dt;
  }
}

/// Smooth, shake-free multi-phase camera choreography between departure & arrival.
class RelocationCameraTrack {
  RelocationCameraTrack._({
    required this.startX,
    required this.startY,
    required this.startZoom,
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
    required this.isNearPair,
    required this.departBeamStart,
    required this.arriveBeamStart,
    required this.totalDuration,
  })  : currentX = startX,
        currentY = startY,
        currentZoom = startZoom;

  factory RelocationCameraTrack.create({
    required double startX,
    required double startY,
    required double startZoom,
    required MapCoord? fromCoord,
    required MapCoord toCoord,
  }) {
    final double fx = (fromCoord?.x ?? toCoord.x).toDouble();
    final double fy = (fromCoord?.y ?? toCoord.y).toDouble();
    final double tx = toCoord.x.toDouble();
    final double ty = toCoord.y.toDouble();
    final double pairDist = _hypot(tx - fx, ty - fy);
    final bool nearPair = fromCoord != null && pairDist <= 5.5;

    if (fromCoord == null) {
      return RelocationCameraTrack._(
        startX: startX,
        startY: startY,
        startZoom: startZoom,
        fromX: tx,
        fromY: ty,
        toX: tx,
        toY: ty,
        isNearPair: true,
        departBeamStart: 0.0,
        arriveBeamStart: 0.12,
        totalDuration: 1.05,
      );
    }

    if (nearPair) {
      return RelocationCameraTrack._(
        startX: startX,
        startY: startY,
        startZoom: startZoom,
        fromX: fx,
        fromY: fy,
        toX: tx,
        toY: ty,
        isNearPair: true,
        departBeamStart: 0.08,
        arriveBeamStart: 0.62,
        totalDuration: 1.82,
      );
    }

    return RelocationCameraTrack._(
      startX: startX,
      startY: startY,
      startZoom: startZoom,
      fromX: fx,
      fromY: fy,
      toX: tx,
      toY: ty,
      isNearPair: false,
      departBeamStart: 0.24,
      arriveBeamStart: 1.38,
      totalDuration: 2.26,
    );
  }

  final double startX;
  final double startY;
  final double startZoom;
  final double fromX;
  final double fromY;
  final double toX;
  final double toY;
  final bool isNearPair;
  final double departBeamStart;
  final double arriveBeamStart;
  final double totalDuration;

  double elapsed = 0.0;
  double currentX = 0.0;
  double currentY = 0.0;
  double currentZoom = 1.0;
  double warpStreakIntensity = 0.0;

  bool get isDone => elapsed >= totalDuration;

  static double _hypot(double dx, double dy) => math.sqrt(dx * dx + dy * dy);

  void update(double dt) {
    elapsed = (elapsed + dt).clamp(0.0, totalDuration);

    if (isNearPair) {
      final double midX = ui.lerpDouble(fromX, toX, 0.48) ?? toX;
      final double midY = ui.lerpDouble(fromY, toY, 0.48) ?? toY;
      final double pullZoom = math.min(startZoom, 0.90);

      if (elapsed <= 0.26) {
        final double t = Curves.easeOutCubic.transform(elapsed / 0.26);
        currentX = ui.lerpDouble(startX, midX, t) ?? midX;
        currentY = ui.lerpDouble(startY, midY, t) ?? midY;
        currentZoom = ui.lerpDouble(startZoom, pullZoom, t) ?? startZoom;
      } else if (elapsed <= 1.34) {
        currentX = midX;
        currentY = midY;
        currentZoom = pullZoom;
      } else {
        final double t = Curves.easeOutCubic
            .transform((elapsed - 1.34) / (totalDuration - 1.34));
        currentX = ui.lerpDouble(midX, toX, t) ?? toX;
        currentY = ui.lerpDouble(midY, toY, t) ?? toY;
        currentZoom = ui.lerpDouble(pullZoom, startZoom, t) ?? startZoom;
      }
      warpStreakIntensity = 0.0;
      return;
    }

    if (elapsed <= 0.30) {
      final Offset pos = _glideSegment(
        ax: startX,
        ay: startY,
        bx: fromX,
        by: fromY,
        t: elapsed / 0.30,
      );
      currentX = pos.dx;
      currentY = pos.dy;
      currentZoom = ui.lerpDouble(
            startZoom,
            math.max(0.74, math.min(startZoom, 1.02)),
            Curves.easeOutCubic.transform(elapsed / 0.30),
          ) ??
          startZoom;
      warpStreakIntensity =
          _warpWindow(startX, startY, fromX, fromY, elapsed / 0.30) * 0.45;
      return;
    }

    if (elapsed <= 0.86) {
      currentX = fromX;
      currentY = fromY;
      currentZoom = math.max(0.74, math.min(startZoom, 1.02));
      warpStreakIntensity = 0.0;
      return;
    }

    if (elapsed <= 1.50) {
      final double f = ((elapsed - 0.86) / 0.64).clamp(0.0, 1.0);
      final Offset pos = _glideSegment(
        ax: fromX,
        ay: fromY,
        bx: toX,
        by: toY,
        t: f,
      );
      currentX = pos.dx;
      currentY = pos.dy;
      final double arcDip = math.sin(f * math.pi) * 0.14;
      final double baseZoom = ui.lerpDouble(
            math.max(0.74, math.min(startZoom, 1.02)),
            startZoom,
            f,
          ) ??
          startZoom;
      currentZoom = (baseZoom - arcDip).clamp(
        WorldMapConfig.minZoom,
        WorldMapConfig.maxZoom,
      );
      warpStreakIntensity = _warpWindow(fromX, fromY, toX, toY, f);
      return;
    }

    currentX = toX;
    currentY = toY;
    final double settleT = ((elapsed - 1.50) / 0.25).clamp(0.0, 1.0);
    currentZoom = ui.lerpDouble(currentZoom, startZoom, settleT) ?? startZoom;
    warpStreakIntensity = 0.0;
  }

  static Offset _glideSegment({
    required double ax,
    required double ay,
    required double bx,
    required double by,
    required double t,
  }) {
    final double clampedT = t.clamp(0.0, 1.0);
    final double dist = _hypot(bx - ax, by - ay);
    if (dist <= 14.0 || dist < 0.001) {
      final double k = Curves.easeInOutCubic.transform(clampedT);
      return Offset(
        ui.lerpDouble(ax, bx, k) ?? bx,
        ui.lerpDouble(ay, by, k) ?? by,
      );
    }

    final double ux = (bx - ax) / dist;
    final double uy = (by - ay) / dist;
    const double localSpan = 5.2;

    if (clampedT < 0.34) {
      final double k = Curves.easeInQuad.transform(clampedT / 0.34);
      return Offset(ax + ux * localSpan * k, ay + uy * localSpan * k);
    }
    if (clampedT < 0.48) {
      final double k = (clampedT - 0.34) / 0.14;
      final double s = ui.lerpDouble(localSpan, dist - localSpan, k) ?? dist;
      return Offset(ax + ux * s, ay + uy * s);
    }
    final double k = Curves.easeOutQuint.transform((clampedT - 0.48) / 0.52);
    final double rem = localSpan * (1.0 - k);
    return Offset(bx - ux * rem, by - uy * rem);
  }

  static double _warpWindow(
    double ax,
    double ay,
    double bx,
    double by,
    double t,
  ) {
    if (_hypot(bx - ax, by - ay) <= 14.0) {
      return 0.0;
    }
    return math.sin(t.clamp(0.0, 1.0) * math.pi).clamp(0.0, 1.0);
  }
}

/// Renders all golden-and-cyan portal beams, tower vanish/descent, and shockwaves.
class WorldMapRelocationRenderer {
  const WorldMapRelocationRenderer._();

  static void renderEffect({
    required Canvas canvas,
    required ActiveRelocationFx fx,
    required Offset? fromCenter,
    required Offset? toCenter,
    required double tileW,
    required double tileH,
    required Sprite? hqSprite,
    required Color accentColor,
    required DateTime serverNowUtc,
  }) {
    final double? depP = fx.departureProgress;
    if (depP != null && fromCenter != null) {
      _renderDeparture(
        canvas: canvas,
        center: fromCenter,
        tileW: tileW,
        tileH: tileH,
        p: depP,
        hqSprite: hqSprite,
        hqLevel: fx.event.departedTile?.level ?? fx.event.hqLevel,
        accent: accentColor,
        sparks: fx.sparks,
      );
    }

    final double? arrP = fx.arrivalProgress;
    if (arrP != null && toCenter != null) {
      _renderArrival(
        canvas: canvas,
        center: toCenter,
        tileW: tileW,
        tileH: tileH,
        p: arrP,
        hqSprite: hqSprite,
        hqLevel: fx.event.hqLevel,
        accent: accentColor,
        sparks: fx.sparks,
        showShieldFade: fx.event.arrivedTile != null &&
            fx.event.arrivedTile!.isProtectedAt(serverNowUtc),
      );
    }
  }

  static void renderWarpStreaks({
    required Canvas canvas,
    required double width,
    required double height,
    required double intensity,
  }) {
    if (intensity <= 0.02) {
      return;
    }
    final double alpha = (intensity * 0.22).clamp(0.0, 0.25);
    final Paint edgeVignette = Paint()
      ..shader = RadialGradient(
        radius: 0.92,
        colors: <Color>[
          const Color(0x00000000),
          AppColors.neonTechAccent.withValues(alpha: alpha * 0.55),
          AppColors.goldBright.withValues(alpha: alpha),
        ],
        stops: const <double>[0.58, 0.86, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), edgeVignette);
  }

  static void _renderDeparture({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required double tileH,
    required double p,
    required Sprite? hqSprite,
    required int hqLevel,
    required Color accent,
    required List<RelocationSpark> sparks,
  }) {
    final double beamEnv = math.sin(math.pow(p, 0.85) * math.pi).clamp(0.0, 1.0);
    final double spinAngle = p * math.pi * 2.8;

    _drawPortalVortex(
      canvas: canvas,
      center: center,
      tileW: tileW,
      tileH: tileH,
      intensity: beamEnv,
      angle: spinAngle,
      accent: accent,
    );

    _drawLightBeam(
      canvas: canvas,
      center: Offset(center.dx, center.dy + tileH * 0.26),
      tileW: tileW,
      intensity: beamEnv,
      widthScale: 1.0 - p * 0.35,
    );

    final double liftCurve = Curves.easeInCubic.transform(p);
    final double towerOpacity = (1.0 -
            Curves.easeInQuad.transform(((p - 0.14) / 0.78).clamp(0.0, 1.0)))
        .clamp(0.0, 1.0);
    if (towerOpacity > 0.02) {
      final double scaleX = ui.lerpDouble(1.0, 0.44, liftCurve) ?? 0.5;
      final double scaleY = ui.lerpDouble(1.0, 1.24, liftCurve) ?? 1.2;
      final double liftDy = -tileH * 1.45 * liftCurve;
      _drawTransformedHq(
        canvas: canvas,
        sprite: hqSprite,
        groundCenter: center,
        tileW: tileW,
        tileH: tileH,
        hqLevel: hqLevel,
        liftDy: liftDy,
        scaleX: scaleX,
        scaleY: scaleY,
        opacity: towerOpacity,
        accent: accent,
      );
    }

    final double ringSweepY = center.dy + tileH * 0.35 - tileW * 0.95 * p;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, ringSweepY),
        width: tileW * 0.76 * (1.0 - p * 0.35),
        height: tileH * 0.38 * (1.0 - p * 0.35),
      ),
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: 0.78 * beamEnv)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    for (final RelocationSpark sp in sparks) {
      final double localT = (p + sp.phaseOffset * 0.04).clamp(0.0, 1.0);
      final double alpha = math.sin(localT * math.pi).clamp(0.0, 1.0) * 0.92;
      if (alpha <= 0.03) {
        continue;
      }
      final double theta = sp.angle + spinAngle * 1.1;
      final double r = tileW * 0.34 * sp.orbitFactor * (1.0 - localT * 0.4);
      final double px = center.dx + math.cos(theta) * r;
      final double py = center.dy +
          tileH * 0.20 +
          math.sin(theta) * (r * 0.48) -
          tileW * 1.05 * sp.riseFactor * localT;
      _drawSparkMote(
        canvas: canvas,
        pos: Offset(px, py),
        size: sp.size * (tileW / 148.0),
        color: sp.isCyan ? AppColors.neonTechAccent : AppColors.goldBright,
        alpha: alpha,
      );
    }
  }

  static void _renderArrival({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required double tileH,
    required double p,
    required Sprite? hqSprite,
    required int hqLevel,
    required Color accent,
    required List<RelocationSpark> sparks,
    required bool showShieldFade,
  }) {
    final double beamEnv = p < 0.56
        ? Curves.easeOutCubic.transform((p / 0.34).clamp(0.0, 1.0))
        : (1.0 -
            Curves.easeInCubic.transform(((p - 0.56) / 0.40).clamp(0.0, 1.0)));

    final double portalAlpha = p < 0.60
        ? Curves.easeOutQuad.transform((p / 0.25).clamp(0.0, 1.0))
        : (1.0 -
            Curves.easeInQuad.transform(((p - 0.60) / 0.40).clamp(0.0, 1.0)));

    if (portalAlpha > 0.02) {
      _drawPortalVortex(
        canvas: canvas,
        center: center,
        tileW: tileW,
        tileH: tileH,
        intensity: portalAlpha,
        angle: -p * math.pi * 3.0,
        accent: accent,
      );
    }

    if (beamEnv > 0.02) {
      _drawLightBeam(
        canvas: canvas,
        center: Offset(center.dx, center.dy + tileH * 0.26),
        tileW: tileW,
        intensity: beamEnv,
        widthScale: p < 0.56 ? (0.75 + 0.35 * (p / 0.56)) : 1.15,
      );
    }

    if (p < 0.56) {
      final double dropT = ((p - 0.14) / 0.42).clamp(0.0, 1.0);
      final double desc = Curves.easeOutCubic.transform(dropT);
      final double appearAlpha =
          Curves.easeOutQuad.transform((dropT / 0.45).clamp(0.0, 1.0));
      if (appearAlpha > 0.02) {
        final double liftDy = -tileH * 1.55 * (1.0 - desc);
        final double scaleX = ui.lerpDouble(0.68, 1.0, desc) ?? 1.0;
        final double scaleY = ui.lerpDouble(1.18, 1.0, desc) ?? 1.0;

        final Rect shRect = Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.18),
          width: tileW * 0.76 * (0.35 + 0.65 * desc),
          height: tileH * 0.32 * (0.35 + 0.65 * desc),
        );
        canvas.drawOval(
          shRect,
          Paint()
            ..shader = ui.Gradient.radial(
              shRect.center,
              shRect.width * 0.5,
              <Color>[
                const Color(0xFF030705).withValues(alpha: 0.34 * desc),
                const Color(0xFF030705).withValues(alpha: 0.0),
              ],
            ),
        );

        _drawTransformedHq(
          canvas: canvas,
          sprite: hqSprite,
          groundCenter: center,
          tileW: tileW,
          tileH: tileH,
          hqLevel: hqLevel,
          liftDy: liftDy,
          scaleX: scaleX,
          scaleY: scaleY,
          opacity: appearAlpha,
          accent: accent,
        );
      }
    }

    if (p >= 0.52) {
      final double burstT = ((p - 0.52) / 0.48).clamp(0.0, 1.0);
      final double wave = Curves.easeOutQuart.transform(burstT);
      final double waveAlpha = (1.0 - burstT).clamp(0.0, 1.0);

      if (burstT < 0.45) {
        final double fAlpha = (1.0 - burstT / 0.45) * 0.46;
        final Rect flashRect = Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.12),
          width: tileW * (0.7 + 0.9 * wave),
          height: tileH * (0.7 + 0.9 * wave),
        );
        canvas.drawOval(
          flashRect,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                const Color(0xFFFFF8D6).withValues(alpha: fAlpha),
                AppColors.goldBright.withValues(alpha: fAlpha * 0.45),
                const Color(0x00000000),
              ],
            ).createShader(flashRect),
        );
      }

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + tileH * 0.14),
          width: tileW * (0.48 + 1.80 * wave),
          height: tileH * (0.48 + 1.80 * wave),
        ),
        Paint()
          ..color = AppColors.goldBright.withValues(alpha: 0.90 * waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.4 * (1.0 - wave * 0.65)).clamp(0.8, 3.6),
      );

      if (burstT > 0.08) {
        final double innerWave = Curves.easeOutCubic.transform(
          ((burstT - 0.08) / 0.92).clamp(0.0, 1.0),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.dx, center.dy + tileH * 0.14),
            width: tileW * (0.36 + 1.45 * innerWave),
            height: tileH * (0.36 + 1.45 * innerWave),
          ),
          Paint()
            ..color =
                AppColors.neonTechAccent.withValues(alpha: 0.80 * waveAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.2 * (1.0 - innerWave * 0.5)).clamp(0.6, 2.4),
        );
      }

      for (final RelocationSpark sp in sparks) {
        final double rX = tileW * 0.68 * sp.radialReach * wave;
        final double rY = tileH * 0.68 * sp.radialReach * wave;
        final double rise =
            tileW * 0.36 * sp.riseFactor * math.sin(burstT * math.pi * 0.75);
        final double px = center.dx + math.cos(sp.angle) * rX;
        final double py =
            center.dy + tileH * 0.14 + math.sin(sp.angle) * rY - rise;
        _drawSparkMote(
          canvas: canvas,
          pos: Offset(px, py),
          size: sp.size * (tileW / 148.0) * (1.0 - burstT * 0.35),
          color: sp.isCyan ? AppColors.neonTechAccent : AppColors.goldBright,
          alpha: (waveAlpha * 1.15).clamp(0.0, 1.0),
        );
      }
    }

    if (showShieldFade && p > 0.62) {
      final double sA = ((p - 0.62) / 0.38).clamp(0.0, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy - tileH * 0.25),
          width: tileW * 1.02,
          height: tileW * 0.76,
        ),
        Paint()
          ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.35 * (1.0 - sA))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  static void _drawPortalVortex({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required double tileH,
    required double intensity,
    required double angle,
    required Color accent,
  }) {
    final Offset ground = Offset(center.dx, center.dy + tileH * 0.12);
    final Rect glowRect = Rect.fromCenter(
      center: ground,
      width: tileW * 1.24,
      height: tileH * 1.24,
    );
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            AppColors.goldBright.withValues(alpha: 0.34 * intensity),
            AppColors.neonTechAccent.withValues(alpha: 0.20 * intensity),
            const Color(0x00000000),
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(glowRect),
    );

    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    canvas.scale(1.0, tileH / tileW);

    final double outerR = tileW * 0.44;
    final Paint goldArcPaint = Paint()
      ..color = AppColors.goldBright.withValues(alpha: 0.90 * intensity)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: outerR),
        angle + i * (math.pi * 0.5),
        math.pi * 0.30,
        false,
        goldArcPaint,
      );
    }

    final double innerR = tileW * 0.31;
    final Paint cyanArcPaint = Paint()
      ..color = accent.withValues(alpha: 0.85 * intensity)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9;
    for (int i = 0; i < 6; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: innerR),
        -angle * 1.4 + i * (math.pi / 3.0),
        math.pi * 0.16,
        false,
        cyanArcPaint,
      );
    }
    canvas.restore();
  }

  static void _drawLightBeam({
    required Canvas canvas,
    required Offset center,
    required double tileW,
    required double intensity,
    required double widthScale,
  }) {
    final double beamW = tileW * 0.62 * widthScale;
    final double beamH = tileW * 2.55;
    final Rect beamRect = Rect.fromLTWH(
      center.dx - beamW * 0.5,
      center.dy - beamH,
      beamW,
      beamH,
    );
    canvas.drawRect(
      beamRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(center.dx, center.dy - beamH),
          Offset(center.dx, center.dy),
          <Color>[
            const Color(0x00000000),
            AppColors.neonTechAccent.withValues(alpha: 0.14 * intensity),
            AppColors.goldBright.withValues(alpha: 0.36 * intensity),
            AppColors.goldBright.withValues(alpha: 0.52 * intensity),
          ],
          const <double>[0.0, 0.38, 0.82, 1.0],
        ),
    );

    final double coreW = beamW * 0.34;
    final Rect coreRect = Rect.fromLTWH(
      center.dx - coreW * 0.5,
      center.dy - beamH * 0.92,
      coreW,
      beamH * 0.92,
    );
    canvas.drawRect(
      coreRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(center.dx, center.dy - beamH * 0.92),
          Offset(center.dx, center.dy),
          <Color>[
            const Color(0x00FFFFFF),
            const Color(0xFFFFF8D6).withValues(alpha: 0.35 * intensity),
            const Color(0xFFFFFFFF).withValues(alpha: 0.72 * intensity),
          ],
          const <double>[0.0, 0.55, 1.0],
        ),
    );
  }

  static void _drawTransformedHq({
    required Canvas canvas,
    required Sprite? sprite,
    required Offset groundCenter,
    required double tileW,
    required double tileH,
    required int hqLevel,
    required double liftDy,
    required double scaleX,
    required double scaleY,
    required double opacity,
    required Color accent,
  }) {
    final Offset anchor = Offset(
      groundCenter.dx,
      groundCenter.dy + tileH * 0.44 + liftDy,
    );
    final double extent =
        hqLevel >= 20 ? tileW * 1.12 : (hqLevel >= 10 ? tileW * 1.00 : tileW * 0.90);

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.scale(scaleX, scaleY);
    if (sprite != null) {
      sprite.render(
        canvas,
        position: Vector2(-extent * 0.5, -extent),
        size: Vector2(extent, extent),
        overridePaint: Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
      );
    } else {
      final Rect r = Rect.fromCenter(
        center: Offset(0, -extent * 0.42),
        width: extent * 0.38,
        height: extent * 0.58,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(6)),
        Paint()..color = accent.withValues(alpha: opacity),
      );
    }
    canvas.restore();
  }

  static void _drawSparkMote({
    required Canvas canvas,
    required Offset pos,
    required double size,
    required Color color,
    required double alpha,
  }) {
    canvas.drawCircle(
      pos,
      size * 1.85,
      Paint()..color = color.withValues(alpha: alpha * 0.28),
    );
    final Path diamond = Path()
      ..moveTo(pos.dx, pos.dy - size)
      ..lineTo(pos.dx + size * 0.72, pos.dy)
      ..lineTo(pos.dx, pos.dy + size)
      ..lineTo(pos.dx - size * 0.72, pos.dy)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.95),
    );
  }
}
