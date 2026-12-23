import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class VipScreen extends ConsumerStatefulWidget {
  const VipScreen({super.key});

  @override
  ConsumerState<VipScreen> createState() => _VipScreenState();
}

class _VipScreenState extends ConsumerState<VipScreen> {
  int? _previewTierLevel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      unawaited(
        ref.read(vipControllerProvider.notifier).initializeVip(
              fallbackProfile: profile,
            ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final VipState vipState = ref.watch(vipControllerProvider);
    final PlayerProfile? liveProfile = vipState.profile ??
        ref.watch(hqControllerProvider).profile ??
        ref.watch(bootControllerProvider).playerProfile;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final int currentLevel = liveProfile?.vipLevel ?? vipState.vipLevel;
    final int currentPoints = liveProfile?.vipPoints ?? vipState.vipPoints;
    final int streak = liveProfile?.vipLoginStreak ?? vipState.loginStreak;
    final int bullion = liveProfile?.bullion ?? 0;
    final List<VipTierConfig> tiers =
        vipState.tiers.isEmpty ? VipCatalog.defaultTiers : vipState.tiers;

    final VipTierConfig currentTier =
        VipCatalog.tierFor(currentLevel, tiers: tiers);
    final VipTierConfig? nextTier =
        VipCatalog.nextTierFor(currentLevel, tiers: tiers);

    final int inspectedLevel =
        (_previewTierLevel ?? currentLevel).clamp(1, VipCatalog.maxVipLevel);
    final VipTierConfig inspectedTier =
        VipCatalog.tierFor(inspectedLevel, tiers: tiers);

    final double progressToNext = nextTier == null
        ? 1.0
        : ((currentPoints - currentTier.requiredPoints) /
                ((nextTier.requiredPoints - currentTier.requiredPoints)
                    .clamp(1, 1 << 30)))
            .clamp(0.0, 1.0);

    final bool canClaimLogin = vipState.canClaimDailyLogin;
    final bool canClaimChest = vipState.canClaimDailyChest;
    final String chestSpeedupName = isArabic
        ? BagCatalog.byKey(currentTier.dailyChestSpeedupKey).nameAr
        : BagCatalog.byKey(currentTier.dailyChestSpeedupKey).nameEn;

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Clean Full-Height Blank AAA Vault Template (NO peeking top tabs or bottom plates)
              Image.asset(
                'assets/images/ui/vault_clean_template.jpg',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101D)),
              ),

              // 2. Top Banner Title
              Positioned(
                left: 0.16 * w,
                right: 0.16 * w,
                top: 0.014 * h,
                height: 0.058 * h,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isArabic ? 'القاعة الملكية VIP' : 'Royal VIP Hall',
                      style: const TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Top-Right Back Arrow
              Positioned(
                left: 0.862 * w,
                top: 0.016 * h,
                width: 0.120 * w,
                height: 0.056 * h,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(10),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFFE59A),
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Full-Height Scrollable VIP Vault Content
              Positioned(
                left: 0.058 * w,
                right: 0.058 * w,
                top: 0.152 * h,
                bottom: 0.040 * h,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  children: <Widget>[
            if (vipState.feedbackMessage != null) ...<Widget>[
              KomPanelCard(
                borderColor: AppColors.statusSuccess,
                startAccentColor: AppColors.statusSuccess,
                padding: AppSpacing.compactPadding,
                child: Text(
                  vipState.feedbackMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusSuccess,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            if (vipState.errorMessage != null) ...<Widget>[
              KomPanelCard(
                borderColor: AppColors.statusDanger,
                startAccentColor: AppColors.statusDanger,
                padding: AppSpacing.compactPadding,
                child: Text(
                  vipState.errorMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusDanger,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],

            // 1. Royal VIP Crest & Progress Card
            KomPanelCard(
              borderColor: AppColors.goldBright,
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: <Color>[
                              Color(0xFFFFD875),
                              Color(0xFFC47A18),
                            ],
                          ),
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(
                            color: AppColors.goldBright,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              LucideIcons.crown,
                              size: 18,
                              color: Color(0xFF1A1104),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'VIP $currentLevel',
                              style: AppTypography.tabular(
                                textTheme.titleMedium!.copyWith(
                                  color: const Color(0xFF1A1104),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              nextTier == null
                                  ? (isArabic
                                      ? 'المستوى الأقصى VIP 15'
                                      : 'Max Tier VIP 15 Reached')
                                  : (isArabic
                                      ? 'المتبقي لـ VIP ${nextTier.vipLevel}: ${NumberFormatter.full((nextTier.requiredPoints - currentPoints).clamp(0, 1 << 30))} نقطة'
                                      : 'Next VIP ${nextTier.vipLevel}: ${NumberFormatter.full((nextTier.requiredPoints - currentPoints).clamp(0, 1 << 30))} pts left'),
                              style: AppTypography.tabular(
                                textTheme.labelMedium!.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: AppRadii.pillRadius,
                              child: LinearProgressIndicator(
                                value: progressToNext,
                                minHeight: 9,
                                backgroundColor: AppColors.bgNightSky,
                                color: AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${NumberFormatter.full(currentPoints)}${nextTier != null ? ' / ${NumberFormatter.full(nextTier.requiredPoints)}' : ''}',
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 2. Daily Login Streak Card
            KomPanelCard(
              borderColor: canClaimLogin
                  ? AppColors.statusSuccess
                  : AppColors.borderGoldDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.calendarCheck,
                        color: AppColors.goldBright,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'سلسلة الدخول اليومي (يوم $streak)'
                              : 'Daily Login Streak (Day $streak)',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                      Text(
                        isArabic
                            ? '+${VipCatalog.dailyLoginPointsForStreak(streak + (canClaimLogin ? 1 : 0))} نقطة'
                            : '+${VipCatalog.dailyLoginPointsForStreak(streak + (canClaimLogin ? 1 : 0))} pts',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: AppColors.statusSuccess,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (int day = 1; day <= 7; day++) ...<Widget>[
                          if (day > 1) const SizedBox(width: 6),
                          _StreakDayChip(
                            day: day,
                            points: VipCatalog.dailyLoginPointsForStreak(day),
                            completed: streak >= day,
                            isCurrentNext:
                                canClaimLogin && (streak % 7) + 1 == day,
                            isArabic: isArabic,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  KomPrimaryButton(
                    key: const Key('vip_claim_daily_login_button'),
                    label: canClaimLogin
                        ? (isArabic
                            ? 'استلام نقاط الدخول اليومي'
                            : 'Claim Daily VIP Points')
                        : (isArabic
                            ? 'تم الاستلام اليوم'
                            : 'Claimed Today'),
                    icon: canClaimLogin
                        ? LucideIcons.sparkles
                        : LucideIcons.circleCheck,
                    isExpanded: true,
                    onPressed: canClaimLogin && !vipState.isMutating
                        ? () => unawaited(
                              ref
                                  .read(vipControllerProvider.notifier)
                                  .claimDailyLogin(),
                            )
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 3. Daily VIP Chest Card
            KomPanelCard(
              borderColor: canClaimChest
                  ? AppColors.goldBright
                  : AppColors.borderGoldDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.gift,
                        color: AppColors.goldBright,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'صندوق VIP $currentLevel اليومي'
                              : 'VIP $currentLevel Daily Chest',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic
                        ? 'المحتوى: ${NumberFormatter.compact(currentTier.dailyChestCash)} كاش + ${currentTier.dailyChestBullion} سبائك + $chestSpeedupName ×${currentTier.dailyChestSpeedupQty}'
                        : 'Contents: ${NumberFormatter.compact(currentTier.dailyChestCash)} Cash + ${currentTier.dailyChestBullion} Bullion + $chestSpeedupName x${currentTier.dailyChestSpeedupQty}',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  KomPrimaryButton(
                    key: const Key('vip_claim_daily_chest_button'),
                    label: canClaimChest
                        ? (isArabic
                            ? 'استلام الصندوق اليومي'
                            : 'Claim Daily Chest')
                        : (isArabic
                            ? 'تم فتح صندوق اليوم'
                            : 'Daily Chest Opened'),
                    icon: canClaimChest
                        ? LucideIcons.packageOpen
                        : LucideIcons.circleCheck,
                    isExpanded: true,
                    onPressed: canClaimChest && !vipState.isMutating
                        ? () => unawaited(
                              ref
                                  .read(vipControllerProvider.notifier)
                                  .claimDailyChest(),
                            )
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 4. Buy VIP Points with Bullion
            KomPanelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.gem,
                        color: AppColors.goldBright,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'ترقية نقاط VIP بالسبائك'
                              : 'Boost VIP Points with Bullion',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                      Text(
                        NumberFormatter.full(bullion),
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: <Widget>[
                      for (final int pack
                          in VipCatalog.supportedBullionPacks) ...<Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 3,
                            ),
                            child: KomSecondaryButton(
                              key: Key('vip_buy_pack_$pack'),
                              label: '+$pack',
                              onPressed: bullion >= pack && !vipState.isMutating
                                  ? () async {
                                      final bool ok =
                                          await showBullionSpeedupConfirmDialog(
                                        context,
                                        isArabic: isArabic,
                                        dialogTitle: isArabic
                                            ? 'تأكيد شراء نقاط VIP'
                                            : 'Confirm VIP Purchase',
                                        actionTitle: isArabic
                                            ? 'شراء +$pack نقطة VIP لترقية مستوى العضوية.'
                                            : 'Purchase +$pack VIP points.',
                                        bullionCost: pack,
                                        bullionBalance: bullion,
                                      );
                                      if (ok && mounted) {
                                        unawaited(
                                          ref
                                              .read(
                                                vipControllerProvider.notifier,
                                              )
                                              .buyVipPoints(pack),
                                        );
                                      }
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // 5. VIP 1-15 Perk Explorer
            KomPanelCard(
              borderColor: AppColors.neonTechAccent.withValues(alpha: 0.65),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isArabic
                        ? 'مزايا مستويات VIP (من 1 إلى 15)'
                        : 'VIP Tier Perks (Levels 1–15)',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.neonTechAccent,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final VipTierConfig t in tiers)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: InkWell(
                              key: Key('vip_tier_tab_${t.vipLevel}'),
                              onTap: () => setState(
                                () => _previewTierLevel = t.vipLevel,
                              ),
                              borderRadius: AppRadii.pillRadius,
                              child: Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: inspectedLevel == t.vipLevel
                                      ? AppColors.goldBright
                                      : (t.vipLevel == currentLevel
                                          ? AppColors.goldPrimary
                                              .withValues(alpha: 0.25)
                                          : AppColors.bgNightSky),
                                  borderRadius: AppRadii.pillRadius,
                                  border: Border.all(
                                    color: inspectedLevel == t.vipLevel
                                        ? AppColors.goldBright
                                        : AppColors.borderGoldDark,
                                  ),
                                ),
                                child: Text(
                                  'VIP ${t.vipLevel}',
                                  style: AppTypography.tabular(
                                    textTheme.labelMedium!.copyWith(
                                      color: inspectedLevel == t.vipLevel
                                          ? AppColors.bgNightSky
                                          : AppColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _VipPerkRow(
                    icon: LucideIcons.hammer,
                    label: isArabic ? 'سرعة البناء والتطوير' : 'Build Speed',
                    value:
                        '+${(inspectedTier.buildSpeedBps / 100).toStringAsFixed(0)}%',
                  ),
                  _VipPerkRow(
                    icon: LucideIcons.pickaxe,
                    label: isArabic ? 'سرعة جمع الموارد' : 'Gather Speed',
                    value:
                        '+${(inspectedTier.gatherSpeedBps / 100).toStringAsFixed(0)}%',
                  ),
                  _VipPerkRow(
                    icon: LucideIcons.trendingUp,
                    label: isArabic ? 'إنتاج المدينة' : 'Resource Production',
                    value:
                        '+${(inspectedTier.resourceProdBps / 100).toStringAsFixed(0)}%',
                  ),
                  _VipPerkRow(
                    icon: LucideIcons.zap,
                    label: isArabic
                        ? 'حد الإنهاء المجاني للبناء'
                        : 'Free Build Finish Threshold',
                    value: isArabic
                        ? '${inspectedTier.freeSpeedupMinutes} دقيقة'
                        : '${inspectedTier.freeSpeedupMinutes}m',
                  ),
                  _VipPerkRow(
                    icon: LucideIcons.swords,
                    label:
                        isArabic ? 'مسيرات قتالية إضافية' : 'Extra March Slots',
                    value: '+${inspectedTier.extraMarchSlots}',
                  ),
                ],
              ),
            ),
                  ],
                ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}

class _StreakDayChip extends StatelessWidget {
  const _StreakDayChip({
    required this.day,
    required this.points,
    required this.completed,
    required this.isCurrentNext,
    required this.isArabic,
  });

  final int day;
  final int points;
  final bool completed;
  final bool isCurrentNext;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final Color border = isCurrentNext
        ? AppColors.statusSuccess
        : (completed ? AppColors.goldBright : AppColors.borderGoldDark);
    return Container(
      width: 66,
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: isCurrentNext
            ? AppColors.statusSuccess.withValues(alpha: 0.16)
            : (completed
                ? AppColors.goldPrimary.withValues(alpha: 0.15)
                : AppColors.bgNightSky),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: border, width: isCurrentNext ? 1.5 : 1.0),
      ),
      child: Column(
        children: <Widget>[
          Text(
            isArabic ? 'يوم $day' : 'Day $day',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: 4),
          Icon(
            completed ? LucideIcons.circleCheck : LucideIcons.star,
            size: 16,
            color: completed ? AppColors.goldBright : AppColors.textSecondary,
          ),
          const SizedBox(height: 4),
          Text(
            '+$points',
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VipPerkRow extends StatelessWidget {
  const _VipPerkRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: AppColors.goldBright),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(
                color: AppColors.neonTechAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
