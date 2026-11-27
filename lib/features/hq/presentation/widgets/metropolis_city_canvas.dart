import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/city_building_node.dart';

typedef RadialOverlayBuilder = Widget Function(
  BuildContext context,
  Offset screenAnchor,
  Size viewportSize,
);

class MetropolisCityCanvas extends StatefulWidget {
  const MetropolisCityCanvas({
    required this.buildings,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onBuildingTap,
    required this.recenterNonce,
    this.onEmptyPlotTap,
    this.onBackgroundTap,
    this.focusIsland,
    this.focusNonce = 0,
    this.selectedBuildingKey,
    this.radialOverlayBuilder,
    super.key,
  });

  final List<PlayerBuilding> buildings;
  final DateTime serverNowUtc;
  final bool isArabic;
  final ValueChanged<PlayerBuilding> onBuildingTap;
  final ValueChanged<BuildingDefinition>? onEmptyPlotTap;
  final VoidCallback? onBackgroundTap;
  final int recenterNonce;
  final CityDistrictId? focusIsland;
  final int focusNonce;
  final String? selectedBuildingKey;
  final RadialOverlayBuilder? radialOverlayBuilder;

  static const double worldSize = CityDistrictLayout.worldWidth;
  static const double worldHeight = CityDistrictLayout.worldHeight;

  @override
  State<MetropolisCityCanvas> createState() => _MetropolisCityCanvasState();
}

class _MetropolisCityCanvasState extends State<MetropolisCityCanvas> {
  final TransformationController _transformationController =
      TransformationController();
  Size? _lastViewportSize;

  @override
  void didUpdateWidget(covariant MetropolisCityCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Size? viewport = _lastViewportSize;
    if (viewport == null) {
      return;
    }
    if (oldWidget.recenterNonce != widget.recenterNonce) {
      _centerOnPoint(viewport, const Offset(1550.0, 1120.0));
    } else if (oldWidget.focusNonce != widget.focusNonce &&
        widget.focusIsland != null) {
      final CityIslandSpec island =
          CityDistrictLayout.islandById(widget.focusIsland!);
      _centerOnPoint(viewport, island.center);
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  void _centerOnPoint(Size viewport, Offset worldTarget) {
    final double initialScale = (viewport.width / 680.0).clamp(0.64, 1.00);
    final double tx = (viewport.width * 0.5) - (worldTarget.dx * initialScale);
    final double ty = (viewport.height * 0.46) - (worldTarget.dy * initialScale);

    _transformationController.value = Matrix4.identity()
      ..setEntry(0, 0, initialScale)
      ..setEntry(1, 1, initialScale)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection appTextDirection = Directionality.of(context);
    final Map<String, PlayerBuilding> builtByKey = <String, PlayerBuilding>{
      for (final PlayerBuilding b in widget.buildings) b.buildingKey: b,
    };

    final List<BuildingDefinition> depthSortedDefs =
        List<BuildingDefinition>.from(BuildingCatalog.allBuildings)
          ..sort((BuildingDefinition a, BuildingDefinition b) {
            return a.mapPosition.dy.compareTo(b.mapPosition.dy);
          });

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (_lastViewportSize == null) {
          _lastViewportSize = viewport;
          _centerOnPoint(viewport, const Offset(1550.0, 1120.0));
        } else {
          _lastViewportSize = viewport;
        }

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            InteractiveViewer(
              transformationController: _transformationController,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(280),
              minScale: 0.28,
              maxScale: 1.85,
              onInteractionUpdate: (ScaleUpdateDetails details) {
                if (widget.selectedBuildingKey != null &&
                    details.focalPointDelta.distance > 6.0) {
                  widget.onBackgroundTap?.call();
                }
              },
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.onBackgroundTap,
                  child: SizedBox(
                    width: CityDistrictLayout.worldWidth,
                    height: CityDistrictLayout.worldHeight,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0.16,
                            child: Image.asset(
                              GameAssets.nightMetropolisBg,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        const Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _UnifiedMetropolisPainter(),
                            ),
                          ),
                        ),
                        for (final CityIslandSpec island
                            in CityDistrictLayout.islands)
                          Positioned.fromRect(
                            rect: Rect.fromCenter(
                              center: Offset(
                                island.center.dx,
                                island.center.dy + island.ry + 10,
                              ),
                              width: 260,
                              height: 30,
                            ),
                            child: Directionality(
                              textDirection: appTextDirection,
                              child: IgnorePointer(
                                child: Center(
                                  child: _DistrictBadge(
                                    island: island,
                                    isArabic: widget.isArabic,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final BuildingDefinition def in depthSortedDefs)
                          if (builtByKey[def.buildingKey] != null)
                            Positioned.fromRect(
                              rect: _rectForBuilding(def),
                              child: CityBuildingNode(
                                building: builtByKey[def.buildingKey]!,
                                serverNowUtc: widget.serverNowUtc,
                                isArabic: widget.isArabic,
                                appTextDirection: appTextDirection,
                                isSelected: widget.selectedBuildingKey ==
                                    def.buildingKey,
                                onTap: () => widget
                                    .onBuildingTap(builtByKey[def.buildingKey]!),
                              ),
                            )
                          else
                            Positioned.fromRect(
                              rect: _rectForEmptyPlot(def),
                              child: _EmptyBuildingPlotNode(
                                definition: def,
                                isArabic: widget.isArabic,
                                appTextDirection: appTextDirection,
                                onTap: () => widget.onEmptyPlotTap?.call(def),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.selectedBuildingKey != null &&
                widget.radialOverlayBuilder != null)
              AnimatedBuilder(
                animation: _transformationController,
                builder: (BuildContext context, Widget? _) {
                  final BuildingDefinition selectedDef =
                      BuildingCatalog.byKey(widget.selectedBuildingKey!);
                  final Offset worldAnchor = selectedDef.mapPosition;
                  final Offset transformed = MatrixUtils.transformPoint(
                    _transformationController.value,
                    worldAnchor,
                  );
                  return widget.radialOverlayBuilder!(
                    context,
                    transformed,
                    viewport,
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Rect _rectForBuilding(BuildingDefinition def) {
    return Rect.fromCenter(
      center: Offset(def.mapPosition.dx, def.mapPosition.dy - 6),
      width: def.footprintSize.width * 1.16,
      height: def.footprintSize.height * 1.16,
    );
  }

  Rect _rectForEmptyPlot(BuildingDefinition def) {
    return Rect.fromCenter(
      center: def.mapPosition,
      width: math.min(144.0, def.footprintSize.width * 1.06),
      height: math.min(118.0, def.footprintSize.height * 1.06),
    );
  }
}

class _DistrictBadge extends StatelessWidget {
  const _DistrictBadge({
    required this.island,
    required this.isArabic,
  });

  final CityIslandSpec island;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark.withValues(alpha: 0.9),
        borderRadius: AppRadii.pillRadius,
        border: Border.all(
          color: island.accentColor.withValues(alpha: 0.65),
          width: 1.1,
        ),
      ),
      child: Text(
        isArabic ? island.nameAr : island.nameEn,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: island.accentColor,
              fontWeight: FontWeight.w700,
              fontSize: 10.5,
            ),
      ),
    );
  }
}

class _EmptyBuildingPlotNode extends StatelessWidget {
  const _EmptyBuildingPlotNode({
    required this.definition,
    required this.isArabic,
    required this.appTextDirection,
    required this.onTap,
  });

  final BuildingDefinition definition;
  final bool isArabic;
  final TextDirection appTextDirection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: appTextDirection,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('empty_plot_${definition.buildingKey}'),
          onTap: onTap,
          borderRadius: AppRadii.cardRadius,
          splashColor: definition.accentColor.withValues(alpha: 0.18),
          child: Stack(
            alignment: AlignmentDirectional.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _EmptyPlotDiamondPainter(
                    accentColor: definition.accentColor,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.hudPanelDark.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: definition.accentColor.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Icon(
                        definition.icon,
                        size: 15,
                        color: definition.accentColor.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.hudPanelDark.withValues(alpha: 0.9),
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: AppColors.borderGoldDark.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        isArabic ? definition.nameAr : definition.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Lv ${definition.requiredHqLevel}',
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPlotDiamondPainter extends CustomPainter {
  const _EmptyPlotDiamondPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.58);
    final double rx = size.width * 0.42;
    final double ry = size.height * 0.24;
    final Rect oval = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);

    canvas.drawOval(
      oval,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF23334D).withValues(alpha: 0.85),
            const Color(0xFF172337).withValues(alpha: 0.55),
          ],
        ).createShader(oval),
    );
    canvas.drawOval(
      oval.deflate(2),
      Paint()
        ..color = AppColors.goldPrimary.withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 1.15, height: ry * 1.15),
      Paint()
        ..color = accentColor.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _EmptyPlotDiamondPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor;
  }
}

class _UnifiedMetropolisPainter extends CustomPainter {
  const _UnifiedMetropolisPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect worldRect = Offset.zero & size;

    // Bright, clean evening urban granite & stone plaza surface (no heavy pitch-black veil or weird bars)
    final Paint cityBasePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.04),
        radius: 0.88,
        colors: <Color>[
          const Color(0xFF283A56).withValues(alpha: 0.92),
          const Color(0xFF1D2C43).withValues(alpha: 0.94),
          const Color(0xFF131D2E).withValues(alpha: 0.96),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(worldRect);
    canvas.drawRect(worldRect, cityBasePaint);

    // Subtle glowing unified urban plaza spanning all 3 sectors cleanly
    for (final CityIslandSpec district in CityDistrictLayout.islands) {
      _drawDistrictNeighborhood(canvas, district);
    }

    // Clean connecting avenue ribbons seamlessly bridging between adjacent urban districts
    for (final CityBridgeSpec road in CityDistrictLayout.bridges) {
      _drawMainBoulevard(canvas, road.from, road.to);
    }

    // Warm architectural plaza glow & cobblestone circle under each building slot
    for (final BuildingDefinition def in BuildingCatalog.allBuildings) {
      _drawPlotPad(canvas, def);
    }
  }

  void _drawMainBoulevard(Canvas canvas, Offset from, Offset to) {
    final Rect corridorBounds = Rect.fromPoints(from, to).inflate(60);
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xFF2C3E5C).withValues(alpha: 0.48)
        ..strokeWidth = 48.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xFF1A263A).withValues(alpha: 0.72)
        ..strokeWidth = 32.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = AppColors.goldPrimary.withValues(alpha: 0.32)
        ..strokeWidth = 1.4,
    );
    _drawStreetLampDots(canvas, from, to);
    // Soft ambient illumination over avenue corridor
    canvas.drawOval(
      corridorBounds,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            AppColors.goldBright.withValues(alpha: 0.05),
            Colors.transparent,
          ],
        ).createShader(corridorBounds),
    );
  }

  void _drawStreetLampDots(Canvas canvas, Offset from, Offset to) {
    final double dist = (to - from).distance;
    if (dist < 60) return;
    final int count = math.max(2, (dist / 110).floor());
    final Offset dir = (to - from) / dist;
    final Offset normal = Offset(-dir.dy, dir.dx) * 20.0;
    final Paint glowPaint = Paint()
      ..color = AppColors.goldBright.withValues(alpha: 0.24);
    final Paint bulbPaint = Paint()
      ..color = AppColors.goldBright.withValues(alpha: 0.85);

    for (int i = 1; i < count; i++) {
      final Offset p = Offset.lerp(from, to, i / count)!;
      for (final Offset lamp in <Offset>[p + normal, p - normal]) {
        canvas.drawCircle(lamp, 7.5, glowPaint);
        canvas.drawCircle(lamp, 2.0, bulbPaint);
      }
    }
  }

  void _drawDistrictNeighborhood(Canvas canvas, CityIslandSpec district) {
    // Soft illuminated slate town square right under each functional district (zero hard edges/lines)
    final Rect plazaBounds = Rect.fromCenter(
      center: district.center,
      width: district.rx * 1.45,
      height: district.ry * 1.45,
    );
    canvas.drawOval(
      plazaBounds,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF31476A).withValues(alpha: 0.72),
            const Color(0xFF253754).withValues(alpha: 0.42),
            Colors.transparent,
          ],
          stops: const <double>[0.0, 0.56, 1.0],
        ).createShader(plazaBounds),
    );

    // Subtle paved avenues bounded tightly inside each district's occupied block grid
    final double span = district.id == CityDistrictId.rawResources ? 1.15 : 2.35;
    for (final double line in const <double>[-0.5, 0.5]) {
      _drawAvenue(
        canvas,
        district.gridToWorld(line, -span),
        district.gridToWorld(line, span),
      );
      _drawAvenue(
        canvas,
        district.gridToWorld(-span, line),
        district.gridToWorld(span, line),
      );
    }

    _drawDistrictSpecialtyGround(canvas, district);
  }

  void _drawAvenue(Canvas canvas, Offset start, Offset end) {
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = const Color(0xFF1C293E).withValues(alpha: 0.78)
        ..strokeWidth = 22.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = AppColors.goldPrimary.withValues(alpha: 0.22)
        ..strokeWidth = 1.0,
    );
  }

  void _drawDistrictSpecialtyGround(Canvas canvas, CityIslandSpec district) {
    switch (district.id) {
      case CityDistrictId.projectsCommerce:
        final Rect plaza =
            Rect.fromCenter(center: district.center, width: 360, height: 220);
        canvas.drawOval(
          plaza,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                AppColors.goldBright.withValues(alpha: 0.16),
                Colors.transparent,
              ],
            ).createShader(plaza),
        );
        canvas.drawOval(
          Rect.fromCenter(center: district.center, width: 230, height: 140),
          Paint()
            ..color = AppColors.goldBright.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      case CityDistrictId.militaryUtility:
        final Rect plaza =
            Rect.fromCenter(center: district.center, width: 290, height: 180);
        canvas.drawOval(
          plaza,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                AppColors.neonTechAccent.withValues(alpha: 0.12),
                Colors.transparent,
              ],
            ).createShader(plaza),
        );
      case CityDistrictId.rawResources:
        final Rect plaza =
            Rect.fromCenter(center: district.center, width: 260, height: 160);
        canvas.drawOval(
          plaza,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                AppColors.statusSuccess.withValues(alpha: 0.12),
                Colors.transparent,
              ],
            ).createShader(plaza),
        );
    }
  }

  void _drawPlotPad(Canvas canvas, BuildingDefinition def) {
    final Offset center = Offset(def.mapPosition.dx, def.mapPosition.dy + 12);
    final double rx = math.min(64.0, def.footprintSize.width * 0.40);
    final double ry = math.min(36.0, def.footprintSize.height * 0.22);
    final Rect plazaOval =
        Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);

    canvas.drawOval(
      plazaOval,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF0A111C).withValues(alpha: 0.42),
            const Color(0xFF0A111C).withValues(alpha: 0.0),
          ],
        ).createShader(plazaOval),
    );
  }

  @override
  bool shouldRepaint(covariant _UnifiedMetropolisPainter oldDelegate) => false;
}
