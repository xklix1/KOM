import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_help_widgets.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/building_details_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/building_upgrade_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/hq/presentation/widgets/conquerors_speedup_dialog.dart';
import 'package:kom/features/hq/presentation/widgets/projects_quick_sheet.dart';
import 'package:kom/features/hq/presentation/widgets/resource_vault_exchange_sheet.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingRadialActionRing extends ConsumerWidget {
  const BuildingRadialActionRing({
    required this.building,
    required this.screenAnchor,
    required this.viewportSize,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onDismiss,
    required this.onSelectBuilding,
    super.key,
  });

  final PlayerBuilding building;
  final Offset screenAnchor;
  final Size viewportSize;
  final DateTime serverNowUtc;
  final bool isArabic;
  final VoidCallback onDismiss;
  final ValueChanged<PlayerBuilding> onSelectBuilding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HqState hqState = ref.watch(hqControllerProvider);
    final VipState vipState = ref.watch(vipControllerProvider);
    final BuildingDefinition def = building.definition;
    final bool isUpgrading = building.isUpgradingAt(serverNowUtc);
    final int accruedAmount =
        hqState.metricsFor(building, serverNowUtc).accruedCash;
    final bool hasCollectible = !isUpgrading && accruedAmount > 0;

    // Detect any active timer on this building (upgrade, barracks training,
    // research center study, or hospital healing) for Conquerors speedup buttons.
    String? activeTargetType;
    String activeTargetKey = building.buildingKey;
    DateTime? activeEndsAtUtc;
    String activeTitleAr = 'تسريع ${def.nameAr}';
    String activeTitleEn = 'Speed Up ${def.nameEn}';
    Future<bool> Function()? onInstantGold;

    final HqController hqNotifier = ref.read(hqControllerProvider.notifier);
    final ScienceController scienceNotifier =
        ref.read(scienceControllerProvider.notifier);
    final CombatController combatNotifier =
        ref.read(combatControllerProvider.notifier);

    if (isUpgrading && building.upgradeEndsAt != null) {
      activeTargetType = 'building';
      activeTargetKey = building.buildingKey;
      activeEndsAtUtc = building.upgradeEndsAt;
      activeTitleAr = 'تسريع ترقية ${def.nameAr}';
      activeTitleEn = 'Speed Up ${def.nameEn}';
      final Duration rem = building.upgradeEndsAt!.difference(serverNowUtc);
      final VipTierConfig tier = VipCatalog.tierFor(
        hqState.profile?.vipLevel ?? vipState.vipLevel,
        tiers: vipState.tiers,
      );
      final int cost = BullionSpeedupCalculator.costForDuration(
        rem.isNegative ? Duration.zero : rem,
        config: hqState.economyGlobalConfig,
        vipFreeMinutes: tier.freeSpeedupMinutes,
      );
      onInstantGold = () => hqNotifier.speedupBuildingUpgrade(
            building,
            maxBullionCost: cost,
          );
    } else if (building.buildingKey == 'research_center') {
      final ScienceState scienceState = ref.watch(scienceControllerProvider);
      final PlayerScienceProgress? activeSci =
          scienceState.activeResearchAt(serverNowUtc);
      if (activeSci != null && activeSci.upgradingEndsAt != null) {
        activeTargetType = 'research';
        activeTargetKey = activeSci.techKey;
        activeEndsAtUtc = activeSci.upgradingEndsAt;
        activeTitleAr = 'تسريع البحث الجاري';
        activeTitleEn = 'Speed Up Research';
        final String techKey = activeSci.techKey;
        onInstantGold = () => scienceNotifier.speedupResearch(techKey);
      }
    } else if (building.buildingKey == 'hospital') {
      final CombatState combatState = ref.watch(combatControllerProvider);
      for (final PlayerUnitStack stack in combatState.units) {
        if (stack.healingCount > 0 &&
            stack.healingEndsAtUtc != null &&
            stack.healingEndsAtUtc!.isAfter(serverNowUtc)) {
          activeTargetType = 'healing';
          activeTargetKey = stack.id;
          activeEndsAtUtc = stack.healingEndsAtUtc;
          activeTitleAr = 'تسريع علاج الجرحى';
          activeTitleEn = 'Speed Up Healing';
          final UnitType uType = stack.unitType;
          final int uTier = stack.tier;
          onInstantGold = () => combatNotifier.speedupUnitHealing(
                unitType: uType,
                tier: uTier,
              );
          break;
        }
      }
    } else {
      final UnitType? barracksType = switch (building.buildingKey) {
        'infantry_barracks' => UnitType.infantry,
        'snipers_barracks' => UnitType.snipers,
        'war_machines_barracks' => UnitType.warMachines,
        'cargo_barracks' => UnitType.cargo,
        _ => null,
      };
      if (barracksType != null) {
        final CombatState combatState = ref.watch(combatControllerProvider);
        for (final PlayerUnitStack stack in combatState.units) {
          if (stack.unitType == barracksType &&
              stack.trainingCount > 0 &&
              stack.trainingEndsAtUtc != null &&
              stack.trainingEndsAtUtc!.isAfter(serverNowUtc)) {
            activeTargetType = 'training';
            activeTargetKey = stack.id;
            activeEndsAtUtc = stack.trainingEndsAtUtc;
            activeTitleAr = 'تسريع تدريب ${barracksType.label(isArabic: true)}';
            activeTitleEn =
                'Speed Up ${barracksType.label(isArabic: false)} Training';
            final UnitType uType = stack.unitType;
            final int uTier = stack.tier;
            onInstantGold = () => combatNotifier.speedupUnitTraining(
                  unitType: uType,
                  tier: uTier,
                );
            break;
          }
        }
      }
    }

    final int activeBullionCost = activeEndsAtUtc == null
        ? 0
        : BullionSpeedupCalculator.costForDuration(
            activeEndsAtUtc.difference(serverNowUtc).isNegative
                ? Duration.zero
                : activeEndsAtUtc.difference(serverNowUtc),
            config: hqState.economyGlobalConfig,
            vipFreeMinutes: activeTargetType == 'building'
                ? VipCatalog.tierFor(
                    hqState.profile?.vipLevel ?? vipState.vipLevel,
                    tiers: vipState.tiers,
                  ).freeSpeedupMinutes
                : 0,
          );
    final int playerBullion = hqState.profile?.bullion ?? 0;

    final double safeX = screenAnchor.dx.clamp(
      146.0,
      math.max(146.0, viewportSize.width - 146.0),
    );
    final double safeY = screenAnchor.dy.clamp(
      155.0,
      math.max(155.0, viewportSize.height - 230.0),
    );

    final _RadialActionSpec enterSpec = _enterSpecFor(building);

    final List<_RadialButtonItem> buttons = <_RadialButtonItem>[
      _RadialButtonItem(
        buttonKey: const Key('radial_action_details'),
        icon: LucideIcons.info,
        assetPath: GameAssets.btnDetails,
        fallbackAssetPath: GameAssets.hudDockGoals,
        label: isArabic ? 'تفاصيل' : 'Details',
        accentColor: AppColors.goldBright,
        onTap: () {
          final BuildContext navContext = Navigator.of(context).context;
          final HqController hqNotifier = ref.read(hqControllerProvider.notifier);
          onDismiss();
          unawaited(
            BuildingDetailsSheet.show(
              navContext,
              buildingKey: building.buildingKey,
              onOpenUpgrade: () {
                if (!navContext.mounted) {
                  return;
                }
                hqNotifier.clearMessages();
                unawaited(
                  BuildingUpgradeSheet.show(
                    navContext,
                    buildingKey: building.buildingKey,
                  ),
                );
              },
            ),
          );
        },
      ),
      _RadialButtonItem(
        buttonKey: const Key('radial_action_enter'),
        icon: enterSpec.icon,
        assetPath: enterSpec.assetPath,
        fallbackAssetPath: enterSpec.fallbackAssetPath,
        label: isArabic ? enterSpec.labelAr : enterSpec.labelEn,
        accentColor: def.accentColor,
        onTap: () {
          final BuildContext navContext = Navigator.of(context).context;
          onDismiss();
          _executeEnterAction(navContext, enterSpec);
        },
      ),
      if (activeTargetType != null &&
          activeEndsAtUtc != null &&
          onInstantGold != null) ...< _RadialButtonItem>[
        _RadialButtonItem(
          buttonKey: const Key('radial_action_speedup'),
          icon: LucideIcons.fastForward,
          assetPath: GameAssets.btnSpeedupItems,
          fallbackAssetPath: 'assets/images/bag/speedup_60m.png',
          label: isArabic ? 'تسريع بالدعائم' : 'Speedup Items',
          accentColor: AppColors.neonTechAccent,
          onTap: () {
            final BuildContext navContext = Navigator.of(context).context;
            final String tType = activeTargetType!;
            final String tKey = activeTargetKey;
            final DateTime endsAt = activeEndsAtUtc!;
            final Future<bool> Function() goldFn = onInstantGold!;
            onDismiss();
            unawaited(
              ConquerorsSpeedupDialog.show(
                navContext,
                titleAr: activeTitleAr,
                titleEn: activeTitleEn,
                targetType: tType,
                targetKey: tKey,
                endsAtUtc: endsAt,
                bullionCost: activeBullionCost,
                onInstantBullionSpeedup: goldFn,
              ),
            );
          },
        ),
        if ((activeTargetType == 'building' ||
                activeTargetType == 'research' ||
                activeTargetType == 'healing') &&
            (hqState.profile?.allianceId?.isNotEmpty ?? false))
          _RadialButtonItem(
            buttonKey: const Key('radial_action_alliance_help'),
            icon: LucideIcons.heartHandshake,
            assetPath: GameAssets.hudAllianceEmblem,
            fallbackAssetPath: GameAssets.hudAllianceEmblem,
            label: isArabic ? 'مساعدة الحلف' : 'Ask Help',
            accentColor: const Color(0xFF22C55E),
            onTap: () {
              final BuildContext navContext = Navigator.of(context).context;
              final AllianceHelpController helpNotifier =
                  ref.read(allianceHelpProvider.notifier);
              final String hType = activeTargetType == 'building'
                  ? 'build'
                  : (activeTargetType == 'healing' ? 'heal' : 'research');
              final String hTargetId = activeTargetType == 'building'
                  ? building.id
                  : activeTargetKey;
              final String hLabel = isArabic ? def.nameAr : def.nameEn;
              onDismiss();
              unawaited(() async {
                final String msg = await helpNotifier.requestHelp(
                  helpType: hType,
                  targetId: hTargetId,
                  targetLabel: hLabel,
                );
                if (navContext.mounted) {
                  ScaffoldMessenger.of(navContext)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(msg),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                }
              }());
            },
          ),
        _RadialButtonItem(
          buttonKey: const Key('radial_action_speedup_gold'),
          icon: LucideIcons.zap,
          assetPath: GameAssets.btnSpeedupGold,
          fallbackAssetPath: GameAssets.hudBullion,
          label: activeBullionCost == 0
              ? (isArabic ? 'إنهاء مجاني' : 'Free Finish')
              : (isArabic
                  ? 'بالذهب ($activeBullionCost)'
                  : 'Gold ($activeBullionCost)'),
          accentColor: AppColors.goldBright,
          onTap: () {
            final BuildContext navContext = Navigator.of(context).context;
            final Future<bool> Function() goldFn = onInstantGold!;
            onDismiss();
            unawaited(() async {
              final bool confirmed = activeBullionCost == 0
                  ? true
                  : await showBullionSpeedupConfirmDialog(
                      navContext,
                      isArabic: isArabic,
                      actionTitle: isArabic ? activeTitleAr : activeTitleEn,
                      bullionCost: activeBullionCost,
                      bullionBalance: playerBullion,
                    );
              if (confirmed) {
                await goldFn();
              }
            }());
          },
        ),
      ] else if (hasCollectible)
        _RadialButtonItem(
          buttonKey: const Key('radial_action_collect'),
          icon: LucideIcons.coins,
          assetPath: GameAssets.btnCollect,
          fallbackAssetPath: GameAssets.hudCash,
          label: isArabic ? 'تحصيل' : 'Collect',
          accentColor: AppColors.goldBright,
          onTap: () {
            final HqController hqNotifier =
                ref.read(hqControllerProvider.notifier);
            onDismiss();
            unawaited(hqNotifier.collectBuildingIncome(building));
          },
        ),
      _RadialButtonItem(
        buttonKey: const Key('radial_action_upgrade'),
        icon: LucideIcons.chevronsUp,
        assetPath: GameAssets.btnUpgrade,
        fallbackAssetPath: GameAssets.medalBuilder,
        label: isArabic ? 'تطوير' : 'Upgrade',
        accentColor: AppColors.goldBright,
        onTap: () {
          final BuildContext navContext = Navigator.of(context).context;
          final HqController hqNotifier =
              ref.read(hqControllerProvider.notifier);
          onDismiss();
          hqNotifier.clearMessages();
          unawaited(
            BuildingUpgradeSheet.show(
              navContext,
              buildingKey: building.buildingKey,
            ),
          );
        },
      ),
    ];

    final List<Offset> arcOffsets = switch (buttons.length) {
      >= 6 => const <Offset>[
          Offset(-132, 16),
          Offset(-82, 66),
          Offset(-28, 92),
          Offset(28, 92),
          Offset(82, 66),
          Offset(132, 16),
        ],
      5 => const <Offset>[
          Offset(-132, 32),
          Offset(-68, 72),
          Offset(0, 86),
          Offset(68, 72),
          Offset(132, 32),
        ],
      4 => const <Offset>[
          Offset(-106, 44),
          Offset(-36, 76),
          Offset(36, 76),
          Offset(106, 44),
        ],
      _ => const <Offset>[
          Offset(-82, 46),
          Offset(0, 74),
          Offset(82, 46),
        ],
    };

    return Stack(
      children: <Widget>[
        // Top Scalloped Conquerors Title Plaque above the selected building
        Positioned(
          left: safeX - 110,
          top: safeY - 102,
          width: 220,
          child: Center(
            child: CustomPaint(
              key: const Key('radial_building_title_pill'),
              painter: const _ScallopedTitlePlaquePainter(),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 20,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        isArabic ? def.nameAr : def.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: const Color(0xFFF7F0DC),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.goldBright.withValues(alpha: 0.2),
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(
                          color: AppColors.goldBright.withValues(alpha: 0.7),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        'Lv.${building.level}',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelSmall!.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w800,
                                fontSize: 10.5,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom Concave Arc of Golden Medallion Action Buttons (staggered elastic pop-in)
        for (int i = 0; i < buttons.length; i++)
          Positioned(
            left: safeX + arcOffsets[math.min(i, arcOffsets.length - 1)].dx - 40,
            top: safeY + arcOffsets[math.min(i, arcOffsets.length - 1)].dy,
            width: 80,
            child: TweenAnimationBuilder<double>(
              key: ValueKey<String>('${building.buildingKey}_radial_$i'),
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 210 + (i * 55)),
              curve: Curves.easeOutBack,
              builder: (BuildContext _, double v, Widget? child) {
                return Transform.translate(
                  offset: Offset(0, (1.0 - v) * 18.0),
                  child: Transform.scale(
                    scale: 0.55 + (v * 0.45),
                    child: Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: child,
                    ),
                  ),
                );
              },
              child: _RadialMedallionButton(item: buttons[i]),
            ),
          ),
      ],
    );
  }

  _RadialActionSpec _enterSpecFor(PlayerBuilding b) {
    final String k = b.buildingKey;
    switch (k) {
      case 'infantry_barracks':
      case 'guards_barracks':
        return const _RadialActionSpec(
          labelAr: 'تجنيد',
          labelEn: 'Recruit',
          icon: LucideIcons.shield,
          assetPath: GameAssets.btnRecruit,
          fallbackAssetPath: GameAssets.hudDockForces,
          routePath: '/recruit/infantry',
        );
      case 'snipers_barracks':
      case 'hackers_barracks':
        return const _RadialActionSpec(
          labelAr: 'تجنيد',
          labelEn: 'Recruit',
          icon: LucideIcons.crosshair,
          assetPath: GameAssets.btnRecruit,
          fallbackAssetPath: GameAssets.hudDockForces,
          routePath: '/recruit/snipers',
        );
      case 'war_machines_barracks':
      case 'media_barracks':
        return const _RadialActionSpec(
          labelAr: 'تجنيد',
          labelEn: 'Recruit',
          icon: LucideIcons.radar,
          assetPath: GameAssets.btnRecruit,
          fallbackAssetPath: GameAssets.hudDockForces,
          routePath: '/recruit/war_machines',
        );
      case 'cargo_barracks':
        return const _RadialActionSpec(
          labelAr: 'تجنيد',
          labelEn: 'Recruit',
          icon: LucideIcons.truck,
          assetPath: GameAssets.btnRecruit,
          fallbackAssetPath: GameAssets.hudDockForces,
          routePath: '/recruit/cargo',
        );
      case 'research_center':
        return const _RadialActionSpec(
          labelAr: 'الأبحاث',
          labelEn: 'Research',
          icon: LucideIcons.cpu,
          assetPath: GameAssets.btnResearch,
          fallbackAssetPath: GameAssets.buildingResearchCenter,
          routePath: '/research-hub',
        );
      case 'hospital':
        return const _RadialActionSpec(
          labelAr: 'علاج الجرحى',
          labelEn: 'Hospital',
          icon: LucideIcons.heartPulse,
          assetPath: GameAssets.btnHeal,
          fallbackAssetPath: GameAssets.buildingHospital,
          routePath: '/hospital',
        );
      case 'alliance_hq':
        return const _RadialActionSpec(
          labelAr: 'الحلف',
          labelEn: 'Alliance',
          icon: LucideIcons.shield,
          assetPath: GameAssets.btnAlliance,
          fallbackAssetPath: GameAssets.hudDockAlliance,
          routePath: '/alliance',
        );
      case 'gear_workshop':
        return const _RadialActionSpec(
          labelAr: 'العتاد',
          labelEn: 'Gear',
          icon: LucideIcons.wrench,
          assetPath: GameAssets.btnGear,
          fallbackAssetPath: GameAssets.hudDockGear,
          routePath: '/profile-gear',
        );
      case 'hr_office':
        return const _RadialActionSpec(
          labelAr: 'تجنيد الأبطال',
          labelEn: 'Recruit Heroes',
          icon: LucideIcons.sparkles,
          assetPath: GameAssets.btnHeroes,
          fallbackAssetPath: GameAssets.hudCommanderPortrait,
          routePath: '/heroes/recruit',
        );
      case 'corporate_bank':
        return const _RadialActionSpec(
          labelAr: 'البنك',
          labelEn: 'Bank',
          icon: LucideIcons.landmark,
          assetPath: GameAssets.btnBank,
          fallbackAssetPath: GameAssets.hudDockBank,
          routePath: '/bank',
        );
      case 'storage':
        return const _RadialActionSpec(
          labelAr: 'الخزينة',
          labelEn: 'Vault',
          icon: LucideIcons.vault,
          assetPath: GameAssets.btnBank,
          fallbackAssetPath: GameAssets.hudDockBank,
          actionType: _RadialEnterActionType.exchangeVault,
        );
      case 'farm':
        return const _RadialActionSpec(
          labelAr: 'المزرعة',
          labelEn: 'Farm Hub',
          icon: LucideIcons.sprout,
          assetPath: GameAssets.btnProjects,
          fallbackAssetPath: GameAssets.buildingFarm,
          routePath: '/farm-hub',
        );
      case 'airport':
        return const _RadialActionSpec(
          labelAr: 'المطار',
          labelEn: 'Airport',
          icon: LucideIcons.plane,
          assetPath: GameAssets.btnProjects,
          fallbackAssetPath: GameAssets.buildingAirport,
          routePath: '/airport-hub',
        );
      case 'space_station':
        return const _RadialActionSpec(
          labelAr: 'الفضاء',
          labelEn: 'Space Hub',
          icon: LucideIcons.rocket,
          assetPath: GameAssets.btnProjects,
          fallbackAssetPath: GameAssets.buildingSpaceStation,
          routePath: '/space-hub',
        );
      case 'parent_hq':
        return const _RadialActionSpec(
          labelAr: 'المشاريع',
          labelEn: 'Projects',
          icon: LucideIcons.briefcase,
          assetPath: GameAssets.btnProjects,
          fallbackAssetPath: GameAssets.hudDockProjects,
          actionType: _RadialEnterActionType.projectsSheet,
        );
      default:
        if (TradeCatalog.isTradeOrFactoryKey(k)) {
          return const _RadialActionSpec(
            labelAr: 'الإمداد',
            labelEn: 'Trade Hub',
            icon: LucideIcons.globe,
            assetPath: GameAssets.btnProjects,
            fallbackAssetPath: GameAssets.hudDockProjects,
            routePath: '/trade-hub',
          );
        }
        return const _RadialActionSpec(
          labelAr: 'إدارة المبنى',
          labelEn: 'Operate',
          icon: LucideIcons.slidersHorizontal,
          assetPath: GameAssets.btnProjects,
          fallbackAssetPath: GameAssets.hudDockProjects,
          actionType: _RadialEnterActionType.operatingTab,
        );
    }
  }

  void _executeEnterAction(BuildContext context, _RadialActionSpec spec) {
    if (spec.routePath != null) {
      final GoRouter? router = GoRouter.maybeOf(context);
      router?.push(spec.routePath!);
      return;
    }
    switch (spec.actionType) {
      case _RadialEnterActionType.exchangeVault:
        unawaited(ResourceVaultExchangeSheet.show(context));
      case _RadialEnterActionType.projectsSheet:
        unawaited(
          ProjectsQuickSheet.show(
            context,
            onSelectBuilding: onSelectBuilding,
          ),
        );
      case _RadialEnterActionType.operatingTab:
        unawaited(
          BuildingUpgradeSheet.show(
            context,
            buildingKey: building.buildingKey,
            initialTabIndex: 1,
          ),
        );
      case _RadialEnterActionType.route:
        break;
    }
  }
}

enum _RadialEnterActionType {
  route,
  exchangeVault,
  projectsSheet,
  operatingTab,
}

class _RadialActionSpec {
  const _RadialActionSpec({
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    this.assetPath,
    this.fallbackAssetPath,
    this.routePath,
    this.actionType = _RadialEnterActionType.route,
  });

  final String labelAr;
  final String labelEn;
  final IconData icon;
  final String? assetPath;
  final String? fallbackAssetPath;
  final String? routePath;
  final _RadialEnterActionType actionType;
}

class _RadialButtonItem {
  const _RadialButtonItem({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.assetPath,
    this.fallbackAssetPath,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final String? assetPath;
  final String? fallbackAssetPath;
}

class _RadialMedallionButton extends StatelessWidget {
  const _RadialMedallionButton({required this.item});

  final _RadialButtonItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: item.buttonKey,
        onTap: item.onTap,
        borderRadius: AppRadii.cardLargeRadius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 58,
              height: 58,
              padding: const EdgeInsetsDirectional.all(2.4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0xFFFFE59E),
                    Color(0xFFC8963A),
                    Color(0xFF7A531C),
                  ],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.78),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment(0, -0.25),
                    radius: 0.9,
                    colors: <Color>[
                      Color(0xFF4D3A21),
                      Color(0xFF281E12),
                      Color(0xFF151009),
                    ],
                  ),
                ),
                child: Center(
                  child: item.assetPath != null
                      ? Padding(
                          padding: const EdgeInsets.all(10),
                          child: Image.asset(
                            item.assetPath!,
                            fit: BoxFit.contain,
                            errorBuilder: (
                              BuildContext _,
                              Object _,
                              StackTrace? _,
                            ) =>
                                item.fallbackAssetPath != null
                                    ? Image.asset(
                                        item.fallbackAssetPath!,
                                        fit: BoxFit.contain,
                                      )
                                    : Icon(
                                        item.icon,
                                        size: 24,
                                        color: item.accentColor,
                                      ),
                          ),
                        )
                      : Icon(
                          item.icon,
                          size: 24,
                          color: item.accentColor,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 6,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF120E09).withValues(alpha: 0.9),
                borderRadius: AppRadii.pillRadius,
                border: Border.all(
                  color: AppColors.goldPrimary.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFF7F1E3),
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScallopedTitlePlaquePainter extends CustomPainter {
  const _ScallopedTitlePlaquePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double h = size.height;
    final double w = size.width;
    final Path path = Path()
      ..moveTo(0, h * 0.5)
      ..lineTo(12, h * 0.14)
      ..quadraticBezierTo(w * 0.5, -2, w - 12, h * 0.14)
      ..lineTo(w, h * 0.5)
      ..lineTo(w - 12, h * 0.86)
      ..quadraticBezierTo(w * 0.5, h + 2, 12, h * 0.86)
      ..close();

    canvas.drawShadow(path, Colors.black, 8, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF33281A),
            Color(0xFF1A140D),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: <Color>[
            Color(0xFF8C6226),
            Color(0xFFF8DF98),
            Color(0xFF8C6226),
          ],
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _ScallopedTitlePlaquePainter oldDelegate) =>
      false;
}
