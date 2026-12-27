import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_help_widgets.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_bottom_dock.dart';
import 'package:kom/core/widgets/conquerors_hud/conquerors_top_hud.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CityHudOverlay extends StatelessWidget {
  const CityHudOverlay({
    required this.profile,
    required this.hqLevel,
    required this.activeUpgrade,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onProfileTap,
    required this.onBuildTimerTap,
    required this.onProjectsTap,
    required this.onGearTap,
    required this.onBankTap,
    required this.onChatTap,
    required this.onWorldMapTap,
    required this.onRecenterTap,
    required this.onRefreshTap,
    required this.onToggleLocale,
    required this.onFutureFeatureTap,
    this.onVipTap,
    this.onHeroesTap,
    this.onBagTap,
    this.onIslandJumpTap,
    this.activeIsland = CityDistrictId.projectsCommerce,
    this.bagBadgeCount = 0,
    this.showDailyVipBadge = false,
    this.onCombatTap,
    this.onDefenseTap,
    this.onDailyQuestsTap,
    this.dailyQuestsBadgeCount = 0,
    this.onWatchAdTap,
    this.rewardedAdsBadgeCount = 0,
    this.onAllianceTap,
    this.onObjectivesTap,
    this.onReportsTap,
    this.onStoreTap,
    this.latestChatPreview,
    this.readyUnitsCount = 0,
    this.trainingUnitsCount = 0,
    this.unreadReportsCount = 0,
    this.activeMarchesCount = 0,
    this.activeRalliesCount = 0,
    this.eventsBadgeCount = 0,
    this.totalAccruedCash = 0,
    this.totalAccruedBundle,
    this.onCollectAllTap,
    this.onResourcesTap,
    this.onPowerTap,
    this.onReferralsTap,
    super.key,
  });

  final PlayerProfile? profile;
  final int hqLevel;
  final PlayerBuilding? activeUpgrade;
  final DateTime serverNowUtc;
  final bool isArabic;
  final ChatMessage? latestChatPreview;
  final int readyUnitsCount;
  final int trainingUnitsCount;
  final int unreadReportsCount;
  final int activeMarchesCount;
  final int activeRalliesCount;
  final int eventsBadgeCount;
  final int bagBadgeCount;
  final bool showDailyVipBadge;
  final int totalAccruedCash;
  final ResourceBundle? totalAccruedBundle;
  final VoidCallback? onCollectAllTap;
  final VoidCallback? onResourcesTap;
  final VoidCallback? onPowerTap;
  final VoidCallback onProfileTap;
  final VoidCallback? onVipTap;
  final VoidCallback? onHeroesTap;
  final VoidCallback? onBagTap;
  final ValueChanged<CityDistrictId>? onIslandJumpTap;
  final CityDistrictId activeIsland;
  final VoidCallback onBuildTimerTap;
  final VoidCallback onProjectsTap;
  final VoidCallback onGearTap;
  final VoidCallback onBankTap;
  final VoidCallback onChatTap;
  final VoidCallback onWorldMapTap;
  final VoidCallback onRecenterTap;
  final VoidCallback onRefreshTap;
  final VoidCallback onToggleLocale;
  final ValueChanged<String> onFutureFeatureTap;
  final VoidCallback? onCombatTap;
  final VoidCallback? onDefenseTap;
  final VoidCallback? onDailyQuestsTap;
  final int dailyQuestsBadgeCount;
  final VoidCallback? onWatchAdTap;
  final int rewardedAdsBadgeCount;
  final VoidCallback? onAllianceTap;
  final VoidCallback? onObjectivesTap;
  final VoidCallback? onReferralsTap;
  final VoidCallback? onReportsTap;
  final VoidCallback? onStoreTap;

  @override
  Widget build(BuildContext context) {
    final VoidCallback openStore = onStoreTap ??
        () => onFutureFeatureTap(isArabic ? 'متجر السبائك' : 'Bullion Store');
    final VoidCallback openVip =
        onVipTap ?? () => onFutureFeatureTap(isArabic ? 'VIP' : 'VIP');
    final VoidCallback openHeroes =
        onHeroesTap ?? () => onFutureFeatureTap(isArabic ? 'الأبطال' : 'Heroes');
    final VoidCallback openBag =
        onBagTap ?? () => onFutureFeatureTap(isArabic ? 'الحقيبة' : 'Bag');
    final VoidCallback openAlliance = onAllianceTap ??
        () => onFutureFeatureTap(isArabic ? 'التحالف' : 'Alliance');
    final VoidCallback openMail = onReportsTap ??
        () => onFutureFeatureTap(
              isArabic ? 'البريد والتقارير' : 'Mail & Reports',
            );

    return Stack(
      children: <Widget>[
        // 1. Unified Conquerors Top HUD
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: ConquerorsTopHud(
            profile: profile,
            hqLevel: hqLevel,
            isArabic: isArabic,
            onProfileTap: onProfileTap,
            onVipTap: openVip,
            onStoreTap: openStore,
            onResourcesTap: onResourcesTap,
            onPowerTap: onPowerTap,
            onToggleLocale: onToggleLocale,
            showDailyVipBadge: showDailyVipBadge,
          ),
        ),

        // 2. Island quick-jump bar removed per user request for clean City view.

        // 3. Start vertical rail removed per user request for clean 3D city view.

        // 4. End vertical rail: Build Timer Orb + Events only (Goals & Center removed per user request)
        PositionedDirectional(
          top: 130,
          end: 8,
          child: Column(
            children: <Widget>[
              _BuildTimerOrb(
                activeUpgrade: activeUpgrade,
                serverNowUtc: serverNowUtc,
                isArabic: isArabic,
                onTap: onBuildTimerTap,
              ),
              const SizedBox(height: 6),
              _OrnateSideMedallion(
                key: const Key('hud_events_orb'),
                assetPath: GameAssets.hudEventsIcon,
                fallbackAssetPath: GameAssets.medalSuperpower,
                assetPadding: 4,
                icon: LucideIcons.trophy,
                label: isArabic ? 'الأحداث' : 'Events',
                tooltip: isArabic ? 'مركز الأحداث' : 'Events Center',
                accentColor: AppColors.goldBright,
                badgeCount: eventsBadgeCount,
                onTap: onRefreshTap,
              ),
              if (onReferralsTap != null) ...<Widget>[
                const SizedBox(height: 6),
                _OrnateSideMedallion(
                  key: const Key('hud_referrals_orb'),
                  assetPath: 'assets/images/bag/hero_recruit_ticket.png',
                  fallbackAssetPath: GameAssets.hudVip,
                  assetPadding: 5,
                  icon: LucideIcons.gift,
                  label: isArabic ? 'الهدايا' : 'Gifts',
                  tooltip: isArabic
                      ? 'كود الهدايا ودعوة الأصدقاء'
                      : 'Gift & Referral Code',
                  accentColor: AppColors.goldBright,
                  onTap: onReferralsTap!,
                ),
              ],
              if (onDefenseTap != null) ...<Widget>[
                const SizedBox(height: 6),
                _OrnateSideMedallion(
                  key: const Key('hud_defense_orb'),
                  assetPath: 'assets/images/bag/def_boost_15_8h.png',
                  fallbackAssetPath: GameAssets.hudAllianceEmblem,
                  assetPadding: 5,
                  icon: LucideIcons.shield,
                  label: isArabic ? 'الدفاع' : 'Defense',
                  tooltip: isArabic
                      ? 'السور والأفخاخ وسعة المستشفى'
                      : 'Wall, Traps & Defense',
                  accentColor: const Color(0xFF56CFE1),
                  onTap: onDefenseTap!,
                ),
              ],
              if (onDailyQuestsTap != null) ...<Widget>[
                const SizedBox(height: 6),
                _OrnateSideMedallion(
                  key: const Key('hud_daily_quests_orb'),
                  assetPath: 'assets/images/ui/hud_daily_quests_icon.png',
                  fallbackAssetPath: GameAssets.hudEventsIcon,
                  assetPadding: 2,
                  icon: LucideIcons.scrollText,
                  label: isArabic ? 'المهام' : 'Quests',
                  tooltip: isArabic ? 'المهام اليومية' : 'Daily Quests',
                  accentColor: AppColors.goldBright,
                  badgeCount: dailyQuestsBadgeCount,
                  onTap: onDailyQuestsTap!,
                ),
              ],
              if (onWatchAdTap != null) ...<Widget>[
                const SizedBox(height: 6),
                _OrnateSideMedallion(
                  key: const Key('hud_watch_ad_orb'),
                  assetPath: 'assets/images/ui/hud_free_gold_ad_icon.png',
                  fallbackAssetPath: GameAssets.hudVip,
                  assetPadding: 2,
                  icon: LucideIcons.clapperboard,
                  label: isArabic ? 'هدايا' : 'Free Gold',
                  tooltip: isArabic
                      ? 'شاهد إعلان واحصل على ذهب وهدايا'
                      : 'Watch Ad for Free Gold',
                  accentColor: const Color(0xFF4ADE80),
                  badgeCount: rewardedAdsBadgeCount,
                  onTap: onWatchAdTap!,
                ),
              ],
              const SizedBox(height: 6),
              const AllianceHelpFloatingOrb(),
            ],
          ),
        ),

        // 5. Floating Collect-All Pill above Chat/Dock when income accrued
        if (((totalAccruedBundle != null && !totalAccruedBundle!.isZero) ||
                totalAccruedCash > 0) &&
            onCollectAllTap != null)
          PositionedDirectional(
            bottom: 118,
            start: 82,
            end: 82,
            child: Center(
              child: Material(
                key: const Key('hud_collect_all_pill'),
                color: AppColors.hudPanelElevated.withValues(alpha: 0.94),
                borderRadius: AppRadii.pillRadius,
                child: InkWell(
                  onTap: onCollectAllTap,
                  borderRadius: AppRadii.pillRadius,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: AppColors.goldBright,
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          LucideIcons.coins,
                          size: 16,
                          color: AppColors.goldBright,
                        ),
                        const SizedBox(width: 6),
                        Builder(
                          builder: (BuildContext context) {
                            final ResourceBundle b = totalAccruedBundle ??
                                ResourceBundle(cash: totalAccruedCash);
                            final int sum = b.cash + b.food + b.iron + b.oil;
                            return Text(
                              isArabic
                                  ? 'تحصيل الكل (${NumberFormatter.compact(sum > 0 ? sum : totalAccruedCash)})'
                                  : 'Collect All (${NumberFormatter.compact(sum > 0 ? sum : totalAccruedCash)})',
                              style: AppTypography.tabular(
                                Theme.of(context).textTheme.labelLarge!.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 6. Unified Conquerors Bottom Chat Strip & Dock Bar
        PositionedDirectional(
          bottom: 0,
          start: 0,
          end: 0,
          child: ConquerorsBottomDock(
            isArabic: isArabic,
            isWorldMap: false,
            onToggleCityWorldTap: onWorldMapTap,
            onHeroesTap: openHeroes,
            onBagTap: openBag,
            onMailTap: openMail,
            onAllianceTap: openAlliance,
            onChatTap: onChatTap,
            latestChatPreview: latestChatPreview,
            bagBadgeCount: bagBadgeCount,
            unreadMailCount: unreadReportsCount,
          ),
        ),
      ],
    );
  }
}

class _BuildTimerOrb extends StatelessWidget {
  const _BuildTimerOrb({
    required this.activeUpgrade,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onTap,
  });

  final PlayerBuilding? activeUpgrade;
  final DateTime serverNowUtc;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final PlayerBuilding? building = activeUpgrade;
    final bool isActive = building != null;
    final Duration remaining = isActive && building.upgradeEndsAt != null
        ? building.upgradeEndsAt!.toUtc().difference(serverNowUtc.toUtc())
        : Duration.zero;
    final double progress =
        isActive ? building.upgradeProgressAt(serverNowUtc) : 0.68;

    return InkWell(
      key: const Key('hud_build_timer_orb'),
      onTap: onTap,
      borderRadius: AppRadii.cardRadius,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsetsDirectional.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.goldBevelGradient,
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.medallionSurfaceGradient,
                    ),
                  ),
                ),
                SizedBox(
                  width: 38,
                  height: 38,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 2.8,
                    color: isActive
                        ? AppColors.neonTechAccent
                        : AppColors.statusSuccess.withValues(alpha: 0.75),
                    backgroundColor: AppColors.bgNightSky.withValues(alpha: 0.6),
                  ),
                ),
                Icon(
                  LucideIcons.hammer,
                  size: 16,
                  color: isActive
                      ? AppColors.neonTechAccent
                      : AppColors.goldBright,
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 6,
              vertical: 1.5,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF0A101D).withValues(alpha: 0.95),
              borderRadius: AppRadii.chipRadius,
              border: Border.all(
                color: isActive
                    ? AppColors.neonTechAccent
                    : AppColors.goldPrimary.withValues(alpha: 0.8),
              ),
            ),
            child: Text(
              isActive
                  ? formatCountdown(remaining, isArabic: isArabic)
                  : (isArabic ? 'البناء متاح' : 'Idle'),
              style: AppTypography.tabular(
                Theme.of(context).textTheme.labelSmall!.copyWith(
                      color: AppColors.goldBright,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrnateSideMedallion extends StatelessWidget {
  const _OrnateSideMedallion({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.accentColor,
    required this.onTap,
    this.assetPath,
    this.fallbackAssetPath,
    this.assetPadding = 6,
    this.badgeCount = 0,
    super.key,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final Color accentColor;
  final VoidCallback onTap;
  final String? assetPath;
  final String? fallbackAssetPath;
  final double assetPadding;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.cardRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 44,
                height: 42,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsetsDirectional.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.goldBevelGradient,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.bgNightSky.withValues(alpha: 0.72),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.medallionSurfaceGradient,
                        ),
                        child: assetPath != null
                            ? ClipOval(
                                child: Padding(
                                  padding: EdgeInsets.all(assetPadding),
                                  child: Image.asset(
                                    assetPath!,
                                    fit: BoxFit.contain,
                                    errorBuilder: (
                                      BuildContext _,
                                      Object _,
                                      StackTrace? _,
                                    ) =>
                                        fallbackAssetPath != null
                                            ? Image.asset(
                                                fallbackAssetPath!,
                                                fit: BoxFit.contain,
                                              )
                                            : Icon(
                                                icon,
                                                size: 18,
                                                color: AppColors.goldBright,
                                              ),
                                  ),
                                ),
                              )
                            : Icon(icon, size: 18, color: AppColors.goldBright),
                      ),
                    ),
                    if (badgeCount > 0)
                      PositionedDirectional(
                        top: -2,
                        end: -2,
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusDanger,
                            borderRadius: AppRadii.pillRadius,
                            border: Border.all(
                              color: AppColors.goldBright,
                              width: 1.0,
                            ),
                          ),
                          child: Text(
                            badgeCount > 99 ? '99+' : '$badgeCount',
                            style: AppTypography.tabular(
                              Theme.of(context).textTheme.labelSmall!.copyWith(
                                    color: AppColors.textPrimary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 1),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A101D).withValues(alpha: 0.94),
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: AppColors.goldPrimary.withValues(alpha: 0.72),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
