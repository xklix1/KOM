import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Computes the current live coordinate of [march] at [nowUtc].
///
/// Gathering and camping marches remain stationed at [WorldMarch.target].
/// Moving marches interpolate between origin and target using
/// [WorldMarch.progressAt] so camera-jump lands on the march's live position.
MapCoord liveCoordForMarch(WorldMarch march, DateTime nowUtc) {
  if (march.isGathering || march.isCamping) {
    return march.target.clamped();
  }
  final double progress = march.progressAt(nowUtc).clamp(0.0, 1.0);
  final MapCoord from =
      march.status == 'returning' ? march.target : march.origin;
  final MapCoord to =
      march.status == 'returning' ? march.origin : march.target;
  return MapCoord(
    x: (from.x + ((to.x - from.x) * progress)).round(),
    y: (from.y + ((to.y - from.y) * progress)).round(),
  ).clamped();
}

/// Collapsible side dropdown listing active field marches on the World Map.
///
/// Remains collapsed by default as a compact counter pill below the Stamina /
/// Home Distance indicator so the map stays unobstructed until expanded.
class WorldMapMarchesDrawer extends StatefulWidget {
  const WorldMapMarchesDrawer({
    required this.activeMarches,
    required this.maxMarches,
    required this.serverNowUtc,
    required this.isArabic,
    this.currentUserId,
    this.isMutating = false,
    this.onLocateMarchTap,
    this.onOpenMarchDetailsTap,
    this.onRecallMarchTap,
    super.key,
  });

  final List<WorldMarch> activeMarches;
  final String? currentUserId;
  final int maxMarches;
  final DateTime serverNowUtc;
  final bool isArabic;
  final bool isMutating;
  final ValueChanged<WorldMarch>? onLocateMarchTap;
  final ValueChanged<WorldMarch>? onOpenMarchDetailsTap;
  final ValueChanged<WorldMarch>? onRecallMarchTap;

  @override
  State<WorldMapMarchesDrawer> createState() => _WorldMapMarchesDrawerState();
}

class _WorldMapMarchesDrawerState extends State<WorldMapMarchesDrawer>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;

  List<WorldMarch> get _visibleMarches {
    final String? uid = widget.currentUserId;
    if (uid == null || uid.isEmpty) {
      return widget.activeMarches;
    }
    return widget.activeMarches
        .where((WorldMarch m) => m.ownerUserId == uid)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<WorldMarch> visibleMarches = _visibleMarches;
    final int count = visibleMarches.length;
    final int cap = math.max(1, widget.maxMarches);
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double panelWidth = math.min(242.0, math.max(196.0, screenWidth - 84.0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _buildTogglePill(context, count: count, cap: cap),
        AnimatedSize(
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOutCubic,
          alignment: AlignmentDirectional.topStart,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _buildExpandedPanel(
                    context,
                    visibleMarches: visibleMarches,
                    width: panelWidth,
                    count: count,
                    cap: cap,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildTogglePill(
    BuildContext context, {
    required int count,
    required int cap,
  }) {
    final bool hasMarches = count > 0;
    final Color accentColor = hasMarches ? AppColors.goldBright : AppColors.textSecondary;
    final Color borderColor = _expanded
        ? AppColors.goldBright
        : hasMarches
            ? AppColors.goldPrimary.withValues(alpha: 0.85)
            : AppColors.borderGoldDark.withValues(alpha: 0.65);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('map_marches_drawer_toggle'),
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: AppRadii.pillRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 10,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: AppColors.hudPanelDark.withValues(alpha: 0.90),
            borderRadius: AppRadii.pillRadius,
            border: Border.all(color: borderColor, width: _expanded ? 1.3 : 1.0),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasMarches ? AppColors.statusSuccess : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                LucideIcons.radar,
                size: 14,
                color: accentColor,
              ),
              const SizedBox(width: 5),
              Text(
                widget.isArabic ? 'الحملات $count/$cap' : 'Marches $count/$cap',
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 16,
                color: accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedPanel(
    BuildContext context, {
    required List<WorldMarch> visibleMarches,
    required double width,
    required int count,
    required int cap,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('map_marches_side_panel'),
      width: width,
      decoration: BoxDecoration(
        color: AppColors.hudPanelElevated.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.goldPrimary.withValues(alpha: 0.58),
          width: 1.1,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x8A000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 6, 6),
            child: Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.radar,
                  size: 14,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.isArabic
                        ? 'الحملات بالخارج ($count/$cap)'
                        : 'Field Marches ($count/$cap)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                InkWell(
                  key: const Key('map_marches_drawer_close'),
                  onTap: () => setState(() => _expanded = false),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: AppColors.borderGoldDark.withValues(alpha: 0.5),
          ),
          if (visibleMarches.isEmpty)
            _buildEmptyState(context, textTheme)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 215),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(6),
                itemCount: visibleMarches.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(height: 6),
                itemBuilder: (BuildContext context, int index) {
                  return _buildMarchItemCard(
                    context,
                    march: visibleMarches[index],
                    textTheme: textTheme,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, TextTheme textTheme) {
    return Padding(
      key: const Key('map_marches_empty_state'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            LucideIcons.radar,
            size: 20,
            color: AppColors.textSecondary.withValues(alpha: 0.75),
          ),
          const SizedBox(height: 6),
          Text(
            widget.isArabic
                ? 'لا توجد حملات خارج المقر حالياً'
                : 'No marches outside HQ right now',
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            widget.isArabic
                ? 'اضغط على أي هدف في الخريطة لإرسال حملة.'
                : 'Tap any map target to dispatch a march.',
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarchItemCard(
    BuildContext context, {
    required WorldMarch march,
    required TextTheme textTheme,
  }) {
    final DateTime nowUtc = widget.serverNowUtc;
    final Color accentColor = _statusColor(march);
    final IconData icon = _statusIcon(march);
    final Duration remaining = march.remainingAt(nowUtc);
    final MapCoord liveCoord = liveCoordForMarch(march, nowUtc);
    final int totalUnits = march.units.fold<int>(
      0,
      (int sum, UnitOrderEntry entry) => sum + entry.count,
    );
    final String? uid = widget.currentUserId;
    final bool isOwn =
        uid == null || uid.isEmpty || march.ownerUserId == uid;
    final bool canRecall =
        isOwn && march.canRecall && widget.onRecallMarchTap != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('map_march_drawer_item_${march.id}'),
        onTap: () => widget.onLocateMarchTap?.call(march),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.hudPanelDark.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.42),
              width: 0.9,
            ),
          ),
          padding: const EdgeInsets.all(7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(icon, size: 14, color: accentColor),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${march.marchType.label(isArabic: widget.isArabic)} · ${march.targetLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    march.isCamping
                        ? (widget.isArabic ? 'متمركز' : 'Camped')
                        : formatCountdown(remaining, isArabic: widget.isArabic),
                    style: AppTypography.timer.copyWith(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _statusLocationText(march, liveCoord, nowUtc),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ),
              if (march.isGathering) ...<Widget>[
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: AppRadii.pillRadius,
                  child: LinearProgressIndicator(
                    value: march.progressAt(nowUtc),
                    minHeight: 3.5,
                    backgroundColor: AppColors.bgNightSky,
                    color: AppColors.statusSuccess,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.users,
                    size: 11,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.isArabic
                          ? '${NumberFormatter.compact(totalUnits)} جندي'
                          : '${NumberFormatter.compact(totalUnits)} troops',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.textPrimary,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ),
                  _MarchActionChip(
                    key: Key('map_march_locate_${march.id}'),
                    icon: LucideIcons.crosshair,
                    tooltip: widget.isArabic ? 'تحديد على الخريطة' : 'Locate',
                    color: AppColors.textPrimary,
                    borderColor: AppColors.borderGoldDark.withValues(alpha: 0.7),
                    onTap: () => widget.onLocateMarchTap?.call(march),
                  ),
                  if (widget.onOpenMarchDetailsTap != null) ...<Widget>[
                    const SizedBox(width: 4),
                    _MarchActionChip(
                      key: Key('map_march_details_${march.id}'),
                      icon: LucideIcons.info,
                      tooltip: widget.isArabic ? 'التفاصيل' : 'Details',
                      color: AppColors.goldBright,
                      borderColor: AppColors.borderGoldDark.withValues(alpha: 0.8),
                      onTap: () => widget.onOpenMarchDetailsTap?.call(march),
                    ),
                  ],
                  if (canRecall) ...<Widget>[
                    const SizedBox(width: 4),
                    _MarchActionChip(
                      key: Key('map_march_recall_${march.id}'),
                      icon: LucideIcons.undo2,
                      label: widget.isArabic ? 'سحب' : 'Recall',
                      tooltip: widget.isArabic ? 'سحب الحملة' : 'Recall March',
                      color: AppColors.goldBright,
                      borderColor: AppColors.goldPrimary,
                      onTap: widget.isMutating
                          ? null
                          : () => widget.onRecallMarchTap?.call(march),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(WorldMarch march) {
    if (march.isGathering) {
      return AppColors.statusSuccess;
    }
    if (march.isCamping) {
      return const Color(0xFF10B981);
    }
    return march.marchType.accentColor;
  }

  IconData _statusIcon(WorldMarch march) {
    if (march.isGathering) {
      return LucideIcons.pickaxe;
    }
    if (march.isCamping) {
      return LucideIcons.tent;
    }
    return march.marchType.icon;
  }

  String _statusLocationText(
    WorldMarch march,
    MapCoord liveCoord,
    DateTime nowUtc,
  ) {
    if (march.isGathering) {
      final int gathered = march.estimatedGatheredAt(nowUtc);
      return widget.isArabic
          ? 'يجمع ${march.target.formatted} · ${NumberFormatter.compact(gathered)}/${NumberFormatter.compact(march.targetResourceCap)}'
          : 'Gathering ${march.target.formatted} · ${NumberFormatter.compact(gathered)}/${NumberFormatter.compact(march.targetResourceCap)}';
    }
    if (march.isCamping) {
      return widget.isArabic
          ? 'معسكر متمركز عند ${march.target.formatted}'
          : 'Camp stationed at ${march.target.formatted}';
    }
    if (march.status == 'returning') {
      return widget.isArabic
          ? 'عائد للمقر · الآن ${liveCoord.formatted}'
          : 'Returning to HQ · Now ${liveCoord.formatted}';
    }
    return widget.isArabic
        ? 'الآن ${liveCoord.formatted} · هدف ${march.target.formatted}'
        : 'Now ${liveCoord.formatted} → ${march.target.formatted}';
  }
}

class _MarchActionChip extends StatelessWidget {
  const _MarchActionChip({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.borderColor,
    required this.onTap,
    this.label,
    super.key,
  });

  final IconData icon;
  final String? label;
  final String tooltip;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color effectiveColor =
        enabled ? color : color.withValues(alpha: 0.45);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: label == null ? 5 : 7,
            vertical: 3.5,
          ),
          decoration: BoxDecoration(
            color: AppColors.hudPanelDark.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: enabled ? borderColor : borderColor.withValues(alpha: 0.35),
              width: 0.85,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 12, color: effectiveColor),
              if (label != null) ...<Widget>[
                const SizedBox(width: 3),
                Text(
                  label!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: effectiveColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 10.5,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
