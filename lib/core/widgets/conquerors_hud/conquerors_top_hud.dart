import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Art-First Top HUD mounted directly over the rendered blank transparent
/// template `assets/images/ui/hud_top_template.png` (1344x408, aspect 3.294).
/// Transparent below all plates so the City & World Map shine right underneath.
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

  static const double _templateAspect = 1344 / 408;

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
    final ProfileAvatarOption avatar =
        GearCatalog.avatarById(profile?.avatarId ?? 'exec_gold');
    final int xpTarget = commanderLevel > 0 ? commanderLevel * 100 : 100;
    final double xpProgress =
        ((profile?.commanderXp ?? 0) / xpTarget).clamp(0.08, 1.0);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double w = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double h = (w / _templateAspect).clamp(96.0, 134.0);

        return SizedBox(
          width: w,
          height: h,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // 1. Rendered AAA Transparent Top HUD Template
              Positioned.fill(
                child: Image.asset(
                  'assets/images/ui/hud_top_template.png',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Container(color: const Color(0xFF0E1524)),
                ),
              ),

              // 2. Optional Locale Switch Pill (top-left edge of resource strip)
              if (onToggleLocale != null)
                Positioned(
                  left: w * 0.006,
                  top: h * 0.135,
                  width: w * 0.050,
                  height: h * 0.195,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('hq_locale_toggle'),
                      onTap: onToggleLocale,
                      borderRadius: BorderRadius.circular(4),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic ? 'EN' : 'AR',
                            style: AppTypography.tabular(
                              Theme.of(context).textTheme.labelSmall!.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 9.5,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 3. Four Resource Slots (mounted cleanly inside the 4 recessed slots)
              Positioned(
                left: w * 0.058,
                top: h * 0.125,
                width: w * 0.742,
                height: h * 0.215,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: resourceButtonKey,
                    onTap: onResourcesTap,
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      children: <Widget>[
                        for (final GameResourceType type
                            in GameResourceType.values)
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: _TopResourceChip(
                                    type: type,
                                    amount: resources.amountOf(type),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // 4. Far-Left Warm Gold Store / Bullion Plate
              Positioned(
                left: w * 0.028,
                top: h * 0.495,
                width: w * 0.228,
                height: h * 0.345,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('hud_bullion_store_button'),
                    onTap: onStoreTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Image.asset(
                              GameAssets.hudBullion,
                              width: 16,
                              height: 16,
                              errorBuilder:
                                  (BuildContext _, Object _, StackTrace? _) =>
                                      const Icon(
                                LucideIcons.gem,
                                size: 15,
                                color: Color(0xFF2B1800),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  isArabic ? 'متجر' : 'Store',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: const Color(0xFFFFF8E1),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 10,
                                        height: 1.0,
                                        shadows: const <Shadow>[
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                ),
                                Text(
                                  NumberFormatter.compact(bullion),
                                  style: AppTypography.tabular(
                                    Theme.of(context)
                                        .textTheme
                                        .labelSmall!
                                        .copyWith(
                                          color: const Color(0xFF1F1200),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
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
                ),
              ),

              // 5. Center Winged Royal Sapphire Combat Power Shield
              Positioned(
                left: w * 0.382,
                top: h * 0.425,
                width: w * 0.236,
                height: h * 0.465,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('hud_power_crest'),
                    onTap: onPowerTap,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              isArabic
                                  ? 'القوة ${NumberFormatter.compact(powerScore)}'
                                  : 'Power ${NumberFormatter.compact(powerScore)}',
                              style: AppTypography.tabular(
                                Theme.of(context)
                                    .textTheme
                                    .titleSmall!
                                    .copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                      shadows: const <Shadow>[
                                        Shadow(
                                          color: Colors.black87,
                                          blurRadius: 4,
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
              ),

              // 6. Far-Right Commander Avatar Frame (portrait -> Profile)
              Positioned(
                left: w * 0.818,
                top: h * 0.055,
                width: w * 0.156,
                height: h * 0.560,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('hud_profile_crest'),
                    onTap: onProfileTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        // Portrait seated cleanly inside the beveled gold square
                        Positioned(
                          left: w * 0.011,
                          right: w * 0.011,
                          top: h * 0.048,
                          bottom: h * 0.042,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                Image.asset(
                                  avatar.assetPath ?? GameAssets.hudExecAvatar,
                                  fit: BoxFit.cover,
                                  alignment: Alignment.topCenter,
                                  filterQuality: FilterQuality.medium,
                                  errorBuilder: (
                                    BuildContext _,
                                    Object _,
                                    StackTrace? _,
                                  ) =>
                                      ColoredBox(
                                    color: AppColors.hudPanelElevated,
                                    child: Icon(
                                      avatar.icon,
                                      color: avatar.accentColor,
                                      size: 22,
                                    ),
                                  ),
                                ),
                                // Slim XP progress line at bottom edge of portrait
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: 3,
                                  child: ColoredBox(
                                    color: Colors.black54,
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: xpProgress,
                                      child: const ColoredBox(
                                        color: Color(0xFF38BDF8),
                                      ),
                                    ),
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

              // 7. VIP Button mounted directly in the nameplate tab under Commander Avatar
              Positioned(
                left: w * 0.822,
                top: h * 0.616,
                width: w * 0.148,
                height: h * 0.160,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('hud_vip_crest'),
                    onTap: onVipTap,
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'VIP $vipLevel',
                                style: AppTypography.tabular(
                                  Theme.of(context)
                                      .textTheme
                                      .labelSmall!
                                      .copyWith(
                                        color: AppColors.goldBright,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 10.5,
                                        shadows: const <Shadow>[
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (showDailyVipBadge)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.statusDanger,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
            width: 13,
            height: 13,
            errorBuilder: (BuildContext _, Object _, StackTrace? _) => Icon(
              type.icon,
              size: 12,
              color: type.accentColor,
            ),
          )
        else
          Icon(type.icon, size: 12, color: type.accentColor),
        const SizedBox(width: 3),
        Text(
          NumberFormatter.compact(amount),
          style: AppTypography.tabular(
            Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
          ),
        ),
      ],
    );
  }
}
