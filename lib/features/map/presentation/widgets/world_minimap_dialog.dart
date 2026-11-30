import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_biome.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorldMiniMapDialog extends StatelessWidget {
  const WorldMiniMapDialog({
    required this.mapState,
    this.activeMarches = const <WorldMarch>[],
    super.key,
  });

  final WorldMapState mapState;
  final List<WorldMarch> activeMarches;

  static Future<MapCoord?> show(
    BuildContext context, {
    required WorldMapState mapState,
    List<WorldMarch> activeMarches = const <WorldMarch>[],
  }) {
    return showDialog<MapCoord>(
      context: context,
      builder: (BuildContext _) => WorldMiniMapDialog(
        mapState: mapState,
        activeMarches: activeMarches,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<({String label, MapCoord coord, Color color})> regionPresets =
        <({String label, MapCoord coord, Color color})>[
      (
        label: isArabic ? 'العاصمة' : 'Capital',
        coord: WorldMapConfig.exchangeCoord,
        color: AppColors.goldBright,
      ),
      (
        label: isArabic ? 'المرتفعات' : 'Highlands',
        coord: const MapCoord(x: 100, y: 36),
        color: AppColors.statusInfo,
      ),
      (
        label: isArabic ? 'البترول' : 'Oil Basin',
        coord: const MapCoord(x: 42, y: 100),
        color: AppColors.statusWarning,
      ),
      (
        label: isArabic ? 'الحدائق' : 'Estates',
        coord: const MapCoord(x: 158, y: 100),
        color: AppColors.statusSuccess,
      ),
      (
        label: isArabic ? 'الواجهة' : 'Waterfront',
        coord: const MapCoord(x: 100, y: 164),
        color: AppColors.neonTechAccent,
      ),
    ];

    return Dialog(
      key: const Key('world_minimap_dialog'),
      backgroundColor: AppColors.hudPanelElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.cardRadius,
        side: BorderSide(color: AppColors.goldPrimary, width: 1.4),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.globe,
                    color: AppColors.goldBright,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'خريطة القارة (200x200)'
                          : 'Continent Mini-Map (200x200)',
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              Text(
                isArabic
                    ? 'اضغط في أي مكان للانتقال الفوري بالكاميرا.'
                    : 'Tap anywhere on the continent to jump immediately.',
                style:
                    textTheme.labelSmall?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: ClipRRect(
                    borderRadius: AppRadii.cardRadius,
                    child: GestureDetector(
                      key: const Key('minimap_touch_surface'),
                      onTapUp: (TapUpDetails details) {
                        final int tx = ((details.localPosition.dx / 260.0) *
                                WorldMapConfig.gridSize)
                            .floor()
                            .clamp(
                              WorldMapConfig.minCoord,
                              WorldMapConfig.maxCoord,
                            );
                        final int ty = ((details.localPosition.dy / 260.0) *
                                WorldMapConfig.gridSize)
                            .floor()
                            .clamp(
                              WorldMapConfig.minCoord,
                              WorldMapConfig.maxCoord,
                            );
                        Navigator.of(context).pop(MapCoord(x: tx, y: ty));
                      },
                      child: CustomPaint(
                        painter: _ContinentMiniMapPainter(
                          mapState: mapState,
                          activeMarches: activeMarches,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: regionPresets.map((
                  ({String label, MapCoord coord, Color color}) item,
                ) {
                  return InkWell(
                    onTap: () => Navigator.of(context).pop(item.coord),
                    borderRadius: AppRadii.pillRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.14),
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: item.color.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Text(
                        item.label,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  _MiniLegendDot(
                    color: AppColors.neonTechAccent,
                    label: isArabic ? 'مقري' : 'My HQ',
                  ),
                  _MiniLegendDot(
                    color: AppColors.goldBright,
                    label: isArabic ? 'البورصة' : 'Exchange',
                  ),
                  _MiniLegendDot(
                    color: AppColors.statusDanger,
                    label: isArabic ? 'شركات منافسة' : 'Rivals',
                  ),
                  _MiniLegendDot(
                    color: AppColors.statusSuccess,
                    label: isArabic ? 'موارد' : 'Resources',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniLegendDot extends StatelessWidget {
  const _MiniLegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
        ),
      ],
    );
  }
}

class _ContinentMiniMapPainter extends CustomPainter {
  const _ContinentMiniMapPainter({
    required this.mapState,
    required this.activeMarches,
  });

  final WorldMapState mapState;
  final List<WorldMarch> activeMarches;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double sx = w / WorldMapConfig.gridSize;
    final double sy = h / WorldMapConfig.gridSize;

    // Base continent backdrop
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF0A1421),
    );

    // 5 Region color blocks sampled in coarse 10x10 cells for speed
    for (int gy = 0; gy < WorldMapConfig.gridSize; gy += 10) {
      for (int gx = 0; gx < WorldMapConfig.gridSize; gx += 10) {
        final WorldBiomeRegion reg =
            WorldMapGeography.regionAt(gx + 5, gy + 5);
        canvas.drawRect(
          Rect.fromLTWH(gx * sx, gy * sy, 10 * sx + 0.5, 10 * sy + 0.5),
          Paint()..color = reg.miniMapColor.withValues(alpha: 0.72),
        );
      }
    }

    // Scenic waterways
    final Paint waterPaint = Paint()
      ..color = const Color(0xFF0E4A70).withValues(alpha: 0.85)
      ..strokeWidth = 2.6;
    for (int x = 0; x < WorldMapConfig.gridSize; x += 2) {
      if (WorldMapGeography.isWaterway(x, 54)) {
        canvas.drawCircle(Offset(x * sx, 54 * sy), 1.4, waterPaint);
      }
      if (WorldMapGeography.isWaterway(x, 148)) {
        canvas.drawCircle(Offset(x * sx, 148 * sy), 1.4, waterPaint);
      }
    }

    // Cardinal Golden Highways + Ring Road
    final Paint roadPaint = Paint()
      ..color = AppColors.goldPrimary.withValues(alpha: 0.35)
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(100 * sx, 0), Offset(100 * sx, h), roadPaint);
    canvas.drawLine(Offset(0, 100 * sy), Offset(w, 100 * sy), roadPaint);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(100 * sx, 100 * sy),
        width: 24 * sx,
        height: 24 * sy,
      ),
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Loaded tiles plotted by role
    for (final WorldMapTile tile in mapState.tilesByKey.values) {
      if (tile.tileType == WorldTileType.empty) {
        continue;
      }
      final Color c = tile.tileType == WorldTileType.playerHq
          ? (tile.isOwnedBy(mapState.currentUserId)
              ? AppColors.neonTechAccent
              : AppColors.goldPrimary)
          : tile.tileType.accentColor;
      canvas.drawCircle(
        Offset(tile.x * sx, tile.y * sy),
        tile.tileType == WorldTileType.playerHq ? 2.4 : 1.5,
        Paint()..color = c.withValues(alpha: 0.88),
      );
    }

    // Active marches
    for (final WorldMarch m in activeMarches) {
      if (!m.isActive) {
        continue;
      }
      canvas.drawLine(
        Offset(m.origin.x * sx, m.origin.y * sy),
        Offset(m.target.x * sx, m.target.y * sy),
        Paint()
          ..color = m.marchType.accentColor.withValues(alpha: 0.85)
          ..strokeWidth = 1.4,
      );
    }

    // Royal Capital sovereign crown dot (100,100)
    canvas.drawCircle(
      Offset(100 * sx, 100 * sy),
      6.5,
      Paint()..color = AppColors.goldBright.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      Offset(100 * sx, 100 * sy),
      3.4,
      Paint()..color = AppColors.goldBright,
    );

    // 4 Regional Cities in the 4 quadrants
    for (final MapCoord city in WorldMapConfig.regionalCityCoords) {
      canvas.drawCircle(
        Offset(city.x * sx, city.y * sy),
        5.0,
        Paint()..color = AppColors.goldPrimary.withValues(alpha: 0.24),
      );
      canvas.drawCircle(
        Offset(city.x * sx, city.y * sy),
        2.6,
        Paint()..color = AppColors.goldPrimary,
      );
    }

    // Player HQ beacon
    final MapCoord? hq = mapState.myHqCoord;
    if (hq != null) {
      canvas.drawCircle(
        Offset(hq.x * sx, hq.y * sy),
        6.5,
        Paint()..color = AppColors.neonTechAccent.withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        Offset(hq.x * sx, hq.y * sy),
        3.5,
        Paint()..color = AppColors.neonTechAccent,
      );
    }

    // Current camera viewport box
    final MapCoord cam = mapState.cameraCenter;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cam.x * sx, cam.y * sy),
        width: 16 * sx,
        height: 22 * sy,
      ),
      Paint()
        ..color = AppColors.textPrimary.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // Border frame
    canvas.drawRect(
      Rect.fromLTWH(0.5, 0.5, w - 1, h - 1),
      Paint()
        ..color = AppColors.goldPrimary.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _ContinentMiniMapPainter oldDelegate) {
    return oldDelegate.mapState != mapState ||
        oldDelegate.activeMarches.length != activeMarches.length;
  }
}
