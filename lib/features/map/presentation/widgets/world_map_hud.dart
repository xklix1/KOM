import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_bottom_dock.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_top_hud.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/world_map_marches_drawer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorldMapHudOverlay extends StatefulWidget {
  const WorldMapHudOverlay({
    required this.mapState,
    required this.isArabic,
    required this.onBackTap,
    required this.onCoordPillTap,
    required this.onJumpToMyHqTap,
    required this.onJumpToExchangeTap,
    required this.onZoomInTap,
    required this.onZoomOutTap,
    required this.onBookmarksTap,
    required this.onRefreshTap,
    required this.onFilterSelected,
    this.profile,
    this.onCombatHubTap,
    this.onRadarSearchTap,
    this.onMiniMapTap,
    this.onAllianceTap,
    this.onProfileTap,
    this.onVipTap,
    this.onStoreTap,
    this.onHeroesTap,
    this.onBagTap,
    this.onMailTap,
    this.onChatTap,
    this.onResourcesTap,
    this.onPowerTap,
    this.latestChatPreview,
    this.bagBadgeCount = 0,
    this.homeDirectionRadians,
    this.homeDistanceTiles,
    this.activeMarchesCount = 0,
    this.activeMarches = const <WorldMarch>[],
    this.currentUserId,
    this.maxMarches = 2,
    this.isMutatingMarch = false,
    this.onLocateMarchTap,
    this.onOpenMarchDetailsTap,
    this.onRecallMarchTap,
    this.unreadReportsCount = 0,
    this.serverNowUtc,
    super.key,
  });

  final List<WorldMarch> activeMarches;
  final String? currentUserId;
  final int maxMarches;
  final bool isMutatingMarch;
  final ValueChanged<WorldMarch>? onLocateMarchTap;
  final ValueChanged<WorldMarch>? onOpenMarchDetailsTap;
  final ValueChanged<WorldMarch>? onRecallMarchTap;

  final WorldMapState mapState;
  final bool isArabic;
  final VoidCallback onBackTap;
  final VoidCallback onCoordPillTap;
  final VoidCallback onJumpToMyHqTap;
  final VoidCallback onJumpToExchangeTap;
  final VoidCallback onZoomInTap;
  final VoidCallback onZoomOutTap;
  final VoidCallback onBookmarksTap;
  final VoidCallback onRefreshTap;
  final ValueChanged<WorldTileType?> onFilterSelected;
  final PlayerProfile? profile;
  final VoidCallback? onCombatHubTap;
  final VoidCallback? onRadarSearchTap;
  final VoidCallback? onMiniMapTap;
  final VoidCallback? onAllianceTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onVipTap;
  final VoidCallback? onStoreTap;
  final VoidCallback? onHeroesTap;
  final VoidCallback? onBagTap;
  final VoidCallback? onMailTap;
  final VoidCallback? onChatTap;
  final VoidCallback? onResourcesTap;
  final VoidCallback? onPowerTap;
  final ChatMessage? latestChatPreview;
  final int bagBadgeCount;
  final double? homeDirectionRadians;
  final int? homeDistanceTiles;
  final int activeMarchesCount;
  final int unreadReportsCount;
  final DateTime? serverNowUtc;

  @override
  State<WorldMapHudOverlay> createState() => _WorldMapHudOverlayState();
}

class _WorldMapHudOverlayState extends State<WorldMapHudOverlay> {
  bool _filtersExpanded = false;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final WorldMapState mapState = widget.mapState;
    final PlayerProfile? profile = widget.profile;
    final List<WorldTileType?> filters = <WorldTileType?>[
      null,
      WorldTileType.rebelCamp,
      WorldTileType.playerHq,
      WorldTileType.oilWell,
      WorldTileType.mineralMine,
      WorldTileType.farmland,
      WorldTileType.powerPlant,
    ];

    final bool showHomeIndicator =
        widget.homeDistanceTiles != null && widget.homeDistanceTiles! >= 4;
    final DateTime effectiveNowUtc =
        widget.serverNowUtc ?? DateTime.now().toUtc();
    final int curStamina = profile?.effectiveStaminaAt(effectiveNowUtc) ?? 120;
    final int maxStamina = profile?.staminaMax ?? 120;

    return Stack(
      children: <Widget>[
        // 1. Unified Conquerors Top HUD
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: ConquerorsTopHud(
            profile: profile,
            hqLevel: profile?.hqLevel ?? 1,
            isArabic: isArabic,
            resourceButtonKey: const Key('map_resource_vault_button'),
            onProfileTap: widget.onProfileTap ?? () {},
            onVipTap: widget.onVipTap ?? () {},
            onStoreTap: widget.onStoreTap ?? () {},
            onResourcesTap: widget.onResourcesTap,
            onPowerTap: widget.onPowerTap,
          ),
        ),

        // 2. Commander Stamina Bar + Floating Home Direction Indicator
        PositionedDirectional(
          top: 80,
          start: AppSpacing.xs,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Tooltip(
                message: isArabic
                    ? 'طاقة القائد لمهاجمة المتمردين (+1 كل 5 دقائق)'
                    : 'Commander Stamina for Rebel attacks (+1 / 5 min)',
                child: Container(
                  key: const Key('map_stamina_pill'),
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppColors.hudPillGradient,
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: AppColors.goldPrimary.withValues(alpha: 0.85),
                      width: 1.1,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.bgNightSky.withValues(alpha: 0.72),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.zap,
                        size: 14,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isArabic
                            ? 'طاقة $curStamina/$maxStamina'
                            : 'STA $curStamina/$maxStamina',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelSmall!.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 10.5,
                              ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 42,
                        child: ClipRRect(
                          borderRadius: AppRadii.pillRadius,
                          child: LinearProgressIndicator(
                            value: maxStamina > 0
                                ? (curStamina / maxStamina).clamp(0.0, 1.0)
                                : 0.0,
                            minHeight: 5,
                            backgroundColor: AppColors.bgNightSky,
                            color: AppColors.statusSuccess,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showHomeIndicator) ...<Widget>[
                const SizedBox(height: 6),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('map_home_direction_pill'),
                    onTap: widget.onJumpToMyHqTap,
                    borderRadius: AppRadii.pillRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.hudPillGradient,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color:
                              AppColors.neonTechAccent.withValues(alpha: 0.85),
                          width: 1.2,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.bgNightSky.withValues(alpha: 0.72),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Transform.rotate(
                            angle: widget.homeDirectionRadians ?? 0.0,
                            child: const Icon(
                              LucideIcons.arrowRight,
                              size: 16,
                              color: AppColors.neonTechAccent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isArabic
                                ? '${widget.homeDistanceTiles} كم · مقري'
                                : '${widget.homeDistanceTiles} km · My HQ',
                            style: AppTypography.tabular(
                              Theme.of(context).textTheme.labelSmall!.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              WorldMapMarchesDrawer(
                activeMarches: widget.activeMarches,
                currentUserId: widget.currentUserId,
                maxMarches: widget.maxMarches,
                serverNowUtc: widget.serverNowUtc ?? DateTime.now().toUtc(),
                isArabic: isArabic,
                isMutating: widget.isMutatingMarch,
                onLocateMarchTap: widget.onLocateMarchTap,
                onOpenMarchDetailsTap: widget.onOpenMarchDetailsTap,
                onRecallMarchTap: widget.onRecallMarchTap,
              ),
            ],
          ),
        ),

        // 3. End-Edge Tactical Medallion Rail (Clean Conquerors Style)
        PositionedDirectional(
          top: 94,
          end: AppSpacing.xs,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.onRadarSearchTap != null) ...<Widget>[
                _HudCircleButton(
                  key: const Key('map_radar_search_button'),
                  icon: LucideIcons.radar,
                  assetPath: GameAssets.hudMapRadar,
                  tooltip: isArabic ? 'البحث' : 'Radar',
                  accentColor: AppColors.neonTechAccent,
                  onTap: widget.onRadarSearchTap!,
                ),
                const SizedBox(height: 6),
              ],
              if (widget.onMiniMapTap != null) ...<Widget>[
                _HudCircleButton(
                  key: const Key('map_minimap_button'),
                  icon: LucideIcons.globe,
                  assetPath: GameAssets.btnContinentMap,
                  fallbackAssetPath: GameAssets.hudWorldMapBtn,
                  tooltip: isArabic ? 'خريطة العالم' : 'World Map',
                  onTap: widget.onMiniMapTap!,
                ),
                const SizedBox(height: 6),
              ],
              _HudCircleButton(
                key: const Key('map_jump_exchange_button'),
                icon: LucideIcons.crown,
                assetPath: GameAssets.btnRoyalCapital,
                fallbackAssetPath: GameAssets.medalFounder,
                tooltip: isArabic ? 'العاصمة الملكية' : 'Royal Capital',
                accentColor: AppColors.goldBright,
                onTap: widget.onJumpToExchangeTap,
              ),
              const SizedBox(height: 6),
              _HudCircleButton(
                key: const Key('map_filter_toggle_button'),
                icon: LucideIcons.slidersHorizontal,
                assetPath: GameAssets.hudMapFilter,
                tooltip: isArabic ? 'فلترة' : 'Filter',
                accentColor: _filtersExpanded || mapState.activeFilter != null
                    ? AppColors.goldBright
                    : AppColors.textSecondary,
                onTap: () => setState(
                  () => _filtersExpanded = !_filtersExpanded,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xCC0D1322),
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.65),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    InkWell(
                      key: const Key('map_zoom_in_button'),
                      onTap: widget.onZoomInTap,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          LucideIcons.plus,
                          size: 14,
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                    Container(
                      width: 18,
                      height: 1,
                      color: AppColors.borderGoldDark.withValues(alpha: 0.5),
                    ),
                    InkWell(
                      key: const Key('map_zoom_out_button'),
                      onTap: widget.onZoomOutTap,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(18),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          LucideIcons.minus,
                          size: 14,
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 4. Tactical World Strip + Bottom Unified Conquerors Dock
        PositionedDirectional(
          bottom: 0,
          start: 0,
          end: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_filtersExpanded)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 6),
                  child: Row(
                    children: filters.map((WorldTileType? type) {
                      final bool selected = mapState.activeFilter == type;
                      final Color accent =
                          type == null ? AppColors.goldBright : type.accentColor;
                      final String label = type == null
                          ? (isArabic ? 'الكل' : 'All')
                          : type.label(isArabic: isArabic);
                      final IconData icon =
                          type == null ? LucideIcons.globe : type.icon;

                      return Padding(
                        padding:
                            const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                        child: InkWell(
                          key: Key('map_filter_${type?.key ?? 'all'}'),
                          onTap: () => widget.onFilterSelected(type),
                          borderRadius: AppRadii.pillRadius,
                          child: Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient:
                                  selected ? null : AppColors.hudPillGradient,
                              color: selected
                                  ? accent.withValues(alpha: 0.24)
                                  : null,
                              borderRadius: AppRadii.pillRadius,
                              border: Border.all(
                                color: selected
                                    ? accent
                                    : AppColors.goldPrimary.withValues(alpha: 0.6),
                                width: selected ? 1.4 : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(icon, size: 14, color: accent),
                                const SizedBox(width: 5),
                                Text(
                                  label,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: selected
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

              // Single Clean Conquerors Coordinate Pill: 🔍 K1:(x,y) ⭐
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                    Container(
                      decoration: BoxDecoration(
                        gradient: AppColors.hudPillGradient,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: AppColors.goldPrimary.withValues(alpha: 0.85),
                          width: 1.1,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          InkWell(
                            key: const Key('map_coord_pill'),
                            onTap: widget.onCoordPillTap,
                            borderRadius: AppRadii.pillRadius,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                12,
                                5,
                                8,
                                5,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    LucideIcons.search,
                                    size: 13,
                                    color: AppColors.goldBright,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'K1:',
                                    style: AppTypography.coordinates.copyWith(
                                      fontSize: 11,
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    mapState.cameraCenter.formatted,
                                    style: AppTypography.coordinates.copyWith(
                                      fontSize: 12,
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (mapState.isLoadingViewport) ...<Widget>[
                                    const SizedBox(width: 6),
                                    const SizedBox(
                                      width: 10,
                                      height: 10,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 16,
                            color: AppColors.borderGoldDark
                                .withValues(alpha: 0.6),
                          ),
                          InkWell(
                            key: const Key('map_bookmarks_button'),
                            onTap: widget.onBookmarksTap,
                            borderRadius: AppRadii.pillRadius,
                            child: const Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                8,
                                5,
                                12,
                                5,
                              ),
                              child: Icon(
                                LucideIcons.star,
                                size: 14,
                                color: AppColors.goldBright,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onCombatHubTap != null) ...<Widget>[
                      const SizedBox(width: 8),
                      _WorldMiniActionPill(
                        key: const Key('map_combat_hub_button'),
                        icon: LucideIcons.swords,
                        label: isArabic ? 'القيادة' : 'Combat',
                        accentColor: AppColors.statusDanger,
                        onTap: widget.onCombatHubTap!,
                      ),
                    ],
                  ],
                  ),
                ),
              ),

              ConquerorsBottomDock(
                isArabic: isArabic,
                isWorldMap: true,
                onToggleCityWorldTap: widget.onBackTap,
                onHeroesTap: widget.onHeroesTap ?? () {},
                onBagTap: widget.onBagTap ?? () {},
                onMailTap: widget.onMailTap ?? widget.onCombatHubTap ?? () {},
                onAllianceTap: widget.onAllianceTap ?? () {},
                onChatTap: widget.onChatTap ?? () {},
                latestChatPreview: widget.latestChatPreview,
                bagBadgeCount: widget.bagBadgeCount,
                unreadMailCount: widget.unreadReportsCount,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorldMiniActionPill extends StatelessWidget {
  const _WorldMiniActionPill({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.pillRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: AppColors.hudPanelDark.withValues(alpha: 0.92),
            borderRadius: AppRadii.pillRadius,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.65),
              width: 1.0,
            ),
          ),
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13, color: accentColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudCircleButton extends StatelessWidget {
  const _HudCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.assetPath,
    this.fallbackAssetPath,
    this.accentColor = AppColors.goldBright,
    super.key,
  });

  final IconData icon;
  final String? assetPath;
  final String? fallbackAssetPath;
  final String tooltip;
  final VoidCallback onTap;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 34,
            height: 34,
            padding: const EdgeInsetsDirectional.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.goldBevelGradient,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.bgNightSky.withValues(alpha: 0.72),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.medallionSurfaceGradient,
                ),
                child: assetPath != null
                    ? Padding(
                        padding: const EdgeInsets.all(4.5),
                        child: Image.asset(
                          assetPath!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) =>
                                  fallbackAssetPath != null
                                      ? Image.asset(
                                          fallbackAssetPath!,
                                          fit: BoxFit.contain,
                                        )
                                      : Icon(
                                          icon,
                                          size: 16,
                                          color: accentColor,
                                        ),
                        ),
                      )
                    : Icon(icon, size: 16, color: accentColor),
              ),
          ),
        ),
      ),
    );
  }
}
