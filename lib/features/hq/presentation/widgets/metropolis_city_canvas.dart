import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/city_ambient_life_layer.dart';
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
    this.guidedBuildingKey,
    this.guidedBuildingOverlayBuilder,
    this.collectibleBuildingKeys = const <String>{},
    this.onCollectBubbleTap,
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
  final String? guidedBuildingKey;
  final RadialOverlayBuilder? guidedBuildingOverlayBuilder;
  final Set<String> collectibleBuildingKeys;
  final ValueChanged<PlayerBuilding>? onCollectBubbleTap;

  static const double worldSize = CityDistrictLayout.worldWidth;
  static const double worldHeight = CityDistrictLayout.worldHeight;

  @override
  State<MetropolisCityCanvas> createState() => _MetropolisCityCanvasState();
}

class _MetropolisCityCanvasState extends State<MetropolisCityCanvas> {
  final TransformationController _transformationController =
      TransformationController();
  Size? _lastViewportSize;
  bool _isClamping = false;
  double _gestureStartScale = 1.0;
  Offset _gestureStartFocalWorld = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_enforceBounds);
  }

  void _enforceBounds() {
    if (_isClamping) {
      return;
    }
    final Size? viewport = _lastViewportSize;
    if (viewport == null || viewport.isEmpty) {
      return;
    }
    final double coverScale = math.max(
      viewport.width / CityDistrictLayout.worldWidth,
      viewport.height / CityDistrictLayout.worldHeight,
    );
    final Matrix4 m = _transformationController.value;
    final double rawScale = m.storage[0];
    final double clampedScale = rawScale.clamp(coverScale, 1.85);

    double tx = m.storage[12];
    double ty = m.storage[13];
    if ((clampedScale - rawScale).abs() > 0.0005 && rawScale > 0) {
      final double ratio = clampedScale / rawScale;
      final Offset center = Offset(viewport.width * 0.5, viewport.height * 0.5);
      tx = center.dx - (center.dx - tx) * ratio;
      ty = center.dy - (center.dy - ty) * ratio;
    }

    final double minX =
        math.min(0.0, viewport.width - CityDistrictLayout.worldWidth * clampedScale);
    final double minY =
        math.min(0.0, viewport.height - CityDistrictLayout.worldHeight * clampedScale);
    final double clampedTx = tx.clamp(minX, 0.0);
    final double clampedTy = ty.clamp(minY, 0.0);

    if ((clampedScale - rawScale).abs() > 0.0005 ||
        (clampedTx - m.storage[12]).abs() > 0.5 ||
        (clampedTy - m.storage[13]).abs() > 0.5) {
      _isClamping = true;
      _transformationController.value = Matrix4.identity()
        ..setEntry(0, 0, clampedScale)
        ..setEntry(1, 1, clampedScale)
        ..setEntry(2, 2, clampedScale)
        ..setEntry(0, 3, clampedTx)
        ..setEntry(1, 3, clampedTy);
      _isClamping = false;
    }
  }

  @override
  void didUpdateWidget(covariant MetropolisCityCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Size? viewport = _lastViewportSize;
    if (viewport == null) {
      return;
    }
    if (oldWidget.recenterNonce != widget.recenterNonce) {
      _centerOnPoint(viewport, const Offset(768.0, 560.0));
    } else if (oldWidget.focusNonce != widget.focusNonce &&
        widget.focusIsland != null) {
      final CityIslandSpec island =
          CityDistrictLayout.islandById(widget.focusIsland!);
      _centerOnPoint(viewport, island.center);
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_enforceBounds);
    _transformationController.dispose();
    super.dispose();
  }

  void _centerOnPoint(Size viewport, Offset worldTarget) {
    final double coverScale = math.max(
      viewport.width / CityDistrictLayout.worldWidth,
      viewport.height / CityDistrictLayout.worldHeight,
    );
    final double initialScale = math.max(
      coverScale * 1.06,
      (viewport.width / CityDistrictLayout.worldWidth).clamp(0.25, 1.50),
    );
    final double minX = viewport.width - CityDistrictLayout.worldWidth * initialScale;
    final double minY = viewport.height - CityDistrictLayout.worldHeight * initialScale;
    final double tx = ((viewport.width * 0.5) - (worldTarget.dx * initialScale))
        .clamp(math.min(0.0, minX), 0.0);
    final double ty = ((viewport.height * 0.44) - (worldTarget.dy * initialScale))
        .clamp(math.min(0.0, minY), 0.0);

    _isClamping = true;
    _transformationController.value = Matrix4.identity()
      ..setEntry(0, 0, initialScale)
      ..setEntry(1, 1, initialScale)
      ..setEntry(2, 2, initialScale)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
    _isClamping = false;
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection appTextDirection = Directionality.of(context);
    final Map<String, PlayerBuilding> builtByKey = <String, PlayerBuilding>{
      for (final PlayerBuilding b in widget.buildings) b.buildingKey: b,
    };

    final List<BuildingDefinition> depthSortedDefs = BuildingCatalog.allBuildings
        .where(
          (BuildingDefinition d) =>
              CityDistrictLayout.activeCityBuildingKeys.contains(d.buildingKey),
        )
        .toList()
      ..sort((BuildingDefinition a, BuildingDefinition b) {
        return a.mapPosition.dy.compareTo(b.mapPosition.dy);
      });

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (_lastViewportSize == null) {
          _lastViewportSize = viewport;
          _centerOnPoint(viewport, const Offset(768.0, 560.0));
        } else {
          _lastViewportSize = viewport;
        }

        final double coverScale = math.max(
          viewport.width / CityDistrictLayout.worldWidth,
          viewport.height / CityDistrictLayout.worldHeight,
        );
        final double minScale = coverScale;

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (ScaleStartDetails details) {
                  final Matrix4 m = _transformationController.value;
                  final double s = m.storage[0];
                  _gestureStartScale = s > 0 ? s : coverScale;
                  _gestureStartFocalWorld = Offset(
                    (details.localFocalPoint.dx - m.storage[12]) /
                        _gestureStartScale,
                    (details.localFocalPoint.dy - m.storage[13]) /
                        _gestureStartScale,
                  );
                },
                onScaleUpdate: (ScaleUpdateDetails details) {
                  if (widget.selectedBuildingKey != null &&
                      details.focalPointDelta.distance > 6.0) {
                    widget.onBackgroundTap?.call();
                  }
                  final double nextScale =
                      (_gestureStartScale * details.scale).clamp(minScale, 1.85);
                  final double rawTx = details.localFocalPoint.dx -
                      (_gestureStartFocalWorld.dx * nextScale);
                  final double rawTy = details.localFocalPoint.dy -
                      (_gestureStartFocalWorld.dy * nextScale);
                  final double minX = math.min(
                    0.0,
                    viewport.width - CityDistrictLayout.worldWidth * nextScale,
                  );
                  final double minY = math.min(
                    0.0,
                    viewport.height - CityDistrictLayout.worldHeight * nextScale,
                  );
                  final double clampedTx = rawTx.clamp(minX, 0.0);
                  final double clampedTy = rawTy.clamp(minY, 0.0);
                  _isClamping = true;
                  _transformationController.value = Matrix4.identity()
                    ..setEntry(0, 0, nextScale)
                    ..setEntry(1, 1, nextScale)
                    ..setEntry(2, 2, nextScale)
                    ..setEntry(0, 3, clampedTx)
                    ..setEntry(1, 3, clampedTy);
                  _isClamping = false;
                },
                child: AnimatedBuilder(
                  animation: _transformationController,
                  builder: (BuildContext _, Widget? child) {
                    return OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      child: Transform(
                        transform: _transformationController.value,
                        alignment: Alignment.topLeft,
                        child: child,
                      ),
                    );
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
                          child: Image.asset(
                            GameAssets.modernCityBase,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.high,
                            errorBuilder: (
                              BuildContext _,
                              Object _,
                              StackTrace? _,
                            ) =>
                                Container(
                              color: const Color(0xFF1F2B1D),
                            ),
                          ),
                        ),
                        // Living ground layer: river shimmer, waterfalls, parade ground platoons & road patrols
                        Positioned.fill(
                          child: CityAmbientLifeLayer(
                            buildings: widget.buildings,
                            serverNowUtc: widget.serverNowUtc,
                            foregroundOnly: false,
                          ),
                        ),
                        // Military Parade Ground Marker (منصة الجيوش)
                        Positioned.fromRect(
                          rect: Rect.fromCenter(
                            center: CityDistrictLayout.paradeGroundCenter,
                            width: 170,
                            height: 44,
                          ),
                          child: Directionality(
                            textDirection: appTextDirection,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.68),
                                    borderRadius: AppRadii.pillRadius,
                                    border: Border.all(
                                      color: AppColors.goldBright
                                          .withValues(alpha: 0.75),
                                    ),
                                  ),
                                  child: Text(
                                    widget.isArabic
                                        ? 'منصة الجيوش'
                                        : 'Parade Ground',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: AppColors.goldBright,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ),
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
                                hasCollectible: widget.collectibleBuildingKeys
                                    .contains(def.buildingKey),
                                onCollectTap: widget.onCollectBubbleTap != null
                                    ? () => widget.onCollectBubbleTap!(
                                          builtByKey[def.buildingKey]!,
                                        )
                                    : null,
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
                        // Living sky & FX layer: chimney smoke, construction sparks, chopper, birds & clouds
                        Positioned.fill(
                          child: CityAmbientLifeLayer(
                            buildings: widget.buildings,
                            serverNowUtc: widget.serverNowUtc,
                            foregroundOnly: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ),
              ),
            if (widget.guidedBuildingKey != null &&
                widget.guidedBuildingOverlayBuilder != null)
              AnimatedBuilder(
                animation: _transformationController,
                builder: (BuildContext context, Widget? _) {
                  final BuildingDefinition targetDef =
                      BuildingCatalog.byKey(widget.guidedBuildingKey!);
                  final Offset worldAnchor = Offset(
                    targetDef.mapPosition.dx,
                    targetDef.mapPosition.dy - 10,
                  );
                  final Offset transformed = MatrixUtils.transformPoint(
                    _transformationController.value,
                    worldAnchor,
                  );
                  return widget.guidedBuildingOverlayBuilder!(
                    context,
                    transformed,
                    viewport,
                  );
                },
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
          ),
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
