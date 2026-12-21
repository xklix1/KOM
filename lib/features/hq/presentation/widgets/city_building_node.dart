import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CityBuildingNode extends StatefulWidget {
  const CityBuildingNode({
    required this.building,
    required this.serverNowUtc,
    required this.isArabic,
    required this.appTextDirection,
    required this.onTap,
    this.isSelected = false,
    this.hasCollectible = false,
    this.onCollectTap,
    super.key,
  });

  final PlayerBuilding building;
  final DateTime serverNowUtc;
  final bool isArabic;
  final TextDirection appTextDirection;
  final VoidCallback onTap;
  final bool isSelected;
  final bool hasCollectible;
  final VoidCallback? onCollectTap;

  @override
  State<CityBuildingNode> createState() => _CityBuildingNodeState();
}

class _CityBuildingNodeState extends State<CityBuildingNode>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  late final Animation<double> _bounceScale;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _bounceScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 0.92)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.92, end: 1.055)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.055, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
    ]).animate(_bounceCtrl);
  }

  @override
  void didUpdateWidget(covariant CityBuildingNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _bounceCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    _bounceCtrl.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final PlayerBuilding building = widget.building;
    final BuildingDefinition def = building.definition;
    final bool isUpgrading = building.isUpgradingAt(widget.serverNowUtc);
    final Duration remaining = isUpgrading && building.upgradeEndsAt != null
        ? building.upgradeEndsAt!.toUtc().difference(widget.serverNowUtc.toUtc())
        : Duration.zero;
    final Color borderColor = isUpgrading
        ? AppColors.neonTechAccent
        : (building.isParentHq ? AppColors.goldBright : AppColors.borderGoldDark);

    return Directionality(
      textDirection: widget.appTextDirection,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('building_node_${building.buildingKey}'),
          onTap: _handleTap,
          borderRadius: AppRadii.cardLargeRadius,
          splashColor: def.accentColor.withValues(alpha: 0.2),
          child: ScaleTransition(
            scale: _bounceScale,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: <Widget>[
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        CustomPaint(
                          painter: _BuildingGroundPadPainter(
                            accentColor: def.accentColor,
                            isUpgrading: isUpgrading,
                            isSelected: widget.isSelected,
                          ),
                        ),
                        Transform.flip(
                          flipX: building.buildingKey == 'gear_workshop' ||
                              building.buildingKey == 'research_center',
                          child: Image.asset(
                            def.assetPath,
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomCenter,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (
                              BuildContext _,
                              Object _,
                              StackTrace? _,
                            ) {
                              return CustomPaint(
                                painter: _BuildingArtworkPainter(
                                  archetype: def.archetype,
                                  accentColor: def.accentColor,
                                  tierIndex: building.visualTierIndex,
                                  isUpgrading: isUpgrading,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.hasCollectible && !isUpgrading)
                  PositionedDirectional(
                    top: -12,
                    start: 0,
                    end: 0,
                    child: Center(
                      child: _FloatingCollectBubble(
                        buildingKey: building.buildingKey,
                        accentColor: def.accentColor,
                        onTap: widget.onCollectTap ?? _handleTap,
                      ),
                    ),
                  ),
                if (isUpgrading)
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    end: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hudPanelDark.withValues(alpha: 0.94),
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(
                            color: AppColors.neonTechAccent,
                            width: 1.2,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color:
                                  AppColors.neonTechAccent.withValues(alpha: 0.3),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              LucideIcons.hammer,
                              size: 11,
                              color: AppColors.neonTechAccent,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Text(
                              formatCountdown(remaining, isArabic: widget.isArabic),
                              style: AppTypography.tabular(
                                Theme.of(context).textTheme.labelSmall!.copyWith(
                                      color: AppColors.goldBright,
                                      fontSize: 10,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Container(
                constraints: const BoxConstraints(minHeight: 24),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  gradient: AppColors.hudPillGradient,
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(
                    color: borderColor.withValues(alpha: 0.85),
                    width: 1.1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.bgNightSky.withValues(alpha: 0.82),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(def.icon, size: 11, color: def.accentColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        widget.isArabic ? def.nameAr : def.nameEn,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: def.accentColor.withValues(alpha: 0.2),
                        borderRadius: AppRadii.chipRadius,
                      ),
                      child: Text(
                        '${building.level}',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelSmall!.copyWith(
                                color: AppColors.goldBright,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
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
      ),
    );
  }
}

class _FloatingCollectBubble extends StatefulWidget {
  const _FloatingCollectBubble({
    required this.buildingKey,
    required this.accentColor,
    required this.onTap,
  });

  final String buildingKey;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  State<_FloatingCollectBubble> createState() => _FloatingCollectBubbleState();
}

class _FloatingCollectBubbleState extends State<_FloatingCollectBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final IconData icon = switch (widget.buildingKey) {
      'farm' => LucideIcons.wheat,
      'iron_foundry' => LucideIcons.hammer,
      'oil_refinery' => LucideIcons.droplet,
      _ => LucideIcons.coins,
    };
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext _, Widget? child) {
        final double dy = -math.sin(_ctrl.value * math.pi) * 6.0;
        final double scale = 0.96 + (math.sin(_ctrl.value * math.pi) * 0.08);
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: GestureDetector(
        key: Key('collect_bubble_${widget.buildingKey}'),
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            gradient: AppColors.goldBevelGradient,
            borderRadius: AppRadii.pillRadius,
            border: Border.all(color: AppColors.bgNightSky, width: 1.4),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.goldBright.withValues(alpha: 0.55),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Icon(icon, size: 14, color: AppColors.bgNightSky),
        ),
      ),
    );
  }
}

class _BuildingGroundPadPainter extends CustomPainter {
  const _BuildingGroundPadPainter({
    required this.accentColor,
    required this.isUpgrading,
    this.isSelected = false,
  });

  final Color accentColor;
  final bool isUpgrading;
  final bool isSelected;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset baseCenter = Offset(size.width * 0.5, size.height * 0.85);
    final double rx = size.width * 0.44;
    final double ry = size.height * 0.16;

    final Rect glowRect = Rect.fromCenter(
      center: baseCenter,
      width: rx * (isSelected ? 2.5 : 2.1),
      height: ry * (isSelected ? 2.7 : 2.2),
    );
    final Color glowColor = isSelected
        ? AppColors.goldBright
        : (isUpgrading ? AppColors.neonTechAccent : Colors.black);

    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            isSelected || isUpgrading
                ? glowColor.withValues(alpha: isSelected ? 0.50 : 0.34)
                : const Color(0xFF03060D).withValues(alpha: 0.58),
            Colors.transparent,
          ],
        ).createShader(glowRect),
    );

    if (isSelected) {
      canvas.drawOval(
        Rect.fromCenter(
          center: baseCenter,
          width: rx * 1.92,
          height: ry * 1.92,
        ),
        Paint()
          ..color = AppColors.goldBright.withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    } else if (isUpgrading) {
      canvas.drawOval(
        Rect.fromCenter(
          center: baseCenter,
          width: rx * 1.7,
          height: ry * 1.7,
        ),
        Paint()
          ..color = AppColors.neonTechAccent.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BuildingGroundPadPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.isUpgrading != isUpgrading ||
        oldDelegate.isSelected != isSelected;
  }
}

class _BuildingArtworkPainter extends CustomPainter {
  const _BuildingArtworkPainter({
    required this.archetype,
    required this.accentColor,
    required this.tierIndex,
    required this.isUpgrading,
  });

  final BuildingArchetype archetype;
  final Color accentColor;
  final int tierIndex;
  final bool isUpgrading;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset baseCenter = Offset(size.width * 0.5, size.height * 0.84);
    final double rx = size.width * 0.44;
    final double ry = size.height * 0.16;

    final Path padPath = Path()
      ..moveTo(baseCenter.dx, baseCenter.dy - ry)
      ..lineTo(baseCenter.dx + rx, baseCenter.dy)
      ..lineTo(baseCenter.dx, baseCenter.dy + ry)
      ..lineTo(baseCenter.dx - rx, baseCenter.dy)
      ..close();

    canvas.drawPath(
      padPath,
      Paint()..color = AppColors.hudPanelElevated.withValues(alpha: 0.92),
    );
    canvas.drawPath(
      padPath,
      Paint()
        ..color = (isUpgrading ? AppColors.neonTechAccent : accentColor)
            .withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isUpgrading ? 2.0 : 1.3,
    );

    if (isUpgrading) {
      canvas.drawOval(
        Rect.fromCenter(
          center: baseCenter,
          width: rx * 1.9,
          height: ry * 1.9,
        ),
        Paint()
          ..color = AppColors.neonTechAccent.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill,
      );
    }

    switch (archetype) {
      case BuildingArchetype.parentHq:
        _paintParentHq(canvas, size, baseCenter);
      case BuildingArchetype.kiosk:
        _paintPavilion(canvas, size, baseCenter, 0.46, 0.32, warmRoof: true);
      case BuildingArchetype.coffeeCart:
        _paintPavilion(canvas, size, baseCenter, 0.48, 0.34, warmRoof: false);
      case BuildingArchetype.farm:
        _paintFarm(canvas, size, baseCenter);
      case BuildingArchetype.supermarket:
        _paintSupermarket(canvas, size, baseCenter);
      case BuildingArchetype.softwareCompany:
        _paintTechTower(canvas, size, baseCenter);
      case BuildingArchetype.shippingCompany:
        _paintShippingHub(canvas, size, baseCenter);
      case BuildingArchetype.support:
        _paintSupermarket(canvas, size, baseCenter);
      case BuildingArchetype.expansion:
        _paintParentHq(canvas, size, baseCenter);
      case BuildingArchetype.resource:
        _paintSupermarket(canvas, size, baseCenter);
      case BuildingArchetype.military:
        _paintTechTower(canvas, size, baseCenter);
    }
  }

  void _paintParentHq(Canvas canvas, Size size, Offset baseCenter) {
    final double tierBoost = 1.0 + (tierIndex * 0.04);
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter,
      halfW: size.width * 0.34,
      halfD: size.height * 0.12,
      height: size.height * 0.22,
      leftColor: const Color(0xFF192338),
      rightColor: const Color(0xFF101829),
      topColor: const Color(0xFF283552),
      trimColor: AppColors.goldPrimary,
      drawWindows: true,
    );

    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(0, -size.height * 0.21),
      halfW: size.width * 0.25,
      halfD: size.height * 0.09,
      height: size.height * 0.32 * tierBoost,
      leftColor: const Color(0xFF212D46),
      rightColor: const Color(0xFF151E31),
      topColor: const Color(0xFF334366),
      trimColor: AppColors.goldBright,
      drawWindows: true,
    );

    final double upperY = size.height * (0.21 + 0.31 * tierBoost);
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(0, -upperY),
      halfW: size.width * 0.15,
      halfD: size.height * 0.055,
      height: size.height * 0.20,
      leftColor: const Color(0xFF2D3C5C),
      rightColor: const Color(0xFF1B263D),
      topColor: AppColors.goldPrimary,
      trimColor: AppColors.goldBright,
      drawWindows: true,
    );

    final Offset spireBase = baseCenter.translate(
      0,
      -(upperY + size.height * 0.20),
    );
    canvas.drawLine(
      spireBase,
      spireBase.translate(0, -size.height * 0.13),
      Paint()
        ..color = AppColors.goldBright
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(
      spireBase.translate(0, -size.height * 0.13),
      3.5,
      Paint()..color = AppColors.goldBright,
    );
  }

  void _paintPavilion(
    Canvas canvas,
    Size size,
    Offset baseCenter,
    double widthFactor,
    double heightFactor, {
    required bool warmRoof,
  }) {
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter,
      halfW: size.width * widthFactor * 0.55,
      halfD: size.height * 0.09,
      height: size.height * heightFactor,
      leftColor: const Color(0xFF1F2B42),
      rightColor: const Color(0xFF131C2E),
      topColor: warmRoof ? AppColors.goldPrimary : AppColors.borderGoldDark,
      trimColor: AppColors.goldBright,
      drawWindows: true,
    );
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(0, -size.height * heightFactor),
      halfW: size.width * widthFactor * 0.62,
      halfD: size.height * 0.10,
      height: size.height * 0.07,
      leftColor: AppColors.goldPrimary,
      rightColor: AppColors.borderGoldDark,
      topColor: AppColors.goldBright,
      trimColor: AppColors.goldBright,
      drawWindows: false,
    );
  }

  void _paintFarm(Canvas canvas, Size size, Offset baseCenter) {
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(-size.width * 0.10, 0),
      halfW: size.width * 0.20,
      halfD: size.height * 0.08,
      height: size.height * 0.24,
      leftColor: const Color(0xFF14332C),
      rightColor: const Color(0xFF0E2520),
      topColor: AppColors.statusSuccess.withValues(alpha: 0.78),
      trimColor: AppColors.statusSuccess,
      drawWindows: true,
      windowColor: AppColors.statusSuccess,
    );
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(size.width * 0.12, -4),
      halfW: size.width * 0.16,
      halfD: size.height * 0.07,
      height: size.height * 0.34,
      leftColor: const Color(0xFF183D34),
      rightColor: const Color(0xFF102B25),
      topColor: AppColors.statusSuccess,
      trimColor: AppColors.goldBright,
      drawWindows: true,
      windowColor: AppColors.goldBright,
    );
  }

  void _paintSupermarket(Canvas canvas, Size size, Offset baseCenter) {
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter,
      halfW: size.width * 0.33,
      halfD: size.height * 0.11,
      height: size.height * 0.30,
      leftColor: const Color(0xFF222E47),
      rightColor: const Color(0xFF151E32),
      topColor: const Color(0xFF2C3B5C),
      trimColor: AppColors.goldBright,
      drawWindows: true,
    );
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(0, -size.height * 0.30),
      halfW: size.width * 0.24,
      halfD: size.height * 0.08,
      height: size.height * 0.10,
      leftColor: AppColors.goldPrimary,
      rightColor: AppColors.borderGoldDark,
      topColor: AppColors.goldBright,
      trimColor: AppColors.goldBright,
      drawWindows: false,
    );
  }

  void _paintTechTower(Canvas canvas, Size size, Offset baseCenter) {
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter,
      halfW: size.width * 0.26,
      halfD: size.height * 0.10,
      height: size.height * 0.48,
      leftColor: const Color(0xFF13223B),
      rightColor: const Color(0xFF0D1729),
      topColor: const Color(0xFF1C3559),
      trimColor: AppColors.neonTechAccent,
      drawWindows: true,
      windowColor: AppColors.neonTechAccent,
    );
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(0, -size.height * 0.48),
      halfW: size.width * 0.16,
      halfD: size.height * 0.06,
      height: size.height * 0.14,
      leftColor: const Color(0xFF172C4C),
      rightColor: const Color(0xFF10203A),
      topColor: AppColors.neonTechAccent,
      trimColor: AppColors.neonTechAccent,
      drawWindows: false,
    );
  }

  void _paintShippingHub(Canvas canvas, Size size, Offset baseCenter) {
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(-size.width * 0.08, 0),
      halfW: size.width * 0.24,
      halfD: size.height * 0.09,
      height: size.height * 0.26,
      leftColor: const Color(0xFF1B2B44),
      rightColor: const Color(0xFF121E30),
      topColor: const Color(0xFF263E63),
      trimColor: AppColors.statusInfo,
      drawWindows: true,
      windowColor: AppColors.statusInfo,
    );
    _drawIsoBlock(
      canvas: canvas,
      center: baseCenter.translate(size.width * 0.16, 4),
      halfW: size.width * 0.14,
      halfD: size.height * 0.06,
      height: size.height * 0.36,
      leftColor: AppColors.goldPrimary,
      rightColor: AppColors.borderGoldDark,
      topColor: AppColors.goldBright,
      trimColor: AppColors.goldBright,
      drawWindows: false,
    );
  }

  void _drawIsoBlock({
    required Canvas canvas,
    required Offset center,
    required double halfW,
    required double halfD,
    required double height,
    required Color leftColor,
    required Color rightColor,
    required Color topColor,
    required Color trimColor,
    required bool drawWindows,
    Color windowColor = AppColors.goldBright,
  }) {
    final Offset bBottom = Offset(center.dx, center.dy + halfD);
    final Offset bLeft = Offset(center.dx - halfW, center.dy);
    final Offset bRight = Offset(center.dx + halfW, center.dy);

    final Offset tTop = Offset(center.dx, center.dy - halfD - height);
    final Offset tLeft = Offset(center.dx - halfW, center.dy - height);
    final Offset tRight = Offset(center.dx + halfW, center.dy - height);
    final Offset tBottom = Offset(center.dx, center.dy + halfD - height);

    final Path leftFace = Path()
      ..moveTo(bLeft.dx, bLeft.dy)
      ..lineTo(bBottom.dx, bBottom.dy)
      ..lineTo(tBottom.dx, tBottom.dy)
      ..lineTo(tLeft.dx, tLeft.dy)
      ..close();

    final Path rightFace = Path()
      ..moveTo(bBottom.dx, bBottom.dy)
      ..lineTo(bRight.dx, bRight.dy)
      ..lineTo(tRight.dx, tRight.dy)
      ..lineTo(tBottom.dx, tBottom.dy)
      ..close();

    final Path topFace = Path()
      ..moveTo(tTop.dx, tTop.dy)
      ..lineTo(tRight.dx, tRight.dy)
      ..lineTo(tBottom.dx, tBottom.dy)
      ..lineTo(tLeft.dx, tLeft.dy)
      ..close();

    canvas.drawPath(leftFace, Paint()..color = leftColor);
    canvas.drawPath(rightFace, Paint()..color = rightColor);
    canvas.drawPath(topFace, Paint()..color = topColor);

    final Paint trimPaint = Paint()
      ..color = trimColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(topFace, trimPaint);
    canvas.drawLine(bBottom, tBottom, trimPaint);

    if (drawWindows && height > 16) {
      final Paint winPaint = Paint()
        ..color = windowColor.withValues(alpha: 0.58)
        ..strokeWidth = 2.0;
      final int rows = math.max(1, (height / 11).floor());
      for (int r = 1; r <= rows; r++) {
        final double yOff = (height / (rows + 1)) * r;
        final double xInset = halfW * 0.24;
        final double ySlope = halfD * 0.24;
        canvas.drawLine(
          Offset(bLeft.dx + xInset, bLeft.dy + ySlope - yOff),
          Offset(bBottom.dx - xInset, bBottom.dy - ySlope - yOff),
          winPaint,
        );
        canvas.drawLine(
          Offset(bBottom.dx + xInset, bBottom.dy - ySlope - yOff),
          Offset(bRight.dx - xInset, bRight.dy + ySlope - yOff),
          winPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BuildingArtworkPainter oldDelegate) {
    return oldDelegate.archetype != archetype ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.tierIndex != tierIndex ||
        oldDelegate.isUpgrading != isUpgrading;
  }
}
