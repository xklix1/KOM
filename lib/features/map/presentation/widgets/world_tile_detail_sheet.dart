import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/features/alliance/application/alliance_war_controller.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/map/presentation/widgets/ally_resource_supply_dialog.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/capital_palace_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorldTileDetailSheet extends ConsumerStatefulWidget {
  const WorldTileDetailSheet({
    required this.coord,
    super.key,
  });

  final MapCoord coord;

  static Future<void> show(
    BuildContext context, {
    required MapCoord coord,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => WorldTileDetailSheet(coord: coord),
    );
  }

  @override
  ConsumerState<WorldTileDetailSheet> createState() =>
      _WorldTileDetailSheetState();
}

class _WorldTileDetailSheetState extends ConsumerState<WorldTileDetailSheet> {
  Timer? _ticker;
  bool _wasGatherActive = false;
  bool _wasShieldActive = false;
  bool _isSyncingExpired = false;
  DateTime? _lastZeroSyncTriggerUtc;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), _onTick);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }

  WorldMarch? _findOwnGatheringMarch(CombatState combatState) {
    for (final WorldMarch m in combatState.activeMarches) {
      if (m.isGathering && m.target == widget.coord) {
        return m;
      }
    }
    return null;
  }

  Future<void> _syncExpiredTileState(DateTime nowUtc) async {
    if (_isSyncingExpired) {
      return;
    }
    if (_lastZeroSyncTriggerUtc != null &&
        nowUtc.difference(_lastZeroSyncTriggerUtc!).inSeconds < 3) {
      return;
    }
    _isSyncingExpired = true;
    _lastZeroSyncTriggerUtc = nowUtc;
    try {
      final CombatController combatNotifier =
          ref.read(combatControllerProvider.notifier);
      await combatNotifier.syncCompletedTimersIfDue();
      await combatNotifier.resolveDueMarchesSilently();
      await ref
          .read(worldMapControllerProvider.notifier)
          .loadViewportAround(widget.coord, force: true);
    } finally {
      _isSyncingExpired = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _onTick(Timer _) {
    if (!mounted) {
      return;
    }
    final WorldMapState mapState = ref.read(worldMapControllerProvider);
    final CombatState combatState = ref.read(combatControllerProvider);
    final WorldMapTile tile = mapState.tileAt(widget.coord.x, widget.coord.y);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final WorldMarch? ownMarch = _findOwnGatheringMarch(combatState);

    final DateTime? gatherEnd =
        ownMarch?.gatheringEndsAtUtc ?? tile.occupyingEndsAtUtc;
    final bool gatherActiveNow =
        gatherEnd != null && gatherEnd.toUtc().isAfter(nowUtc.toUtc());
    final bool gatherJustExpired = (_wasGatherActive && !gatherActiveNow) ||
        (tile.occupyingUserId != null &&
            gatherEnd != null &&
            !gatherEnd.toUtc().isAfter(nowUtc.toUtc()));

    final DateTime? shieldEnd = tile.shieldEndsAtUtc;
    final bool shieldActiveNow =
        shieldEnd != null && shieldEnd.toUtc().isAfter(nowUtc.toUtc());
    final bool shieldJustExpired = _wasShieldActive && !shieldActiveNow;

    _wasGatherActive = gatherActiveNow;
    _wasShieldActive = shieldActiveNow;

    if (gatherJustExpired || shieldJustExpired) {
      unawaited(_syncExpiredTileState(nowUtc));
    }

    if (gatherActiveNow ||
        shieldActiveNow ||
        ownMarch != null ||
        gatherJustExpired ||
        shieldJustExpired) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final WorldMapState mapState = ref.watch(worldMapControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final int relocateTickets =
        ref.watch(bagControllerProvider).quantityOf('city_relocate');
    ref.watch(serverTimeProvider);
    final PlayerProfile? profile = ref.watch(hqControllerProvider).profile ??
        ref.watch(bootControllerProvider).playerProfile ??
        combatState.profile;
    final WorldMapTile tile = mapState.tileAt(widget.coord.x, widget.coord.y);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final WorldMarch? ownGatheringMarch = _findOwnGatheringMarch(combatState);
    WorldMarch? ownCampingMarch;
    if (tile.tileType == WorldTileType.camp) {
      for (final WorldMarch m in combatState.activeMarches) {
        if (m.status == 'camping' && m.target == widget.coord) {
          ownCampingMarch = m;
          break;
        }
      }
    }
    final bool isCapitalPlaza = tile.coord.x >= 99 &&
        tile.coord.x <= 101 &&
        tile.coord.y >= 99 &&
        tile.coord.y <= 101;
    final bool isMyCamp = tile.tileType == WorldTileType.camp &&
        (tile.isOwnedBy(mapState.currentUserId) ||
            (mapState.currentUserId.isNotEmpty &&
                tile.occupyingUserId == mapState.currentUserId) ||
            ownCampingMarch != null);
    final int gatheredSoFar =
        ownGatheringMarch != null ? ownGatheringMarch.estimatedGatheredAt(nowUtc) : 0;
    final int liveResourceRemaining =
        (tile.resourceRemaining - gatheredSoFar).clamp(0, tile.resourceCapacity);
    final double liveResourceFillRatio = tile.resourceCapacity > 0
        ? (liveResourceRemaining / tile.resourceCapacity).clamp(0.0, 1.0)
        : 0.0;

    final MapCoord? myHq = mapState.myHqCoord;
    final double? distance = myHq?.distanceTo(widget.coord);
    final bool isBookmarked = mapState.isBookmarked(widget.coord.x, widget.coord.y);
    final bool isMyHq =
        tile.tileType == WorldTileType.playerHq &&
        (tile.isOwnedBy(mapState.currentUserId) || widget.coord == myHq);
    final DateTime? effectiveGatherEndsAt =
        ownGatheringMarch?.gatheringEndsAtUtc ?? tile.occupyingEndsAtUtc;
    final bool isOccupiedMine = tile.tileType.isMine &&
        (tile.isOccupiedAt(nowUtc) ||
            (ownGatheringMarch != null &&
                effectiveGatherEndsAt != null &&
                effectiveGatherEndsAt.toUtc().isAfter(nowUtc.toUtc())));
    final bool isOccupiedByMe = tile.tileType.isMine &&
        (tile.isOccupiedBy(mapState.currentUserId, nowUtc) ||
            ownGatheringMarch != null);
    final Duration rawGatherDiff = effectiveGatherEndsAt != null
        ? effectiveGatherEndsAt.toUtc().difference(nowUtc.toUtc())
        : Duration.zero;
    final Duration gatherRemaining =
        rawGatherDiff.isNegative ? Duration.zero : rawGatherDiff;
    _wasGatherActive = gatherRemaining > Duration.zero;
    _wasShieldActive = tile.isProtectedAt(nowUtc);
    final Color accent = tile.tileType.accentColor;

    final String defaultBookmarkLabel = tile.ownerName?.isNotEmpty == true
        ? tile.ownerName!
        : '${tile.tileType.label(isArabic: isArabic)} ${widget.coord.formatted}';

    return KomResponsiveSheetContainer(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.all(
            KomResponsive.isCompact(context) ? AppSpacing.xs : AppSpacing.md,
          ),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.16),
                    border: Border.all(color: accent),
                  ),
                  child: tile.tileType.assetPath != null
                      ? ClipOval(
                          child: Image.asset(
                            tile.tileType.assetPath!,
                            width: 34,
                            height: 34,
                            fit: BoxFit.contain,
                            errorBuilder: (
                              BuildContext context,
                              Object error,
                              StackTrace? stackTrace,
                            ) =>
                                Icon(tile.tileType.icon, size: 22, color: accent),
                          ),
                        )
                      : Icon(tile.tileType.icon, size: 22, color: accent),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tile.tileType == WorldTileType.globalExchange
                            ? tile.tileType.label(isArabic: isArabic)
                            : (tile.ownerName ??
                                tile.tileType.label(isArabic: isArabic)),
                        style: textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              tile.tileType.label(isArabic: isArabic),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(color: accent),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            widget.coord.formatted,
                            style: AppTypography.coordinates,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('map_copy_coord_button'),
                  tooltip: isArabic ? 'نسخ الإحداثيات' : 'Copy Coordinates',
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: '${widget.coord.x},${widget.coord.y}'),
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
                  icon: const Icon(LucideIcons.copy, size: 18),
                ),
                IconButton(
                  key: const Key('map_toggle_bookmark_button'),
                  tooltip: isBookmarked
                      ? (isArabic ? 'إزالة من المفضلة' : 'Remove Bookmark')
                      : (isArabic ? 'حفظ في المفضلة' : 'Save Bookmark'),
                  onPressed: mapState.isMutatingBookmark
                      ? null
                      : () {
                          ref
                              .read(worldMapControllerProvider.notifier)
                              .toggleBookmark(
                                x: widget.coord.x,
                                y: widget.coord.y,
                                label: defaultBookmarkLabel,
                                category: tile.tileType.isMine
                                    ? 'mine'
                                    : (tile.tileType == WorldTileType.playerHq
                                        ? 'rival'
                                        : 'favorite'),
                              );
                        },
                  icon: Icon(
                    LucideIcons.bookmark,
                    size: 19,
                    color: isBookmarked
                        ? AppColors.goldBright
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            KomPanelCard(
              elevated: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      _MetaChip(
                        label: isArabic ? 'المستوى' : 'Level',
                        value: tile.tileType == WorldTileType.empty
                            ? '-'
                            : 'Lv.${tile.level}',
                      ),
                      if (distance != null)
                        _MetaChip(
                          label: isArabic ? 'المسافة' : 'Distance',
                          value: isArabic
                              ? '${distance.toStringAsFixed(1)} قطاع'
                              : '${distance.toStringAsFixed(1)} sectors',
                        ),
                      if (tile.ownerPower > 0)
                        _MetaChip(
                          label: isArabic ? 'القوة' : 'Power',
                          value: NumberFormatter.compact(tile.ownerPower),
                        ),
                    ],
                  ),
                  if (tile.tileType == WorldTileType.globalExchange) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isArabic
                          ? 'اللقب السيادي للمسيطر: ${tile.occupantTitle ?? 'ملك المال'}'
                          : 'Controller Sovereign Title: ${tile.occupantTitle ?? 'King of Money'}',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? 'يمكنك إرسال استطلاع أو هجوم مباشر أو حشد للاستحواذ على العاصمة الملكية.'
                          : 'Dispatch recon, a direct attack, or an alliance rally to contest the Royal Capital.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (tile.tileType == WorldTileType.regionalCity) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isArabic
                          ? 'ميزة السيطرة للتحالف: ${_regionalCityBuffLabel(tile.coord, isArabic: true)}'
                          : 'Alliance Territory Buff: ${_regionalCityBuffLabel(tile.coord, isArabic: false)}',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isArabic
                          ? 'مدينة إقليمية استراتيجية — يمكن للتحالفات الهجوم أو الحشد للسيطرة عليها والاستفادة من امتيازاتها.'
                          : 'Strategic Regional City — alliances can attack or rally to capture and hold its territory buff.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (tile.tileType == WorldTileType.playerHq) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    if (tile.ownerAccountCode != null)
                      Text(
                        isArabic
                            ? 'رقم الحساب: ${tile.ownerAccountCode}'
                            : 'Account Code: ${tile.ownerAccountCode}',
                        style: AppTypography.coordinates,
                      ),
                    if (tile.isProtectedAt(nowUtc) &&
                        tile.shieldEndsAtUtc != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.shield,
                            size: 15,
                            color: AppColors.statusInfo,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isArabic
                                ? 'درع الحماية: ${formatCountdown(tile.shieldEndsAtUtc!.toUtc().difference(nowUtc.toUtc()).isNegative ? Duration.zero : tile.shieldEndsAtUtc!.toUtc().difference(nowUtc.toUtc()), isArabic: true)}'
                                : 'Peace Shield: ${formatCountdown(tile.shieldEndsAtUtc!.toUtc().difference(nowUtc.toUtc()).isNegative ? Duration.zero : tile.shieldEndsAtUtc!.toUtc().difference(nowUtc.toUtc()), isArabic: false)}',
                            key: const Key('tile_shield_countdown'),
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: AppColors.statusInfo,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                  if (tile.tileType.isMine) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Builder(
                      builder: (BuildContext context) {
                        final GameResourceType yieldType =
                            ResourceEconomyCatalog.tileGatherResource(
                          tile.tileType,
                        );
                        return Padding(
                          padding:
                              const EdgeInsetsDirectional.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  yieldType.accentColor.withValues(alpha: 0.14),
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: yieldType.accentColor
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  yieldType.icon,
                                  size: 14,
                                  color: yieldType.accentColor,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isArabic
                                        ? 'المورد المستخرج: ${yieldType.label(isArabic: true)}'
                                        : 'Yields: ${yieldType.label(isArabic: false)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: yieldType.accentColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            tile.tileType.resourceLabel(isArabic: isArabic),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${NumberFormatter.full(liveResourceRemaining)} / ${NumberFormatter.full(tile.resourceCapacity)}',
                            key: const Key('tile_resource_remaining_text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: AppRadii.pillRadius,
                      child: LinearProgressIndicator(
                        value: liveResourceFillRatio,
                        minHeight: 6,
                        backgroundColor: AppColors.bgNightSky,
                        color: accent,
                      ),
                    ),
                    if (ownGatheringMarch != null &&
                        ownGatheringMarch.targetResourceCap > 0) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        isArabic
                            ? 'المجموع حالياً: ~${NumberFormatter.full(gatheredSoFar)} / ${NumberFormatter.full(ownGatheringMarch.targetResourceCap)}'
                            : 'Extracted so far: ~${NumberFormatter.full(gatheredSoFar)} / ${NumberFormatter.full(ownGatheringMarch.targetResourceCap)}',
                        key: const Key('tile_live_gathered_estimate'),
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.statusSuccess,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    if (isOccupiedMine) ...<Widget>[
                      Container(
                        padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: (isOccupiedByMe
                                  ? AppColors.statusSuccess
                                  : AppColors.statusWarning)
                              .withValues(alpha: 0.14),
                          borderRadius: AppRadii.chipRadius,
                          border: Border.all(
                            color: isOccupiedByMe
                                ? AppColors.statusSuccess
                                : AppColors.statusWarning,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              LucideIcons.pickaxe,
                              size: 14,
                              color: isOccupiedByMe
                                  ? AppColors.statusSuccess
                                  : AppColors.statusWarning,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${isArabic ? 'يقوم بالجمع:' : 'Gatherer:'} ${tile.occupyingAllianceTag != null ? '[${tile.occupyingAllianceTag}] ' : ''}${tile.occupyingOwnerName ?? ownGatheringMarch?.ownerName ?? 'Commander'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (effectiveGatherEndsAt != null)
                              Text(
                                formatCountdown(
                                  gatherRemaining,
                                  isArabic: isArabic,
                                ),
                                key: const Key('tile_gather_countdown'),
                                style: AppTypography.tabular(
                                  textTheme.labelSmall!.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      isOccupiedMine
                          ? (isOccupiedByMe
                              ? (isArabic
                                  ? 'قواتك تستخرج الموارد حالياً — يمكنك سحب المسيرة في أي وقت والاحتفاظ بالجزء المجموع.'
                                  : 'Your convoy is actively gathering — recall anytime to keep collected resources.')
                              : (isArabic
                                  ? 'النقطة مشغولة بقائد منافس — يمكنك شن غارة PvP لطرده ونهب حمولته (يفعل إزالة الدرع).'
                                  : 'Occupied by a rival commander — launch a PvP raid to seize the node.'))
                          : (isArabic
                              ? 'الجمع يتم زمنياً وتتأثر سرعته بأبحاث الدعم. أرسل فرق الشحن والألوية المرافقة.'
                              : 'Timed extraction scales with Support gathering research. Send Cargo Teams and escorts.'),
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (tile.tileType == WorldTileType.rebelCamp) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Builder(
                      builder: (BuildContext context) {
                        final int maxUnlocked =
                            profile?.maxUnlockedRebelLevel ?? 1;
                        final int effStamina =
                            profile?.effectiveStaminaAt(nowUtc) ?? 120;
                        final bool unlocked = tile.level <= maxUnlocked;
                        final List<String> drops =
                            RebelCampCatalog.expectedDropLabels(
                          tile.level,
                          isArabic: isArabic,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: <Widget>[
                                _MetaChip(
                                  label: isArabic
                                      ? 'تكلفة الطاقة'
                                      : 'Stamina Cost',
                                  value:
                                      '${RebelCampCatalog.staminaCostPerAttack} ($effStamina/${profile?.staminaMax ?? 120})',
                                ),
                                _MetaChip(
                                  label: isArabic ? 'قوة المعسكر' : 'Camp Power',
                                  value: NumberFormatter.compact(
                                    RebelCampCatalog.estimatedPower(tile.level),
                                  ),
                                ),
                                _MetaChip(
                                  label: isArabic ? 'خبرة القائد' : 'Cmd XP',
                                  value:
                                      '+${RebelCampCatalog.expectedCommanderXp(tile.level)}',
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsetsDirectional.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.bgNightSky,
                                borderRadius: AppRadii.chipRadius,
                                border: Border.all(
                                  color: AppColors.borderGoldDark
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    isArabic
                                        ? 'الغنائم والمكافآت المتوقعة (حتى ${NumberFormatter.compact(RebelCampCatalog.expectedResourceTotal(tile.level))} موارد + حقيبة):'
                                        : 'Expected Rewards (up to ${NumberFormatter.compact(RebelCampCatalog.expectedResourceTotal(tile.level))} res + Bag):',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: drops
                                        .map(
                                          (String d) => Container(
                                            padding: const EdgeInsetsDirectional
                                                .symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.hudPanelDark,
                                              borderRadius:
                                                  AppRadii.chipRadius,
                                              border: Border.all(
                                                color: AppColors.goldPrimary
                                                    .withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: Text(
                                              d,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(fontSize: 10),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          isArabic
                                              ? 'مواد العتاد (حشود المتمردين):'
                                              : 'Gear Material Drops:',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: AppColors.neonTechAccent,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isArabic
                                            ? 'الغنائم: 5/5'
                                            : 'Loots: 5/5',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppColors.goldBright,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: const <({String key, String label})>[
                                      (key: 'gear_mat_titanium', label: 'تيتانيوم'),
                                      (key: 'gear_mat_blueprint', label: 'مخططات'),
                                      (key: 'gear_mat_microchip', label: 'شرائح'),
                                      (key: 'gear_mat_power_core', label: 'نواة طاقة'),
                                    ]
                                        .map(
                                          (({String key, String label}) m) =>
                                              Expanded(
                                            child: Container(
                                              margin: const EdgeInsetsDirectional
                                                  .only(end: 4),
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF1A2230),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                  color: AppColors.borderGoldDark,
                                                ),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: <Widget>[
                                                  SizedBox(
                                                    width: 28,
                                                    height: 28,
                                                    child: Image.asset(
                                                      'assets/images/bag/${m.key}.png',
                                                      fit: BoxFit.contain,
                                                      errorBuilder: (
                                                        BuildContext _,
                                                        Object _,
                                                        StackTrace? _,
                                                      ) =>
                                                          const Icon(
                                                        LucideIcons.wrench,
                                                        size: 18,
                                                        color: AppColors
                                                            .goldBright,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    m.label,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 9,
                                                      color: Color(0xFFE8DCC4),
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ),
                            ),
                            if (!unlocked) ...<Widget>[
                              const SizedBox(height: 6),
                              Text(
                                isArabic
                                    ? 'مقفل: اهزم المتمردين المستوى ${maxUnlocked - 1} (أقصى متاح Lv.$maxUnlocked) أولاً.'
                                    : 'Locked: Defeat Lv.${maxUnlocked - 1} Rebels first (max unlocked Lv.$maxUnlocked).',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.statusDanger,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                  if (tile.tileType == WorldTileType.pveFirm) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isArabic
                          ? 'مقر منافس للاستحواذ الميداني — أرسل استطلاعاً أو هجوماً أو حشداً.'
                          : 'Neutral rival syndicate target — send recon, a direct attack, or a rally.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (tile.tileType == WorldTileType.camp) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        _MetaChip(
                          label: isArabic ? 'قائد المعسكر' : 'Commander',
                          value: tile.allianceTag != null &&
                                  tile.allianceTag!.isNotEmpty
                              ? '[${tile.allianceTag}] ${tile.ownerName ?? ownCampingMarch?.ownerName ?? 'Commander'}'
                              : (tile.ownerName ??
                                  ownCampingMarch?.ownerName ??
                                  'Commander'),
                        ),
                        _MetaChip(
                          label: isArabic ? 'قوة المعسكر' : 'Camp Power',
                          value: NumberFormatter.compact(tile.ownerPower),
                        ),
                        if (ownCampingMarch != null)
                          _MetaChip(
                            label: isArabic ? 'القوات المتمركزة' : 'Troops',
                            value: NumberFormatter.full(
                              ownCampingMarch.units.fold<int>(
                                0,
                                (int sum, UnitOrderEntry e) => sum + e.count,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isMyCamp
                          ? (isArabic
                              ? 'معسكرك الميداني متمركز هنا — يمكنك سحب القوات للمدينة في أي وقت.'
                              : 'Your field camp is stationed here — recall your troops anytime.')
                          : (isArabic
                              ? 'معسكر ميداني لقائد آخر — يمكنك التجسس عليه أو الهجوم لإخلائه.'
                              : 'Rival commander field camp — scout or attack to clear this tile.'),
                      style: textTheme.bodySmall,
                    ),
                  ],
                  if (tile.tileType == WorldTileType.empty) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isCapitalPlaza
                          ? (isArabic
                              ? 'ساحة العاصمة الملكية محمية ولا يمكن نقل المدينة أو التخييم عليها.'
                              : 'Royal Capital plaza is protected against relocation and camping.')
                          : (isArabic
                              ? 'موقع مفتوح على خريطة العالم — يمكنك نقل مقر مدينتك إليه أو إرسال فرقة للتخييم المؤقت.'
                              : 'Open sector on the World Map — relocate your City HQ here or deploy a temporary field camp.'),
                      style: textTheme.bodySmall,
                    ),
                    if (!isCapitalPlaza) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        relocateTickets > 0
                            ? (isArabic
                                ? 'بطاقات نقل المدينة المتوفرة: $relocateTickets'
                                : 'City Relocator Tickets Available: $relocateTickets')
                            : (isArabic
                                ? 'تكلفة نقل المدينة: 150 سبيكة ذهبية (الرصيد: ${profile?.bullion ?? 0})'
                                : 'Relocation Cost: 150 Bullion (Balance: ${profile?.bullion ?? 0})'),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (isMyHq)
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      label: isArabic ? 'العودة إلى مدينتي' : 'Enter My City',
                      icon: LucideIcons.building2,
                      isExpanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/home');
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomSecondaryButton(
                      label: isArabic ? 'القوات والدفاع' : 'Forces & Defense',
                      icon: LucideIcons.shieldCheck,
                      isExpanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/combat?tab=defense');
                      },
                    ),
                  ),
                ],
              )
            else if (tile.tileType == WorldTileType.playerHq) ...<Widget>[
              if (tile.isProtectedAt(nowUtc))
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.xs,
                  ),
                  child: Text(
                    isArabic
                        ? 'هذا المقر محمي بدرع سلام ولا يمكن استهدافه حالياً.'
                        : 'This HQ is protected by an active Peace Shield.',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.statusInfo,
                    ),
                  ),
                ),
              Builder(
                builder: (BuildContext ctx) {
                  final AllianceState aState = ref.watch(allianceControllerProvider);
                  final MapCoord? myHq = mapState.myHqCoord;
                  final String? myTag =
                      (aState.myAlliance?.tag.trim().isNotEmpty ?? false)
                          ? aState.myAlliance!.tag.trim()
                          : (myHq != null
                              ? mapState.tileAt(myHq.x, myHq.y).allianceTag?.trim()
                              : null);
                  final String? targetTag = tile.allianceTag?.trim();
                  final bool isAlly = (myTag != null &&
                          myTag.isNotEmpty &&
                          targetTag != null &&
                          targetTag.isNotEmpty &&
                          myTag.toUpperCase() == targetTag.toUpperCase()) ||
                      (tile.ownerUserId != null &&
                          aState.members.any(
                            (AllianceMember m) => m.userId == tile.ownerUserId,
                          ));

                  if (isAlly) {
                    return Row(
                      children: <Widget>[
                        Expanded(
                          child: KomPrimaryButton(
                            key: const Key('tile_action_ally_reinforce'),
                            label: isArabic ? 'دعم الحليف' : 'Reinforce',
                            icon: LucideIcons.shieldPlus,
                            isExpanded: true,
                            onPressed: () => _openMarchDispatch(
                              context,
                              marchType: MarchType.reinforce,
                              tile: tile,
                              isArabic: isArabic,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: KomAccentButton(
                            key: const Key('tile_action_ally_supply'),
                            label: isArabic ? 'إمداد موارد' : 'Send Resources',
                            icon: LucideIcons.truck,
                            isExpanded: true,
                            onPressed: () {
                              final BuildContext hostCtx =
                                  Navigator.of(context).context;
                              Navigator.of(context).pop();
                              unawaited(
                                AllyResourceSupplyDialog.show(
                                  hostCtx,
                                  targetCoord: tile.coord,
                                  targetName: tile.ownerName?.isNotEmpty == true
                                      ? tile.ownerName!
                                      : (isArabic ? 'حليف' : 'Ally'),
                                  isArabic: isArabic,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: <Widget>[
                      Expanded(
                        child: KomSecondaryButton(
                          key: const Key('tile_action_spy'),
                          label: isArabic ? 'تجسس' : 'Spy',
                          icon: LucideIcons.eye,
                          isExpanded: true,
                          onPressed: tile.isProtectedAt(nowUtc)
                              ? null
                              : () => _openMarchDispatch(
                                    context,
                                    marchType: MarchType.spy,
                                    tile: tile,
                                    isArabic: isArabic,
                                  ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: KomPrimaryButton(
                          key: const Key('tile_action_attack'),
                          label: isArabic ? 'هجوم' : 'Attack',
                          icon: LucideIcons.swords,
                          isExpanded: true,
                          onPressed: tile.isProtectedAt(nowUtc)
                              ? null
                              : () => _openMarchDispatch(
                                    context,
                                    marchType: MarchType.attack,
                                    tile: tile,
                                    isArabic: isArabic,
                                  ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: KomAccentButton(
                          key: const Key('tile_action_rally'),
                          label: isArabic ? 'حشد' : 'Rally',
                          icon: LucideIcons.users,
                          isExpanded: true,
                          onPressed: tile.isProtectedAt(nowUtc)
                              ? null
                              : () => _openMarchDispatch(
                                    context,
                                    marchType: MarchType.rally,
                                    tile: tile,
                                    isArabic: isArabic,
                                  ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomSecondaryButton(
                      label: isArabic ? 'مراسلة' : 'Chat',
                      icon: LucideIcons.navigation,
                      isExpanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/chat');
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomSecondaryButton(
                      label: isArabic ? 'تحويل بنكي' : 'Bank Transfer',
                      icon: LucideIcons.landmark,
                      isExpanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/bank');
                      },
                    ),
                  ),
                ],
              ),
            ] else if (tile.tileType == WorldTileType.globalExchange ||
                tile.tileType == WorldTileType.regionalCity ||
                tile.tileType == WorldTileType.pveFirm)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: KomSecondaryButton(
                          key: const Key('tile_action_spy'),
                          label: isArabic ? 'تجسس' : 'Spy',
                          icon: LucideIcons.eye,
                          isExpanded: true,
                          onPressed: () => _openMarchDispatch(
                            context,
                            marchType: MarchType.spy,
                            tile: tile,
                            isArabic: isArabic,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: KomPrimaryButton(
                          key: const Key('tile_action_attack'),
                          label: isArabic ? 'هجوم' : 'Attack',
                          icon: LucideIcons.swords,
                          isExpanded: true,
                          onPressed: () => _openMarchDispatch(
                            context,
                            marchType: MarchType.attack,
                            tile: tile,
                            isArabic: isArabic,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: KomAccentButton(
                          key: const Key('tile_action_rally'),
                          label: isArabic ? 'حشد' : 'Rally',
                          icon: LucideIcons.users,
                          isExpanded: true,
                          onPressed: () => _openMarchDispatch(
                            context,
                            marchType: MarchType.rally,
                            tile: tile,
                            isArabic: isArabic,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (tile.tileType == WorldTileType.globalExchange) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    KomPrimaryButton(
                      key: const Key('tile_action_capital_court'),
                      label: isArabic
                          ? 'فتح ديوان العاصمة والملك'
                          : 'Open Capital Court & King',
                      icon: LucideIcons.crown,
                      isExpanded: true,
                      onPressed: () => CapitalPalaceSheet.show(context),
                    ),
                  ],
                ],
              )
            else if (tile.tileType == WorldTileType.rebelCamp)
              Builder(
                builder: (BuildContext context) {
                  final int maxUnlocked = profile?.maxUnlockedRebelLevel ?? 1;
                  final int effStamina =
                      profile?.effectiveStaminaAt(nowUtc) ?? 120;
                  final bool canAttack = tile.level <= maxUnlocked &&
                      effStamina >= RebelCampCatalog.staminaCostPerAttack;
                  return KomPrimaryButton(
                    key: const Key('tile_action_attack_rebel'),
                    label: tile.level > maxUnlocked
                        ? (isArabic
                            ? 'يتطلب هزيمة Lv.${tile.level - 1}'
                            : 'Requires Lv.${tile.level - 1}')
                        : effStamina < RebelCampCatalog.staminaCostPerAttack
                            ? (isArabic ? 'الطاقة غير كافية' : 'Low Stamina')
                            : (isArabic
                                ? 'هجوم (-${RebelCampCatalog.staminaCostPerAttack} طاقة)'
                                : 'Attack (-${RebelCampCatalog.staminaCostPerAttack} Stamina)'),
                    icon: LucideIcons.swords,
                    isExpanded: true,
                    onPressed: canAttack
                        ? () => _openMarchDispatch(
                              context,
                              marchType: MarchType.attack,
                              tile: tile,
                              isArabic: isArabic,
                              isRebelCamp: true,
                            )
                        : null,
                  );
                },
              )
            else if (tile.tileType.isMine)
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomSecondaryButton(
                      key: const Key('tile_action_spy'),
                      label: isArabic ? 'استطلاع' : 'Scout',
                      icon: LucideIcons.eye,
                      isExpanded: true,
                      onPressed: () => _openMarchDispatch(
                        context,
                        marchType: MarchType.spy,
                        tile: tile,
                        isArabic: isArabic,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  if (isOccupiedByMe && tile.occupyingMarchId != null)
                    Expanded(
                      flex: 2,
                      child: KomAccentButton(
                        key: const Key('tile_action_recall'),
                        label: combatState.isMutating
                            ? (isArabic ? 'جارٍ السحب...' : 'Recalling...')
                            : (isArabic ? 'سحب المسيرة' : 'Recall Convoy'),
                        icon: LucideIcons.undo2,
                        isExpanded: true,
                        onPressed: combatState.isMutating
                            ? null
                            : () async {
                                final bool ok = await ref
                                    .read(combatControllerProvider.notifier)
                                    .recallMarch(tile.occupyingMarchId!);
                                if (ok && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                      ),
                    )
                  else if (isOccupiedMine && !isOccupiedByMe)
                    Expanded(
                      flex: 2,
                      child: KomPrimaryButton(
                        key: const Key('tile_action_raid_node'),
                        label: isArabic ? 'غارة PvP على النقطة' : 'Raid Node',
                        icon: LucideIcons.swords,
                        isExpanded: true,
                        onPressed: () => _openMarchDispatch(
                          context,
                          marchType: MarchType.attack,
                          tile: tile,
                          isArabic: isArabic,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      flex: 2,
                      child: KomPrimaryButton(
                        key: const Key('tile_action_gather'),
                        label: isArabic ? 'استخراج الموارد' : 'Gather Resources',
                        icon: LucideIcons.truck,
                        isExpanded: true,
                        onPressed: () => _openMarchDispatch(
                          context,
                          marchType: MarchType.gather,
                          tile: tile,
                          isArabic: isArabic,
                        ),
                      ),
                    ),
                ],
              )
            else if (tile.tileType == WorldTileType.camp) ...<Widget>[
              if (isMyCamp)
                KomAccentButton(
                  key: const Key('tile_action_recall_camp'),
                  label: combatState.isMutating
                      ? (isArabic ? 'جارٍ السحب...' : 'Recalling...')
                      : (isArabic ? 'سحب المعسكر' : 'Recall Camp'),
                  icon: LucideIcons.undo2,
                  isExpanded: true,
                  onPressed: combatState.isMutating ||
                          (ownCampingMarch?.id ?? tile.occupyingMarchId) == null
                      ? null
                      : () async {
                          final String marchId =
                              (ownCampingMarch?.id ?? tile.occupyingMarchId)!;
                          final bool ok = await ref
                              .read(combatControllerProvider.notifier)
                              .recallMarch(marchId);
                          if (ok) {
                            await ref
                                .read(worldMapControllerProvider.notifier)
                                .loadViewportAround(widget.coord, force: true);
                          }
                          if (ok && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                )
              else
                Row(
                  children: <Widget>[
                    Expanded(
                      child: KomSecondaryButton(
                        key: const Key('tile_action_spy'),
                        label: isArabic ? 'استطلاع' : 'Scout',
                        icon: LucideIcons.eye,
                        isExpanded: true,
                        onPressed: () => _openMarchDispatch(
                          context,
                          marchType: MarchType.spy,
                          tile: tile,
                          isArabic: isArabic,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      flex: 2,
                      child: KomPrimaryButton(
                        key: const Key('tile_action_attack'),
                        label: isArabic ? 'هجوم على المعسكر' : 'Attack Camp',
                        icon: LucideIcons.swords,
                        isExpanded: true,
                        onPressed: () => _openMarchDispatch(
                          context,
                          marchType: MarchType.attack,
                          tile: tile,
                          isArabic: isArabic,
                        ),
                      ),
                    ),
                  ],
                ),
            ] else if (tile.tileType == WorldTileType.empty &&
                !isCapitalPlaza) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      key: const Key('tile_action_relocate_city'),
                      label: isArabic ? 'نقل المدينة' : 'Relocate City',
                      icon: LucideIcons.mapPin,
                      isExpanded: true,
                      onPressed: mapState.isLoadingViewport
                          ? null
                          : () => _handleRelocateCity(
                                context,
                                tile: tile,
                                tickets: relocateTickets,
                                bullionBalance: profile?.bullion ?? 0,
                                hasActiveMarches:
                                    combatState.activeMarches.isNotEmpty,
                                isArabic: isArabic,
                              ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomAccentButton(
                      key: const Key('tile_action_camp'),
                      label: isArabic ? 'احتلال / تخييم' : 'Occupy / Camp',
                      icon: LucideIcons.tent,
                      isExpanded: true,
                      onPressed: () => _openMarchDispatch(
                        context,
                        marchType: MarchType.camp,
                        tile: tile,
                        isArabic: isArabic,
                      ),
                    ),
                  ),
                ],
              ),
              if ((profile?.allianceId ?? '').isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                KomSecondaryButton(
                  key: const Key('tile_action_build_alliance_base'),
                  label: isArabic
                      ? 'بناء قاعدة التحالف هنا'
                      : 'Build Alliance Base Here',
                  icon: LucideIcons.flag,
                  isExpanded: true,
                  onPressed: () async {
                    final bool ok = await ref
                        .read(allianceWarControllerProvider.notifier)
                        .buildBase(x: tile.x, y: tile.y);
                    if (ok && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ] else if (tile.tileType == WorldTileType.allianceBase) ...<Widget>[
              KomPrimaryButton(
                key: const Key('tile_action_attack_alliance_base'),
                label: isArabic
                    ? 'هجوم على قاعدة التحالف'
                    : 'Attack Alliance Base',
                icon: LucideIcons.swords,
                isExpanded: true,
                onPressed: () => _openMarchDispatch(
                  context,
                  marchType: MarchType.attack,
                  tile: tile,
                  isArabic: isArabic,
                ),
              ),
            ] else
              KomSecondaryButton(
                label: isArabic ? 'إغلاق' : 'Close',
                isExpanded: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
      ),
    );
  }

  String _regionalCityBuffLabel(MapCoord coord, {required bool isArabic}) {
    if (coord.x <= 100 && coord.y <= 100) {
      return isArabic
          ? '+15% إنتاج الموارد للتحالف'
          : '+15% Alliance Resource Output';
    }
    if (coord.x > 100 && coord.y <= 100) {
      return isArabic ? '+10% هجوم قوات التحالف' : '+10% Alliance Attack';
    }
    if (coord.x <= 100 && coord.y > 100) {
      return isArabic ? '+10% دفاع قوات التحالف' : '+10% Alliance Defense';
    }
    return isArabic ? '+15% سرعة مسير التحالف' : '+15% Alliance March Speed';
  }

  Future<void> _openMarchDispatch(
    BuildContext context, {
    required MarchType marchType,
    required WorldMapTile tile,
    required bool isArabic,
    bool isRebelCamp = false,
  }) async {
    final String label = tile.ownerName?.isNotEmpty == true
        ? '${tile.ownerName!} ${tile.coord.formatted}'
        : '${tile.tileType.label(isArabic: isArabic)} ${tile.coord.formatted}';
    final bool? dispatched = await MarchDispatchSheet.show(
      context,
      marchType: marchType,
      targetCoord: tile.coord,
      targetLabel: label,
      isRebelCamp: isRebelCamp,
      tileLevel: tile.level,
      targetResourceRemaining: tile.resourceRemaining,
    );
    if (dispatched == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleRelocateCity(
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
                  ? 'أرجع جميع الحملات والمعسكرات النشطة قبل نقل المدينة.'
                  : 'Recall all active marches and camps before relocating.',
            ),
          ),
        );
      return;
    }

    final bool confirmed;
    if (tickets > 0) {
      final bool? res = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            backgroundColor: AppColors.hudPanelElevated,
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.cardLargeRadius,
              side: BorderSide(color: AppColors.goldPrimary, width: 1.4),
            ),
            title: Row(
              children: <Widget>[
                const Icon(LucideIcons.mapPin, color: AppColors.goldBright),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isArabic ? 'تأكيد نقل المدينة' : 'Confirm Relocation',
                    style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            content: Text(
              isArabic
                  ? 'سيتم استهلاك بطاقة نقل المدينة (1) لنقل مقرك إلى ${tile.coord.formatted}.'
                  : 'Use 1 City Relocator Ticket to move your HQ to ${tile.coord.formatted}?',
              style: Theme.of(dialogContext).textTheme.bodyMedium,
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(isArabic ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                key: const Key('confirm_relocate_ticket_button'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(isArabic ? 'نقل الآن' : 'Relocate Now'),
              ),
            ],
          );
        },
      );
      confirmed = res == true;
    } else {
      confirmed = await showBullionSpeedupConfirmDialog(
        context,
        isArabic: isArabic,
        actionTitle: isArabic
            ? 'نقل مقر مدينتك إلى ${tile.coord.formatted}.'
            : 'Relocate your City HQ to ${tile.coord.formatted}.',
        bullionCost: 150,
        bullionBalance: bullionBalance,
      );
    }

    if (!confirmed || !context.mounted) {
      return;
    }

    final BagController bagCtrl = ref.read(bagControllerProvider.notifier);
    final HqController hqCtrl = ref.read(hqControllerProvider.notifier);
    final bool ok = await ref.read(worldMapControllerProvider.notifier).relocateCity(
          targetX: tile.coord.x,
          targetY: tile.coord.y,
          maxBullionCost: tickets > 0 ? 0 : 150,
        );
    if (ok) {
      if (context.mounted) {
        Navigator.of(context).pop();
      }
      unawaited(bagCtrl.refreshBag());
      unawaited(hqCtrl.refreshCity());
    }
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: AppTypography.tabular(
            Theme.of(context).textTheme.titleSmall!.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
        ),
      ],
    );
  }
}
