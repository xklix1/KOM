import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_biome.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/ally_resource_supply_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _RadialActionItem {
  const _RadialActionItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.buttonKey,
    this.assetPath,
    this.fallbackAssetPath,
    this.accentColor = AppColors.goldBright,
    this.enabled = true,
  });

  final Key? buttonKey;
  final String label;
  final IconData icon;
  final String? assetPath;
  final String? fallbackAssetPath;
  final Color accentColor;
  final bool enabled;
  final VoidCallback onTap;
}

/// Conquerors-style floating radial action ring anchored around the centered
/// World Map tile, with golden-rimmed circular medallions, subtle orbital ring,
/// and a bottom coordinate + bookmark star badge.
class WorldTileRadialOverlay extends ConsumerStatefulWidget {
  const WorldTileRadialOverlay({
    required this.coord,
    required this.isArabic,
    required this.onDismiss,
    required this.onOpenDetails,
    super.key,
  });

  final MapCoord coord;
  final bool isArabic;
  final VoidCallback onDismiss;
  final VoidCallback onOpenDetails;

  @override
  ConsumerState<WorldTileRadialOverlay> createState() =>
      _WorldTileRadialOverlayState();
}

class _WorldTileRadialOverlayState extends ConsumerState<WorldTileRadialOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _scaleAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutBack,
    );
    _fadeAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOut,
    );
    _animCtrl.forward();
  }

  @override
  void didUpdateWidget(covariant WorldTileRadialOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coord != widget.coord) {
      _animCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final WorldMapState mapState = ref.watch(worldMapControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final int relocateTickets =
        ref.watch(bagControllerProvider).quantityOf('city_relocate');
    final PlayerProfile? profile = ref.watch(hqControllerProvider).profile ??
        ref.watch(bootControllerProvider).playerProfile ??
        combatState.profile;
    final AllianceState allianceState = ref.watch(allianceControllerProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final WorldMapTile tile = mapState.tileAt(widget.coord.x, widget.coord.y);
    final bool isArabic = widget.isArabic;
    final bool isBookmarked =
        mapState.isBookmarked(widget.coord.x, widget.coord.y);
    final MapCoord? myHq = mapState.myHqCoord;
    final String? myAllianceTag =
        (allianceState.myAlliance?.tag.trim().isNotEmpty ?? false)
            ? allianceState.myAlliance!.tag.trim()
            : (myHq != null ? mapState.tileAt(myHq.x, myHq.y).allianceTag?.trim() : null);
    final int? distanceKm =
        myHq != null && myHq != widget.coord
            ? myHq.distanceTo(widget.coord).round()
            : null;

    final bool isMyHq = tile.tileType == WorldTileType.playerHq &&
        (tile.isOwnedBy(mapState.currentUserId) || widget.coord == myHq);
    final String? tileTag = tile.allianceTag?.trim();
    final bool matchedByTag = myAllianceTag != null &&
        myAllianceTag.isNotEmpty &&
        tileTag != null &&
        tileTag.isNotEmpty &&
        tileTag.toUpperCase() == myAllianceTag.toUpperCase();
    final bool matchedByRoster = tile.ownerUserId != null &&
        allianceState.members.any((m) => m.userId == tile.ownerUserId);
    final bool isSameAlliance = !isMyHq && (matchedByTag || matchedByRoster);

    WorldMarch? ownGatheringMarch;
    WorldMarch? ownCampingMarch;
    for (final WorldMarch m in combatState.activeMarches) {
      if (m.isGathering && m.target == widget.coord) {
        ownGatheringMarch = m;
      } else if (m.status == 'camping' && m.target == widget.coord) {
        ownCampingMarch = m;
      }
    }

    final bool isMyCamp = tile.tileType == WorldTileType.camp &&
        (tile.isOwnedBy(mapState.currentUserId) ||
            (mapState.currentUserId.isNotEmpty &&
                tile.occupyingUserId == mapState.currentUserId) ||
            ownCampingMarch != null);

    final bool isOccupiedMine = tile.tileType.isMine &&
        (tile.isOccupiedAt(nowUtc) || ownGatheringMarch != null);
    final bool isOccupiedByMe = tile.tileType.isMine &&
        (tile.isOccupiedBy(mapState.currentUserId, nowUtc) ||
            ownGatheringMarch != null);

    final bool isCapitalPlaza = tile.coord.x >= 99 &&
        tile.coord.x <= 101 &&
        tile.coord.y >= 99 &&
        tile.coord.y <= 101;

    final List<_RadialActionItem> actions = _buildActions(
      context: context,
      tile: tile,
      mapState: mapState,
      combatState: combatState,
      profile: profile,
      nowUtc: nowUtc,
      isMyHq: isMyHq,
      isSameAlliance: isSameAlliance,
      isMyCamp: isMyCamp,
      isOccupiedMine: isOccupiedMine,
      isOccupiedByMe: isOccupiedByMe,
      isCapitalPlaza: isCapitalPlaza,
      relocateTickets: relocateTickets,
      ownCampingMarch: ownCampingMarch,
      isArabic: isArabic,
    );

    final String defaultBookmarkLabel = tile.ownerName?.isNotEmpty == true
        ? tile.ownerName!
        : '${tile.tileType.label(isArabic: isArabic)} ${widget.coord.formatted}';

    final int gatheredSoFar = ownGatheringMarch != null
        ? ownGatheringMarch.estimatedGatheredAt(nowUtc)
        : 0;
    final int liveResourceRemaining =
        (tile.resourceRemaining - gatheredSoFar).clamp(0, tile.resourceCapacity);

    // Compact radial layout dimensions — fits cleanly even on 360x640 screens
    const double overlaySize = 330.0;
    const double ringRadius = 104.0;
    const double centerX = overlaySize * 0.5;
    const double centerY = overlaySize * 0.52;

    final List<double> anglesDeg = _anglesForCount(actions.length);

    return GestureDetector(
      key: const Key('world_tile_radial_backdrop'),
      behavior: HitTestBehavior.translucent,
      onTap: widget.onDismiss,
      child: Center(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            child: SizedBox(
              key: const Key('world_tile_radial_overlay'),
              width: overlaySize,
              height: overlaySize,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: <Widget>[
                  // 1. Subtle golden-obsidian orbital ring around the selected tile
                  IgnorePointer(
                    child: CustomPaint(
                      size: const Size(overlaySize, overlaySize),
                      painter: _RadialOrbitRingPainter(
                        center: const Offset(centerX, centerY),
                        radius: ringRadius,
                        accentColor: tile.tileType.accentColor,
                      ),
                    ),
                  ),

                  // 2. Circular action medallions distributed cleanly around the upper arc
                  for (int i = 0; i < actions.length; i++)
                    _buildPositionedAction(
                      center: const Offset(centerX, centerY),
                      radius: ringRadius,
                      angleDeg: anglesDeg[i],
                      action: actions[i],
                    ),

                  // 3. Bottom Conquerors-style Coordinate + Bookmark Star + Resource Pill
                  Positioned(
                    top: centerY + 56.0,
                    child: GestureDetector(
                      onTap: () {},
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (tile.tileType.isMine &&
                              tile.resourceCapacity > 0) ...<Widget>[
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xD8111622),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: tile.tileType.accentColor
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    tile.tileType.icon,
                                    size: 12,
                                    color: tile.tileType.accentColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    NumberFormatter.full(liveResourceRemaining),
                                    style: AppTypography.tabular(
                                      Theme.of(context)
                                          .textTheme
                                          .labelSmall!
                                          .copyWith(
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 5),
                          ],
                          Container(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              6,
                              3,
                              10,
                              3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xE014171F),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.goldBright.withValues(
                                  alpha: 0.65,
                                ),
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                InkWell(
                                  key: const Key('radial_bookmark_button'),
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: mapState.isMutatingBookmark
                                      ? null
                                      : () {
                                          unawaited(
                                            ref
                                                .read(
                                                  worldMapControllerProvider
                                                      .notifier,
                                                )
                                                .toggleBookmark(
                                                  x: widget.coord.x,
                                                  y: widget.coord.y,
                                                  label: defaultBookmarkLabel,
                                                  category: tile.tileType.isMine
                                                      ? 'mine'
                                                      : (tile.tileType ==
                                                              WorldTileType
                                                                  .playerHq
                                                          ? 'rival'
                                                          : 'favorite'),
                                                ),
                                          );
                                        },
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      LucideIcons.star,
                                      size: 16,
                                      color: isBookmarked
                                          ? AppColors.goldBright
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  key: const Key('radial_copy_coord_button'),
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(
                                        text:
                                            '${widget.coord.x},${widget.coord.y}',
                                      ),
                                    );
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isArabic
                                                ? 'تم نسخ الإحداثيات ${widget.coord.formatted}'
                                                : 'Copied ${widget.coord.formatted}',
                                          ),
                                        ),
                                      );
                                  },
                                  child: Text(
                                    'X: ${widget.coord.x}, Y: ${widget.coord.y}',
                                    style: AppTypography.coordinates.copyWith(
                                      fontSize: 12,
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (distanceKm != null) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.goldPrimary
                                          .withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      isArabic
                                          ? '$distanceKm كم'
                                          : '${distanceKm}km',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 10,
                                            color: AppColors.goldBright,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<double> _anglesForCount(int count) {
    return switch (count) {
      1 => const <double>[-90.0],
      2 => const <double>[-152.0, -28.0],
      3 => const <double>[-154.0, -90.0, -26.0],
      _ => const <double>[-162.0, -116.0, -64.0, -18.0],
    };
  }

  Widget _buildPositionedAction({
    required Offset center,
    required double radius,
    required double angleDeg,
    required _RadialActionItem action,
  }) {
    final double rad = angleDeg * math.pi / 180.0;
    const double slotW = 86.0;
    const double slotH = 82.0;
    final double x = center.dx + math.cos(rad) * radius - slotW * 0.5;
    final double y = center.dy + math.sin(rad) * radius - slotH * 0.5;

    return Positioned(
      left: x,
      top: y,
      width: slotW,
      height: slotH,
      child: _ConquerorsRadialMedallion(action: action),
    );
  }

  List<_RadialActionItem> _buildActions({
    required BuildContext context,
    required WorldMapTile tile,
    required WorldMapState mapState,
    required CombatState combatState,
    required PlayerProfile? profile,
    required DateTime nowUtc,
    required bool isMyHq,
    required bool isSameAlliance,
    required bool isMyCamp,
    required bool isOccupiedMine,
    required bool isOccupiedByMe,
    required bool isCapitalPlaza,
    required int relocateTickets,
    required WorldMarch? ownCampingMarch,
    required bool isArabic,
  }) {
    final _RadialActionItem detailsAction = _RadialActionItem(
      buttonKey: const Key('tile_radial_details'),
      label: tile.tileType.isMine
          ? (isArabic ? 'الشرح' : 'Info')
          : (isArabic ? 'تفاصيل' : 'Details'),
      icon: tile.tileType.isMine ? LucideIcons.info : LucideIcons.idCard,
      assetPath: GameAssets.btnDetails,
      fallbackAssetPath: GameAssets.hudDockGoals,
      onTap: () {
        widget.onDismiss();
        widget.onOpenDetails();
      },
    );

    if (isMyHq) {
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_radial_enter_city'),
          label: isArabic ? 'دخول المدينة' : 'Enter City',
          icon: LucideIcons.building2,
          assetPath: GameAssets.btnEnterCity,
          fallbackAssetPath: GameAssets.buildingParentHq,
          accentColor: AppColors.neonTechAccent,
          onTap: () {
            widget.onDismiss();
            context.go('/home');
          },
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_radial_shield'),
          label: isArabic ? 'درع السلام' : 'Peace Shield',
          icon: LucideIcons.shieldCheck,
          assetPath: GameAssets.btnPeaceShield,
          fallbackAssetPath: GameAssets.defensePeaceShield,
          accentColor: AppColors.statusInfo,
          onTap: () {
            widget.onDismiss();
            context.push('/combat?tab=defense');
          },
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_radial_boosts'),
          label: isArabic ? 'تعزيزات القلعة' : 'City Boosts',
          icon: LucideIcons.sparkles,
          assetPath: GameAssets.btnCityBoosts,
          fallbackAssetPath: GameAssets.hudDockBag,
          accentColor: AppColors.goldBright,
          onTap: () {
            widget.onDismiss();
            context.push('/castle-buffs');
          },
        ),
        detailsAction,
      ];
    }

    if (tile.tileType == WorldTileType.playerHq && isSameAlliance) {
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_radial_ally_support'),
          label: isArabic ? 'دعم الحليف' : 'Reinforce',
          icon: LucideIcons.shieldPlus,
          assetPath: GameAssets.btnReinforce,
          fallbackAssetPath: GameAssets.hudDockAlliance,
          accentColor: AppColors.statusSuccess,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.reinforce,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_radial_ally_supply'),
          label: isArabic ? 'إمداد موارد' : 'Send Resources',
          icon: LucideIcons.truck,
          assetPath: 'assets/images/bag/crate_cash_100k.png',
          fallbackAssetPath: GameAssets.hudCash,
          accentColor: AppColors.goldBright,
          onTap: () {
            final BuildContext hostContext = Navigator.of(context).context;
            widget.onDismiss();
            unawaited(
              AllyResourceSupplyDialog.show(
                hostContext,
                targetCoord: tile.coord,
                targetName: tile.ownerName?.isNotEmpty == true
                    ? tile.ownerName!
                    : (isArabic ? 'حليف' : 'Ally'),
                isArabic: isArabic,
              ),
            );
          },
        ),
        detailsAction,
      ];
    }

    if (tile.tileType == WorldTileType.playerHq) {
      final bool shielded = tile.isProtectedAt(nowUtc);
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_action_attack'),
          label: isArabic ? 'هجوم' : 'Attack',
          icon: LucideIcons.swords,
          assetPath: GameAssets.btnAttack,
          fallbackAssetPath: GameAssets.gearWarWeapon,
          accentColor: AppColors.statusDanger,
          enabled: !shielded,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.attack,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_rally'),
          label: isArabic ? 'هجوم الحشد' : 'Rally',
          icon: LucideIcons.users,
          assetPath: GameAssets.btnRally,
          fallbackAssetPath: GameAssets.gearWarBanner,
          accentColor: const Color(0xFFFF8C42),
          enabled: !shielded,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.rally,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_spy'),
          label: isArabic ? 'تجسس' : 'Spy',
          icon: LucideIcons.telescope,
          assetPath: GameAssets.btnSpy,
          fallbackAssetPath: GameAssets.hudMapRadar,
          accentColor: AppColors.neonTechAccent,
          enabled: !shielded,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.spy,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        detailsAction,
      ];
    }

    if (tile.tileType.isMine) {
      if (isOccupiedByMe && tile.occupyingMarchId != null) {
        return <_RadialActionItem>[
          _RadialActionItem(
            buttonKey: const Key('tile_action_recall'),
            label: isArabic ? 'سحب المسيرة' : 'Recall',
            icon: LucideIcons.undo2,
            assetPath: GameAssets.btnRecall,
            fallbackAssetPath: GameAssets.btnSpeedupItems,
            accentColor: AppColors.goldBright,
            enabled: !combatState.isMutating,
            onTap: () async {
              final String marchId = tile.occupyingMarchId!;
              widget.onDismiss();
              await ref
                  .read(combatControllerProvider.notifier)
                  .recallMarch(marchId);
            },
          ),
          detailsAction,
        ];
      }
      if (isOccupiedMine && !isOccupiedByMe) {
        return <_RadialActionItem>[
          _RadialActionItem(
            buttonKey: const Key('tile_action_raid_node'),
            label: isArabic ? 'هجوم' : 'Raid',
            icon: LucideIcons.swords,
            assetPath: GameAssets.btnAttack,
            fallbackAssetPath: GameAssets.gearWarWeapon,
            accentColor: AppColors.statusDanger,
            onTap: () => _launchMarch(
              context,
              marchType: MarchType.attack,
              tile: tile,
              isArabic: isArabic,
            ),
          ),
          _RadialActionItem(
            buttonKey: const Key('tile_action_spy'),
            label: isArabic ? 'تجسس' : 'Scout',
            icon: LucideIcons.telescope,
            assetPath: GameAssets.btnSpy,
            fallbackAssetPath: GameAssets.hudMapRadar,
            accentColor: AppColors.neonTechAccent,
            onTap: () => _launchMarch(
              context,
              marchType: MarchType.spy,
              tile: tile,
              isArabic: isArabic,
            ),
          ),
          detailsAction,
        ];
      }
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_action_gather'),
          label: isArabic ? 'الجمع' : 'Gather',
          icon: LucideIcons.pickaxe,
          assetPath: GameAssets.btnGather,
          fallbackAssetPath: GameAssets.marchConvoy3d,
          accentColor: AppColors.statusSuccess,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.gather,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        detailsAction,
      ];
    }

    if (tile.tileType == WorldTileType.rebelCamp) {
      final int maxUnlocked = profile?.maxUnlockedRebelLevel ?? 1;
      final int effStamina = profile?.effectiveStaminaAt(nowUtc) ?? 120;
      final bool canAttack = tile.level <= maxUnlocked &&
          effStamina >= RebelCampCatalog.staminaCostPerAttack;
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_action_attack_rebel'),
          label: isArabic ? 'هجوم' : 'Attack',
          icon: LucideIcons.swords,
          assetPath: GameAssets.btnAttack,
          fallbackAssetPath: GameAssets.gearWarWeapon,
          accentColor: AppColors.statusDanger,
          enabled: canAttack,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.attack,
            tile: tile,
            isArabic: isArabic,
            isRebelCamp: true,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_rally'),
          label: isArabic ? 'حشد' : 'Rally',
          icon: LucideIcons.users,
          assetPath: GameAssets.btnRally,
          fallbackAssetPath: GameAssets.gearWarBanner,
          accentColor: const Color(0xFFFF8C42),
          enabled: canAttack,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.rally,
            tile: tile,
            isArabic: isArabic,
            isRebelCamp: true,
          ),
        ),
        detailsAction,
      ];
    }

    if (tile.tileType == WorldTileType.camp) {
      if (isMyCamp) {
        final String? marchId = ownCampingMarch?.id ?? tile.occupyingMarchId;
        return <_RadialActionItem>[
          _RadialActionItem(
            buttonKey: const Key('tile_action_recall_camp'),
            label: isArabic ? 'سحب المعسكر' : 'Recall Camp',
            icon: LucideIcons.undo2,
            assetPath: GameAssets.btnRecall,
            fallbackAssetPath: GameAssets.btnSpeedupItems,
            accentColor: AppColors.goldBright,
            enabled: !combatState.isMutating && marchId != null,
            onTap: () async {
              if (marchId == null) {
                return;
              }
              widget.onDismiss();
              final bool ok = await ref
                  .read(combatControllerProvider.notifier)
                  .recallMarch(marchId);
              if (ok) {
                await ref
                    .read(worldMapControllerProvider.notifier)
                    .loadViewportAround(widget.coord, force: true);
              }
            },
          ),
          detailsAction,
        ];
      }
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_action_attack'),
          label: isArabic ? 'هجوم' : 'Attack',
          icon: LucideIcons.swords,
          assetPath: GameAssets.btnAttack,
          fallbackAssetPath: GameAssets.gearWarWeapon,
          accentColor: AppColors.statusDanger,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.attack,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_spy'),
          label: isArabic ? 'تجسس' : 'Scout',
          icon: LucideIcons.telescope,
          assetPath: GameAssets.btnSpy,
          fallbackAssetPath: GameAssets.hudMapRadar,
          accentColor: AppColors.neonTechAccent,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.spy,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        detailsAction,
      ];
    }

    if (tile.tileType == WorldTileType.regionalCity ||
        tile.tileType == WorldTileType.pveFirm ||
        tile.tileType == WorldTileType.allianceBase) {
      return <_RadialActionItem>[
        _RadialActionItem(
          buttonKey: const Key('tile_action_attack'),
          label: isArabic ? 'هجوم' : 'Attack',
          icon: LucideIcons.swords,
          assetPath: GameAssets.btnAttack,
          fallbackAssetPath: GameAssets.gearWarWeapon,
          accentColor: AppColors.statusDanger,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.attack,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_rally'),
          label: isArabic ? 'حشد' : 'Rally',
          icon: LucideIcons.users,
          assetPath: GameAssets.btnRally,
          fallbackAssetPath: GameAssets.gearWarBanner,
          accentColor: const Color(0xFFFF8C42),
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.rally,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        _RadialActionItem(
          buttonKey: const Key('tile_action_spy'),
          label: isArabic ? 'تجسس' : 'Spy',
          icon: LucideIcons.telescope,
          assetPath: GameAssets.btnSpy,
          fallbackAssetPath: GameAssets.hudMapRadar,
          accentColor: AppColors.neonTechAccent,
          onTap: () => _launchMarch(
            context,
            marchType: MarchType.spy,
            tile: tile,
            isArabic: isArabic,
          ),
        ),
        detailsAction,
      ];
    }

    // Empty tile — block city relocation on Capital Plaza or Water Lakes
    if (isCapitalPlaza || WorldMapGeography.isWaterTile(tile.x, tile.y)) {
      return <_RadialActionItem>[detailsAction];
    }

    return <_RadialActionItem>[
      _RadialActionItem(
        buttonKey: const Key('tile_action_relocate_city'),
        label: isArabic ? 'نقل المدينة' : 'Relocate',
        icon: LucideIcons.mapPin,
        assetPath: GameAssets.btnRelocate,
        fallbackAssetPath: 'assets/images/bag/city_relocate.png',
        accentColor: AppColors.goldBright,
        enabled: !mapState.isLoadingViewport,
        onTap: () => _handleRelocate(
          context,
          tile: tile,
          tickets: relocateTickets,
          bullionBalance: profile?.bullion ?? 0,
          hasActiveMarches: combatState.activeMarches.isNotEmpty,
          isArabic: isArabic,
        ),
      ),
      _RadialActionItem(
        buttonKey: const Key('tile_action_camp'),
        label: isArabic ? 'معسكر' : 'Camp',
        icon: LucideIcons.tent,
        assetPath: GameAssets.btnCamp,
        fallbackAssetPath: GameAssets.mapCampTent,
        accentColor: const Color(0xFF10B981),
        onTap: () => _launchMarch(
          context,
          marchType: MarchType.camp,
          tile: tile,
          isArabic: isArabic,
        ),
      ),
      detailsAction,
    ];
  }

  Future<void> _launchMarch(
    BuildContext context, {
    required MarchType marchType,
    required WorldMapTile tile,
    required bool isArabic,
    bool isRebelCamp = false,
  }) async {
    final BuildContext hostContext = Navigator.of(context).context;
    widget.onDismiss();
    int chosenPrepMinutes = 5;
    if (marchType == MarchType.rally) {
      final int? prepMins = await showDialog<int>(
        context: hostContext,
        builder: (BuildContext ctx) {
          return AlertDialog(
            backgroundColor: const Color(0xFF151C2A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.goldBright, width: 1.4),
            ),
            title: Text(
              isArabic ? 'اختر مدة تحضير الحشد' : 'Select Rally Prep Time',
              style: const TextStyle(
                color: AppColors.goldBright,
                fontWeight: FontWeight.w900,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <int>[5, 10, 15, 20].map((int mins) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: Key('rally_prep_option_${mins}m'),
                      onPressed: () => Navigator.of(ctx).pop(mins),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF222E44),
                        foregroundColor: AppColors.goldBright,
                        side: const BorderSide(
                          color: AppColors.borderGoldDark,
                        ),
                      ),
                      child: Text(
                        isArabic ? '$mins دقائق' : '$mins Minutes',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        },
      );
      if (prepMins == null || !hostContext.mounted) {
        return;
      }
      chosenPrepMinutes = prepMins;
    }
    if (!hostContext.mounted) {
      return;
    }
    final String label = tile.ownerName?.isNotEmpty == true
        ? '${tile.ownerName!} ${tile.coord.formatted}'
        : '${tile.tileType.label(isArabic: isArabic)} ${tile.coord.formatted}';
    await MarchDispatchSheet.show(
      hostContext,
      marchType: marchType,
      targetCoord: tile.coord,
      targetLabel: label,
      isRebelCamp: isRebelCamp,
      tileLevel: tile.level,
      targetResourceRemaining: tile.resourceRemaining,
      initialRallyPrepMinutes: chosenPrepMinutes,
    );
  }

  Future<void> _handleRelocate(
    BuildContext context, {
    required WorldMapTile tile,
    required int tickets,
    required int bullionBalance,
    required bool hasActiveMarches,
    required bool isArabic,
  }) async {
    if (hasActiveMarches) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'لا يمكنك نقل المدينة أثناء وجود حملات نشطة في الطريق.'
                  : 'Recall all active marches before relocating your city.',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      return;
    }

    final bool hasTicket = tickets > 0;
    if (!hasTicket && bullionBalance < 150) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'تحتاج بطاقة نقل مدينة أو 150 سبيكة ذهبية (رصيدك: $bullionBalance).'
                  : 'Requires a City Relocator ticket or 150 Bullion (Balance: $bullionBalance).',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.hudPanelElevated,
        title: Text(
          isArabic ? 'تأكيد نقل المدينة' : 'Confirm City Relocation',
        ),
        content: Text(
          hasTicket
              ? (isArabic
                  ? 'سيتم نقل مدينتك إلى ${tile.coord.formatted} باستخدام 1 بطاقة نقل مدينة.'
                  : 'Relocate your City HQ to ${tile.coord.formatted} using 1 City Relocator ticket.')
              : (isArabic
                  ? 'سيتم نقل مدينتك إلى ${tile.coord.formatted} مقابل 150 سبيكة ذهبية.'
                  : 'Relocate your City HQ to ${tile.coord.formatted} for 150 Bullion.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_relocate_city_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isArabic ? 'نقل الآن' : 'Relocate Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    final BagController bagCtrl = ref.read(bagControllerProvider.notifier);
    final HqController hqCtrl = ref.read(hqControllerProvider.notifier);
    widget.onDismiss();
    final bool ok = await ref
        .read(worldMapControllerProvider.notifier)
        .relocateCity(
          targetX: tile.x,
          targetY: tile.y,
          maxBullionCost: hasTicket ? 0 : 150,
        );
    if (ok) {
      unawaited(hqCtrl.refreshCity());
      unawaited(bagCtrl.refreshBag());
    }
  }
}

class _ConquerorsRadialMedallion extends StatelessWidget {
  const _ConquerorsRadialMedallion({required this.action});

  final _RadialActionItem action;

  @override
  Widget build(BuildContext context) {
    final bool enabled = action.enabled;
    final Color ringColor = enabled
        ? action.accentColor.withValues(alpha: 0.90)
        : AppColors.textSecondary.withValues(alpha: 0.45);
    final Color iconColor = enabled
        ? const Color(0xFFFDE68A)
        : AppColors.textSecondary.withValues(alpha: 0.50);

    return Opacity(
      opacity: enabled ? 1.0 : 0.56,
      child: GestureDetector(
        key: action.buttonKey,
        onTap: enabled ? action.onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  center: Alignment(-0.2, -0.3),
                  colors: <Color>[
                    Color(0xFF4B3D26),
                    Color(0xFF282117),
                    Color(0xFF17130D),
                  ],
                ),
                border: Border.all(color: ringColor, width: 1.8),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.62),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: action.assetPath != null
                  ? Padding(
                      padding: const EdgeInsets.all(9),
                      child: Image.asset(
                        action.assetPath!,
                        fit: BoxFit.contain,
                        errorBuilder: (
                          BuildContext _,
                          Object _,
                          StackTrace? _,
                        ) =>
                            action.fallbackAssetPath != null
                                ? Image.asset(
                                    action.fallbackAssetPath!,
                                    fit: BoxFit.contain,
                                  )
                                : Icon(
                                    action.icon,
                                    size: 24,
                                    color: iconColor,
                                  ),
                      ),
                    )
                  : Icon(
                      action.icon,
                      size: 24,
                      color: iconColor,
                    ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xCC11141C),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: ringColor.withValues(alpha: 0.35),
                  width: 0.7,
                ),
              ),
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RadialOrbitRingPainter extends CustomPainter {
  const _RadialOrbitRingPainter({
    required this.center,
    required this.radius,
    required this.accentColor,
  });

  final Offset center;
  final double radius;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle dark halo behind orbital ring for readability on bright grass
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF0A0D12).withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );

    // Crisp translucent orbital circle connecting the medallions
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.goldBright.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Soft subtle inner selection glow under the centered tile
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(0, 6),
        width: 118,
        height: 62,
      ),
      Paint()
        ..color = accentColor.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0),
    );
  }

  @override
  bool shouldRepaint(covariant _RadialOrbitRingPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
