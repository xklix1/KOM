import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';

/// Real Flame 60fps game engine layer powering living city animations:
/// - Ground mode (`foregroundOnly == false`):
///   - Real Flame ParticleSystemComponent emitters for waterfall mist & tire dust
///   - 4-direction isometric road-aligned Armored APC & Supply Convoy patrols
///     traced onto the actual paved asphalt & stone bridge roads of modern_city_base.jpg
///   - Parade Ground 3D Tanks & APCs with subtle engine idle hum
/// - Foreground mode (`foregroundOnly == true`):
///   - Real Flame ParticleSystemComponent emitters for wind-sheared chimney smoke
///     and gravity-driven construction welding sparks
///   - 4-direction Attack Gunship Helicopter with 60fps isometric rotating rotor disc
///   - Volumetric golden-hour sunbeams & soft Gaussian-blurred drifting cloud shadows
class CityAmbientFlameGame extends FlameGame {
  CityAmbientFlameGame({required this.foregroundOnly});

  final bool foregroundOnly;

  Set<String> _builtKeys = const <String>{};
  List<Offset> _upgradingPositions = const <Offset>[];

  Sprite? _tankSe;
  Sprite? _apcSe;
  Sprite? _apcNe;
  Sprite? _convoySe;
  Sprite? _convoyNe;
  Sprite? _chopperSe;
  Sprite? _chopperNe;
  Sprite? _rotorBlur;

  @override
  Color backgroundColor() => const Color(0x00000000);

  void syncCityState({
    required Set<String> builtKeys,
    required List<Offset> upgradingPositions,
  }) {
    _builtKeys = builtKeys;
    _upgradingPositions = upgradingPositions;
  }

  Future<Sprite?> _loadOptional(String path) async {
    try {
      final ByteData data = await rootBundle.load(path);
      final ui.Codec codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      return Sprite(frame.image);
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    images.prefix = '';

    if (!foregroundOnly) {
      _tankSe = await _loadOptional(GameAssets.marchTank3d);
      _apcSe = await _loadOptional(GameAssets.marchApc3d);
      _apcNe = await _loadOptional(GameAssets.marchApc3dNe);
      _convoySe = await _loadOptional(GameAssets.marchConvoy3d);
      _convoyNe = await _loadOptional(GameAssets.marchConvoy3dNe);

      await add(_RiverAndWaterfallFlameComponent());
      await add(_ParadeGroundArmorComponent(tankSprite: _tankSe, apcSprite: _apcSe));

      // 1. Military Citadel Asphalt Road Loop (exact paved lanes on modern_city_base.jpg)
      await add(
        _RoadPatrolVehicleComponent(
          waypoints: const <Offset>[
            Offset(768, 1278),
            Offset(768, 1384),
            Offset(950, 1492),
            Offset(1118, 1592),
            Offset(950, 1492),
            Offset(768, 1384),
            Offset(616, 1474),
            Offset(435, 1578),
            Offset(295, 1496),
            Offset(445, 1408),
            Offset(616, 1310),
            Offset(768, 1384),
          ],
          speedPxPerSec: 68.0,
          spriteSize: 64.0,
          seSprite: _apcSe,
          neSprite: _apcNe,
        ),
      );

      // 2. Lower Resource Valley Dirt Road & Stone Bridges Loop
      await add(
        _RoadPatrolVehicleComponent(
          waypoints: const <Offset>[
            Offset(1245, 1735),
            Offset(1370, 1835),
            Offset(1215, 1990),
            Offset(1165, 2150),
            Offset(925, 2320),
            Offset(615, 2135),
            Offset(490, 2060),
            Offset(330, 1965),
            Offset(490, 2060),
            Offset(615, 2135),
            Offset(925, 2320),
            Offset(1165, 2150),
            Offset(1215, 1990),
          ],
          speedPxPerSec: 56.0,
          spriteSize: 68.0,
          seSprite: _convoySe,
          neSprite: _convoyNe,
          initialDistanceOffset: 420.0,
        ),
      );
    } else {
      _chopperSe = await _loadOptional(GameAssets.cityChopper3d);
      _chopperNe = await _loadOptional(GameAssets.cityChopper3dNe);
      _rotorBlur = await _loadOptional(GameAssets.cityChopperRotorBlur);

      await add(_CityIndustrialAndSparksFlameEmitter());
      await add(
        _PatrolChopperFlameComponent(
          seSprite: _chopperSe,
          neSprite: _chopperNe,
          rotorBlurSprite: _rotorBlur,
        ),
      );
      await add(_CityAtmosphereFlameComponent());
    }
  }
}

void _renderIsometric4DirSprite({
  required Canvas canvas,
  required Sprite? seSprite,
  required Sprite? neSprite,
  required Offset center,
  required double size,
  required double dx,
  required double dy,
  required double bobY,
  Offset shadowOffset = const Offset(3.0, 10.0),
  double shadowAlpha = 0.36,
  double shadowBlur = 7.0,
}) {
  final Sprite? chosen = (dy < -0.05 && neSprite != null) ? neSprite : seSprite;
  if (chosen == null) {
    return;
  }
  final bool flipX = dx < 0;
  // Gentle road-grade tilt only when fallback SE sprite is used while moving uphill
  final bool usingFallbackUp = dy < -0.05 && neSprite == null;
  final double slopeTilt = usingFallbackUp
      ? ((dy.clamp(-1.0, 1.0) * 0.14) * (flipX ? -1.0 : 1.0))
      : 0.0;

  // Soft Gaussian-blurred contact / altitude shadow
  canvas.drawOval(
    Rect.fromCenter(
      center: center + shadowOffset,
      width: size * 0.78,
      height: size * 0.36,
    ),
    Paint()
      ..color = const Color(0xFF060A10).withValues(alpha: shadowAlpha)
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
  chosen.render(
    canvas,
    position: Vector2(-size * 0.5, -size * 0.5),
    size: Vector2(size, size),
  );
  canvas.restore();
}

/// Emits Flame ParticleSystemComponent waterfall mist & draws river specular shimmer.
class _RiverAndWaterfallFlameComponent extends Component
    with HasGameReference<CityAmbientFlameGame> {
  double _elapsed = 0.0;
  double _mistAccum = 0.0;
  final math.Random _rng = math.Random(42);

  static const List<Offset> _waterfalls = <Offset>[
    Offset(1328, 232),
    Offset(88, 2188),
  ];

  static const List<Offset> _riverPoints = <Offset>[
    Offset(215, 2125),
    Offset(390, 2055),
    Offset(615, 1982),
    Offset(845, 1922),
    Offset(1075, 1852),
    Offset(1315, 1752),
    Offset(1445, 1690),
  ];

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = math.min(dt, 0.05);
    _elapsed += safeDt;
    _mistAccum += safeDt;

    if (_mistAccum >= 0.32) {
      _mistAccum = 0.0;
      for (final Offset wf in _waterfalls) {
        final double vx = (_rng.nextDouble() - 0.5) * 20.0;
        final double vy = 8.0 + _rng.nextDouble() * 14.0;
        game.add(
          ParticleSystemComponent(
            position: Vector2(wf.dx, wf.dy),
            particle: AcceleratedParticle(
              lifespan: 1.4,
              speed: Vector2(vx, vy),
              acceleration: Vector2(0, -6.0),
              child: ComputedParticle(
                renderer: (Canvas c, Particle p) {
                  final double a = math.sin(p.progress * math.pi) * 0.28;
                  final double r = 12.0 + p.progress * 24.0;
                  c.drawCircle(
                    Offset.zero,
                    r,
                    Paint()
                      ..color = const Color(0xFFEFF6FF).withValues(alpha: a)
                      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0),
                  );
                },
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  void render(Canvas canvas) {
    for (int i = 0; i < _riverPoints.length; i++) {
      final double phase = (_elapsed * 0.22 + i * 0.19) % 1.0;
      final double alpha = math.sin(phase * math.pi) * 0.34;
      final Offset p =
          _riverPoints[i] + Offset(phase * 28.0 - 14.0, -phase * 8.0);
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 42.0, height: 8.0),
        Paint()
          ..color = const Color(0xFFE0F7FA).withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
      );
    }
  }
}

/// Renders 2 Battle Tanks & 2 Armored APCs stationed cleanly on the Parade Ground.
class _ParadeGroundArmorComponent extends Component {
  _ParadeGroundArmorComponent({
    required this.tankSprite,
    required this.apcSprite,
  });

  final Sprite? tankSprite;
  final Sprite? apcSprite;
  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += math.min(dt, 0.05);
  }

  @override
  void render(Canvas canvas) {
    if (tankSprite == null && apcSprite == null) {
      return;
    }
    final List<({Offset pos, Sprite? sprite, double size, double phase})>
        parked = <({Offset pos, Sprite? sprite, double size, double phase})>[
      (pos: const Offset(1105, 1320), sprite: tankSprite, size: 78.0, phase: 0.0),
      (pos: const Offset(1195, 1358), sprite: tankSprite, size: 78.0, phase: 1.7),
      (pos: const Offset(1048, 1388), sprite: apcSprite, size: 64.0, phase: 2.8),
      (pos: const Offset(1135, 1425), sprite: apcSprite, size: 64.0, phase: 4.2),
    ];

    for (final ({Offset pos, Sprite? sprite, double size, double phase}) u
        in parked) {
      _renderIsometric4DirSprite(
        canvas: canvas,
        seSprite: u.sprite,
        neSprite: null,
        center: u.pos,
        size: u.size,
        dx: 1.0,
        dy: 0.5,
        bobY: math.sin(_elapsed * 5.2 + u.phase) * 0.30,
        shadowOffset: Offset(3.0, u.size * 0.16),
        shadowAlpha: 0.34,
        shadowBlur: 6.0,
      );
    }
  }
}

/// 4-direction isometric road-following vehicle with constant world speed
/// and real Flame ParticleSystemComponent tire dust trails.
class _RoadPatrolVehicleComponent extends Component
    with HasGameReference<CityAmbientFlameGame> {
  _RoadPatrolVehicleComponent({
    required this.waypoints,
    required this.speedPxPerSec,
    required this.spriteSize,
    required this.seSprite,
    required this.neSprite,
    this.initialDistanceOffset = 0.0,
  });

  final List<Offset> waypoints;
  final double speedPxPerSec;
  final double spriteSize;
  final Sprite? seSprite;
  final Sprite? neSprite;
  final double initialDistanceOffset;

  late final List<double> _cumDist;
  late double _totalLength;
  double _traveled = 0.0;
  double _elapsed = 0.0;
  double _dustAccum = 0.0;
  Offset _pos = Offset.zero;
  Offset _dir = const Offset(1.0, 0.5);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _cumDist = <double>[0.0];
    double acc = 0.0;
    for (int i = 0; i < waypoints.length - 1; i++) {
      acc += (waypoints[i + 1] - waypoints[i]).distance;
      _cumDist.add(acc);
    }
    _totalLength = math.max(1.0, acc);
    _traveled = initialDistanceOffset % _totalLength;
    _samplePosition();
  }

  void _samplePosition() {
    final double d = _traveled % _totalLength;
    int seg = 0;
    for (int i = 0; i < _cumDist.length - 1; i++) {
      if (d >= _cumDist[i] && d <= _cumDist[i + 1]) {
        seg = i;
        break;
      }
    }
    final double segLen = math.max(0.001, _cumDist[seg + 1] - _cumDist[seg]);
    final double localT = ((d - _cumDist[seg]) / segLen).clamp(0.0, 1.0);
    final Offset a = waypoints[seg];
    final Offset b = waypoints[seg + 1];
    _pos = Offset.lerp(a, b, localT) ?? a;
    final Offset delta = b - a;
    final double len = delta.distance;
    _dir = len > 0.001 ? delta / len : const Offset(1.0, 0.5);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = math.min(dt, 0.05);
    _elapsed += safeDt;
    _traveled = (_traveled + speedPxPerSec * safeDt) % _totalLength;
    _samplePosition();

    _dustAccum += safeDt;
    if (_dustAccum >= 0.24 && (seSprite != null || neSprite != null)) {
      _dustAccum = 0.0;
      final Offset emitter = _pos - _dir * (spriteSize * 0.30) + const Offset(0, 8.0);
      game.add(
        ParticleSystemComponent(
          position: Vector2(emitter.dx, emitter.dy),
          particle: AcceleratedParticle(
            lifespan: 0.9,
            speed: Vector2(-_dir.dx * 16.0, -_dir.dy * 16.0 - 4.0),
            acceleration: Vector2(0, -6.0),
            child: ComputedParticle(
              renderer: (Canvas c, Particle p) {
                final double a = math.sin(p.progress * math.pi) * 0.22;
                final double r = 4.0 + p.progress * 7.5;
                c.drawCircle(
                  Offset.zero,
                  r,
                  Paint()
                    ..color = const Color(0xFFD6C7A3).withValues(alpha: a)
                    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5),
                );
              },
            ),
          ),
        ),
      );
    }
  }

  @override
  void render(Canvas canvas) {
    _renderIsometric4DirSprite(
      canvas: canvas,
      seSprite: seSprite,
      neSprite: neSprite,
      center: _pos,
      size: spriteSize,
      dx: _dir.dx,
      dy: _dir.dy,
      bobY: math.sin(_elapsed * 11.0) * 0.75,
      shadowOffset: Offset(3.0, spriteSize * 0.18),
      shadowAlpha: 0.38,
      shadowBlur: 6.5,
    );
  }
}

/// Real Flame ParticleSystemComponent emitter for industrial chimney smoke
/// and gravity-driven welding construction sparks on upgrading buildings.
class _CityIndustrialAndSparksFlameEmitter extends Component
    with HasGameReference<CityAmbientFlameGame> {
  double _smokeAccum = 0.0;
  double _sparkAccum = 0.0;
  final math.Random _rng = math.Random(99);

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = math.min(dt, 0.05);
    _smokeAccum += safeDt;
    _sparkAccum += safeDt;

    if (_smokeAccum >= 0.42) {
      _smokeAccum = 0.0;
      final List<Offset> chimneys = <Offset>[
        if (game._builtKeys.contains('iron_foundry')) const Offset(925, 2076),
        if (game._builtKeys.contains('iron_foundry')) const Offset(972, 2086),
        if (game._builtKeys.contains('oil_refinery')) const Offset(895, 2410),
      ];
      for (final Offset c in chimneys) {
        final double driftX = 14.0 + _rng.nextDouble() * 14.0;
        game.add(
          ParticleSystemComponent(
            position: Vector2(c.dx, c.dy),
            particle: AcceleratedParticle(
              lifespan: 2.8,
              speed: Vector2(driftX, -36.0 - _rng.nextDouble() * 14.0),
              acceleration: Vector2(8.0, -4.0),
              child: ComputedParticle(
                renderer: (Canvas canvas, Particle p) {
                  final double a = math.sin(p.progress * math.pi) * 0.25;
                  final double r = 9.0 + p.progress * 28.0;
                  final Color col = Color.lerp(
                    const Color(0xFF94A3B8),
                    const Color(0xFFE2E8F0),
                    p.progress,
                  )!;
                  canvas.drawCircle(
                    Offset.zero,
                    r,
                    Paint()
                      ..color = col.withValues(alpha: a)
                      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13.0),
                  );
                },
              ),
            ),
          ),
        );
      }
    }

    if (_sparkAccum >= 0.18 && game._upgradingPositions.isNotEmpty) {
      _sparkAccum = 0.0;
      for (final Offset center in game._upgradingPositions) {
        final double angle = -math.pi * 0.2 - _rng.nextDouble() * math.pi * 0.6;
        final double speed = 36.0 + _rng.nextDouble() * 44.0;
        game.add(
          ParticleSystemComponent(
            position: Vector2(
              center.dx + (_rng.nextDouble() - 0.5) * 32.0,
              center.dy - 18.0,
            ),
            particle: AcceleratedParticle(
              lifespan: 0.75,
              speed: Vector2(math.cos(angle) * speed, math.sin(angle) * speed),
              acceleration: Vector2(0, 110.0),
              child: ComputedParticle(
                renderer: (Canvas canvas, Particle p) {
                  final double a = (1.0 - p.progress) * 0.92;
                  canvas.drawCircle(
                    Offset.zero,
                    2.4 * (1.0 - p.progress * 0.5),
                    Paint()
                      ..color = AppColors.goldBright.withValues(alpha: a)
                      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
                  );
                },
              ),
            ),
          ),
        );
      }
    }
  }
}

/// 4-direction Attack Gunship Helicopter flying a smooth figure-8 patrol
/// with 60fps isometric rotating rotor disc & distant altitude shadow.
class _PatrolChopperFlameComponent extends Component {
  _PatrolChopperFlameComponent({
    required this.seSprite,
    required this.neSprite,
    required this.rotorBlurSprite,
  });

  final Sprite? seSprite;
  final Sprite? neSprite;
  final Sprite? rotorBlurSprite;

  double _elapsed = 0.0;
  double _rotorAngle = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = math.min(dt, 0.05);
    _elapsed += safeDt;
    _rotorAngle += safeDt * 24.0;
  }

  @override
  void render(Canvas canvas) {
    if (seSprite == null && neSprite == null) {
      return;
    }
    final double tau = (_elapsed / 32.0) * math.pi * 2.0;
    final double cx = 768.0 + math.sin(tau) * 460.0;
    final double cy = 940.0 + math.sin(tau * 2.0) * 340.0;
    final double vx = math.cos(tau) * 460.0;
    final double vy = math.cos(tau * 2.0) * 680.0;
    final double hoverBob = math.sin(_elapsed * 2.4) * 4.5;
    final Offset pos = Offset(cx, cy);
    const double size = 112.0;

    _renderIsometric4DirSprite(
      canvas: canvas,
      seSprite: seSprite,
      neSprite: neSprite,
      center: pos,
      size: size,
      dx: vx,
      dy: vy,
      bobY: hoverBob,
      shadowOffset: const Offset(56.0, 88.0),
      shadowAlpha: 0.22,
      shadowBlur: 12.0,
    );

    // 60fps Flame isometric rotating rotor blur disc
    final Offset hub = pos + Offset(vx < 0 ? 4.0 : -4.0, -16.0 + hoverBob);
    canvas.save();
    canvas.translate(hub.dx, hub.dy);
    canvas.scale(1.0, 0.36); // 38-degree isometric foreshortening
    canvas.rotate(_rotorAngle);
    if (rotorBlurSprite != null) {
      rotorBlurSprite!.render(
        canvas,
        position: Vector2(-48.0, -48.0),
        size: Vector2(96.0, 96.0),
      );
    } else {
      canvas.drawCircle(
        Offset.zero,
        46.0,
        Paint()
          ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.13)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
      );
      final Paint blade = Paint()
        ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.32)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      canvas.drawLine(const Offset(-45, 0), const Offset(45, 0), blade);
      canvas.drawLine(const Offset(0, -45), const Offset(0, 45), blade);
    }
    canvas.restore();
  }
}

/// Volumetric golden-hour sunbeams & soft Gaussian-blurred drifting cloud shadows.
class _CityAtmosphereFlameComponent extends Component {
  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += math.min(dt, 0.05);
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / 38.0) % 1.0;
    final double tau = t * math.pi * 2.0;

    // 1. Soft Gaussian-blurred cloud shadows drifting diagonally across the city
    const List<({double y, double scale, double offset})> shadows =
        <({double y, double scale, double offset})>[
      (y: 420, scale: 1.35, offset: 0.08),
      (y: 1380, scale: 1.15, offset: 0.52),
      (y: 2240, scale: 1.25, offset: 0.84),
    ];
    for (final ({double y, double scale, double offset}) s in shadows) {
      final double p = (t + s.offset) % 1.0;
      final double cx = -340.0 + p * (CityDistrictLayout.worldWidth + 680.0);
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

    // 2. Volumetric golden-hour sunbeams from top-left (~35 deg)
    final double shimmer = 0.82 + 0.18 * math.sin(tau * 2.0);
    canvas.save();
    canvas.rotate(0.56);
    const List<({double x, double width, double alpha})> rays =
        <({double x, double width, double alpha})>[
      (x: 240, width: 220, alpha: 0.052),
      (x: 780, width: 290, alpha: 0.044),
      (x: 1360, width: 240, alpha: 0.038),
    ];
    for (int i = 0; i < rays.length; i++) {
      final ({double x, double width, double alpha}) ray = rays[i];
      final double drift = math.sin(tau + i * 1.4) * 35.0;
      final Rect rect = Rect.fromLTWH(
        ray.x + drift,
        -600.0,
        ray.width,
        CityDistrictLayout.worldHeight * 1.45,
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
}
