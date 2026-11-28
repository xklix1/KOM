import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ConquerorsTopHud extends StatelessWidget {
  const ConquerorsTopHud({
    required this.profile,
    required this.hqLevel,
    required this.isArabic,
    required this.onProfileTap,
    required this.onVipTap,
    required this.onStoreTap,
    this.onResourcesTap,
    this.onPowerTap,
    this.onToggleLocale,
    this.showDailyVipBadge = false,
    this.resourceButtonKey = const Key('hud_resource_vault_button'),
    super.key,
  });

  final PlayerProfile? profile;
  final int hqLevel;
  final bool isArabic;
  final VoidCallback onProfileTap;
  final VoidCallback onVipTap;
  final VoidCallback onStoreTap;
  final VoidCallback? onResourcesTap;
  final VoidCallback? onPowerTap;
  final VoidCallback? onToggleLocale;
  final bool showDailyVipBadge;
  final Key resourceButtonKey;

  @override
  Widget build(BuildContext context) {
    final ResourceBundle resources = profile?.resources ??
        ResourceBundle(
          cash: profile?.cash ?? 0,
          food: profile?.food ?? 0,
          iron: profile?.iron ?? 0,
          oil: profile?.oil ?? 0,
        );
    final int bullion = profile?.bullion ?? 0;
    final int vipLevel = (profile?.vipLevel ?? 1).clamp(1, 15);
    final int powerScore = profile?.powerScore ?? 0;
    final int commanderLevel = profile?.commanderLevel ?? 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Row 1: Full-width Compact 4-Resource Strip + Optional Locale Switch
        Container(
          height: 26,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF182236), Color(0xFF0E1524)],
            ),
            border: Border(
              bottom: BorderSide(
                color: AppColors.goldBright.withValues(alpha: 0.88),
                width: 1.5,
              ),
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: resourceButtonKey,
                    onTap: onResourcesTap,
                    borderRadius: AppRadii.pillRadius,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (int i = 0;
                                i < GameResourceType.values.length;
                                i++) ...<Widget>[
                              if (i > 0) const SizedBox(width: 10),
                              _TopResourceChip(
                                type: GameResourceType.values[i],
                                amount: resources.amountOf(
                                  GameResourceType.values[i],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (onToggleLocale != null) ...<Widget>[
                const SizedBox(width: 6),
                InkWell(
                  key: const Key('hq_locale_toggle'),
                  onTap: onToggleLocale,
                  borderRadius: AppRadii.chipRadius,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 7,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A101D),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: AppColors.goldPrimary.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      isArabic ? 'EN' : 'AR',
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.0,
                            ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Row 2: Conquerors Crest Bar docked flush underneath Row 1 gold trim
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Start: Commander Avatar + VIP Crest
              Flexible(
                flex: 3,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _CommanderAvatarBox(
                      key: const Key('hud_profile_crest'),
                      hqLevel: hqLevel,
                      commanderLevel: commanderLevel,
                      commanderXp: profile?.commanderXp ?? 0,
                      avatarId: profile?.avatarId ?? 'exec_gold',
                      isArabic: isArabic,
                      onTap: onProfileTap,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: _VipAmberTab(
                        key: const Key('hud_vip_crest'),
                        vipLevel: vipLevel,
                        showBadge: showDailyVipBadge,
                        onTap: onVipTap,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              // Center: Royal Sapphire Combat Power Shield (Tappable -> City & Power Details)
              Expanded(
                flex: 3,
                child: Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: _SapphirePowerBanner(
                    key: const Key('hud_power_crest'),
                    powerScore: powerScore,
                    isArabic: isArabic,
                    onTap: onPowerTap,
                  ),
                ),
              ),

              const SizedBox(width: 4),

              // End: Golden Amber Store Tab + Bullion Balance
              Flexible(
                flex: 3,
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: _StoreAmberTab(
                    key: const Key('hud_bullion_store_button'),
                    bullion: bullion,
                    isArabic: isArabic,
                    onTap: onStoreTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopResourceChip extends StatelessWidget {
  const _TopResourceChip({
    required this.type,
    required this.amount,
  });

  final GameResourceType type;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (type == GameResourceType.cash)
          Image.asset(
            GameAssets.hudCash,
            width: 15,
            height: 15,
            errorBuilder: (BuildContext _, Object _, StackTrace? _) => Icon(
              type.icon,
              size: 14,
              color: type.accentColor,
            ),
          )
        else
          Icon(type.icon, size: 14, color: type.accentColor),
        const SizedBox(width: 4),
        Text(
          NumberFormatter.compact(amount),
          style: AppTypography.tabular(
            Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
          ),
        ),
      ],
    );
  }
}

class _CommanderAvatarBox extends StatelessWidget {
  const _CommanderAvatarBox({
    required this.hqLevel,
    required this.commanderLevel,
    this.commanderXp = 0,
    this.avatarId = 'exec_gold',
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final int hqLevel;
  final int commanderLevel;
  final int commanderXp;
  final String avatarId;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ProfileAvatarOption avatar = GearCatalog.avatarById(avatarId);
    final int xpTarget = commanderLevel > 0 ? commanderLevel * 100 : 100;
    final double xpProgress = (commanderXp / xpTarget).clamp(0.08, 1.0);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(8),
              bottomRight: Radius.circular(8),
            ),
            border: Border.all(color: AppColors.goldBright, width: 1.6),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.72),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(6.5),
              bottomRight: Radius.circular(6.5),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  avatar.assetPath ?? GameAssets.hudExecAvatar,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) {
                    return ColoredBox(
                      color: AppColors.hudPanelElevated,
                      child: Icon(
                        avatar.icon,
                        color: avatar.accentColor,
                        size: 24,
                      ),
                    );
                  },
                ),
                PositionedDirectional(
                  bottom: 0,
                  start: 0,
                  end: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 3,
                          vertical: 1.5,
                        ),
                        color: Colors.black.withValues(alpha: 0.78),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic ? 'مقر $hqLevel' : 'HQ $hqLevel',
                            textAlign: TextAlign.center,
                            style: AppTypography.tabular(
                              Theme.of(context).textTheme.labelSmall!.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 9.5,
                                  ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        height: 3.5,
                        color: Colors.black.withValues(alpha: 0.85),
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: xpProgress,
                          child: Container(color: AppColors.statusSuccess),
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

class _VipAmberTab extends StatelessWidget {
  const _VipAmberTab({
    required this.vipLevel,
    required this.showBadge,
    required this.onTap,
    super.key,
  });

  final int vipLevel;
  final bool showBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(14),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              height: 35,
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0xFFDF9325),
                    Color(0xFFA96210),
                    Color(0xFF6B3D06),
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(14),
                ),
                border: Border.all(color: AppColors.goldBright, width: 1.4),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.65),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'VIP $vipLevel',
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.labelLarge!.copyWith(
                            color: const Color(0xFFFFF4D2),
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                    ),
                  ),
                ),
              ),
            ),
            if (showBadge)
              PositionedDirectional(
                top: 2,
                end: -2,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.statusDanger,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldBright),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SapphirePowerBanner extends StatelessWidget {
  const _SapphirePowerBanner({
    required this.powerScore,
    required this.isArabic,
    this.onTap,
    super.key,
  });

  final int powerScore;
  final bool isArabic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap ?? () => GoRouter.maybeOf(context)?.push('/commander-power'),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
        child: Container(
          height: 33,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFF286BB5),
                Color(0xFF123F73),
                Color(0xFF0A2444),
              ],
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
            border: Border.all(color: const Color(0xFF8EC5FF), width: 1.2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Image.asset(
                  GameAssets.hudPower,
                  width: 15,
                  height: 15,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.swords,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isArabic
                      ? 'القوة ${NumberFormatter.compact(powerScore)}'
                      : NumberFormatter.compact(powerScore),
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelMedium!.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                        ),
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

class _StoreAmberTab extends StatelessWidget {
  const _StoreAmberTab({
    required this.bullion,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final int bullion;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(14),
        ),
        child: Container(
          height: 35,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFDF9325),
                Color(0xFFA96210),
                Color(0xFF6B3D06),
              ],
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(14),
              bottomRight: Radius.circular(14),
            ),
            border: Border.all(color: AppColors.goldBright, width: 1.4),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Image.asset(
                  GameAssets.hudBullion,
                  width: 18,
                  height: 18,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.gem,
                    size: 16,
                    color: Color(0xFFFFF4D2),
                  ),
                ),
                const SizedBox(width: 5),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic ? 'متجر' : 'Store',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFFFF4D2),
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            height: 1.0,
                          ),
                    ),
                    Text(
                      NumberFormatter.compact(bullion),
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: AppColors.bgNightSky,
                              fontWeight: FontWeight.w900,
                              fontSize: 10.5,
                              height: 1.05,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
