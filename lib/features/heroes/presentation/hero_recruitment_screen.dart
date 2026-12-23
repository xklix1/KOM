import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HeroRecruitmentScreen extends ConsumerStatefulWidget {
  const HeroRecruitmentScreen({super.key});

  static const int singleBullionCost = 1000;
  static const int tenDrawBullionCost = 9000;

  @override
  ConsumerState<HeroRecruitmentScreen> createState() =>
      _HeroRecruitmentScreenState();
}

class _HeroRecruitmentScreenState extends ConsumerState<HeroRecruitmentScreen> {
  Timer? _cooldownTicker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final HeroesState current = ref.read(heroControllerProvider);
      if (current.heroes.isEmpty && !current.isLoading) {
        unawaited(ref.read(heroControllerProvider.notifier).initializeHeroes());
      }
    });
    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final HeroesState heroState = ref.read(heroControllerProvider);
      if (!heroState.freeSummonReady &&
          heroState.nextFreeHeroSummonAt != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _cooldownTicker?.cancel();
    _cooldownTicker = null;
    super.dispose();
  }

  Future<void> _executeDraw(String mode, bool isArabic) async {
    SoundService.play(KomSfx.click);
    final HeroSummonResult? result =
        await ref.read(heroControllerProvider.notifier).summonHeroBox(mode);
    if (!mounted || result == null) {
      return;
    }
    await _showRewardRevealDialog(result, isArabic);
  }

  Future<void> _showRewardRevealDialog(
    HeroSummonResult result,
    bool isArabic,
  ) async {
    final List<HeroSummonEntry> draws = result.effectiveDraws;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        final TextTheme textTheme = Theme.of(dialogContext).textTheme;
        return Dialog(
          key: const Key('hero_recruit_reward_dialog'),
          backgroundColor: AppColors.hudPanelElevated,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.cardRadius,
            side: BorderSide(color: AppColors.goldPrimary, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 540),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.sparkles,
                        color: AppColors.goldBright,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          draws.length > 1
                              ? (isArabic
                                  ? 'نتائج التجنيد (${draws.length} سحبات)'
                                  : 'Recruitment Results (${draws.length}x)')
                              : (result.unlockedNewHero
                                  ? (isArabic
                                      ? 'بطل جديد منضم للقيادة!'
                                      : 'New Hero Unlocked!')
                                  : (isArabic
                                      ? 'مكافأة تجنيد الأبطال'
                                      : 'Hero Recruitment Reward')),
                          style: textTheme.titleMedium?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Flexible(
                    child: SingleChildScrollView(
                      child: draws.length == 1
                          ? _SingleDrawCard(
                              entry: draws.first,
                              isArabic: isArabic,
                            )
                          : Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              alignment: WrapAlignment.center,
                              children: <Widget>[
                                for (int idx = 0; idx < draws.length; idx++)
                                  TweenAnimationBuilder<double>(
                                    key: ValueKey<String>('draw_card_$idx'),
                                    tween: Tween<double>(begin: 0.0, end: 1.0),
                                    duration: Duration(
                                      milliseconds: 260 + (idx * 75),
                                    ),
                                    curve: Curves.easeOutBack,
                                    builder: (BuildContext _, double v, Widget? child) {
                                      return Transform.translate(
                                        offset: Offset(0, (1.0 - v) * 20.0),
                                        child: Transform.scale(
                                          scale: 0.65 + (v * 0.35),
                                          child: Opacity(
                                            opacity: v.clamp(0.0, 1.0),
                                            child: child,
                                          ),
                                        ),
                                      );
                                    },
                                    child: _MultiDrawMiniCard(
                                      entry: draws[idx],
                                      isArabic: isArabic,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  KomPanelCard(
                    padding: AppSpacing.compactPadding,
                    borderColor: AppColors.borderGoldDark,
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 4,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        if (result.heroShardsGranted > 0)
                          _RewardPill(
                            icon: LucideIcons.sparkles,
                            label: isArabic
                                ? '+${result.heroShardsGranted} شظايا أبطال'
                                : '+${result.heroShardsGranted} Hero Shards',
                            color: AppColors.goldBright,
                          ),
                        if (result.genericShardsGranted > 0)
                          _RewardPill(
                            icon: LucideIcons.star,
                            label: isArabic
                                ? '+${result.genericShardsGranted} شظايا عامة'
                                : '+${result.genericShardsGranted} Generic',
                            color: AppColors.neonTechAccent,
                          ),
                        if (result.xpBooksSmallGranted > 0 ||
                            result.xpBooksLargeGranted > 0)
                          _RewardPill(
                            icon: LucideIcons.bookOpen,
                            label: isArabic
                                ? '+${result.xpBooksSmallGranted + result.xpBooksLargeGranted} كتب خبرة'
                                : '+${result.xpBooksSmallGranted + result.xpBooksLargeGranted} XP Books',
                            color: AppColors.statusSuccess,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  KomPrimaryButton(
                    key: const Key('hero_recruit_dialog_close'),
                    label: isArabic ? 'استلام وإغلاق' : 'Claim & Close',
                    icon: LucideIcons.check,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final HeroesState heroState = ref.watch(heroControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final int bullion = hqState.profile?.bullion ?? 0;
    final int keys = heroState.recruitTickets;
    final DateTime? nextFree = heroState.nextFreeHeroSummonAt;
    final bool freeReady = heroState.freeSummonReady ||
        (nextFree != null && !nextFree.toUtc().isAfter(serverNowUtc));
    final Duration freeRemaining = (!freeReady && nextFree != null)
        ? nextFree.toUtc().difference(serverNowUtc)
        : Duration.zero;

    final bool canSingleKey = keys >= 1;
    final bool canSingleBullion =
        bullion >= HeroRecruitmentScreen.singleBullionCost;
    final bool canTenKey = keys >= 10;
    final bool canTenBullion =
        bullion >= HeroRecruitmentScreen.tenDrawBullionCost;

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
              // 1. Dedicated Blank AAA Hero Summon Command Altar Template
              Image.asset(
                'assets/images/ui/hero_summon_template.jpg',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101D)),
              ),

              // 2. Top-Left Hall Shortcut + Refresh
              Positioned(
                left: w * 0.02,
                top: h * 0.014,
                height: h * 0.060,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextButton.icon(
                      key: const Key('hero_recruit_open_hall_button'),
                      onPressed: () {
                        final GoRouter? router = GoRouter.maybeOf(context);
                        router?.push('/heroes');
                      },
                      icon: const Icon(
                        LucideIcons.users,
                        size: 15,
                        color: AppColors.goldBright,
                      ),
                      label: Text(
                        isArabic ? 'الأبطال' : 'Hall',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isArabic ? 'تحديث' : 'Refresh',
                      onPressed: heroState.isLoading
                          ? null
                          : () => unawaited(
                                ref
                                    .read(heroControllerProvider.notifier)
                                    .initializeHeroes(),
                              ),
                      icon: const Icon(
                        LucideIcons.refreshCw,
                        size: 17,
                        color: Color(0xFFFFE59A),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Top Banner Title
              Positioned(
                left: w * 0.24,
                right: w * 0.20,
                top: h * 0.014,
                height: h * 0.058,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isArabic ? 'قاعدة تجنيد الأبطال' : 'Hero Recruitment Base',
                      style: const TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 19,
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

              // 4. Top-Right Back Arrow (inside painted square plate)
              Positioned(
                left: w * 0.858,
                top: h * 0.016,
                width: w * 0.120,
                height: h * 0.062,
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

              // 5. Scrollable Command Chamber Content (above bottom summon console)
              Positioned(
                left: w * 0.045,
                right: w * 0.045,
                top: h * 0.115,
                bottom: h * 0.195,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  children: <Widget>[
            if (heroState.isOffline) ...<Widget>[
              const KomOfflineBanner(),
              const SizedBox(height: AppSpacing.xs),
            ],
            if (heroState.errorMessage != null ||
                heroState.feedbackMessage != null) ...<Widget>[
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: heroState.errorMessage != null
                    ? AppColors.statusDanger
                    : AppColors.statusSuccess,
                startAccentColor: heroState.errorMessage != null
                    ? AppColors.statusDanger
                    : AppColors.statusSuccess,
                child: Text(
                  heroState.errorMessage ?? heroState.feedbackMessage!,
                  style: textTheme.labelMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],

            // Balance Strip: Keys + Bullion + Generic Shards
            KomPanelCard(
              key: const Key('hero_recruit_balance_card'),
              borderColor: AppColors.goldPrimary,
              startAccentColor: AppColors.goldBright,
              padding: AppSpacing.compactPadding,
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                children: <Widget>[
                  _BalanceChip(
                    key: const Key('hero_recruit_keys_count'),
                    icon: LucideIcons.keyRound,
                    color: AppColors.neonTechAccent,
                    label: isArabic ? 'مفاتيح التجنيد' : 'Recruit Keys',
                    value: NumberFormatter.full(keys),
                  ),
                  _BalanceChip(
                    key: const Key('hero_recruit_bullion_count'),
                    icon: LucideIcons.gem,
                    color: AppColors.goldBright,
                    label: isArabic ? 'السبائك' : 'Bullion',
                    value: NumberFormatter.compact(bullion),
                  ),
                  _BalanceChip(
                    icon: LucideIcons.sparkles,
                    color: AppColors.statusSuccess,
                    label: isArabic ? 'شظايا عامة' : 'Generic Shards',
                    value: NumberFormatter.full(heroState.genericShards),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Featured 8 Heroes Showcase Banner
            KomPanelCard(
              borderColor: AppColors.borderGoldDark,
              padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.crown,
                        color: AppColors.goldBright,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'قادة الإمبراطورية المتاحون للسحب (8 أبطال)'
                              : 'Featured Commanders Pool (8 Heroes)',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isArabic
                        ? 'كل سحب قد يمنحك بطلاً كاملاً مباشرة أو شظايا لفتح الأبطال وترقية نجومهم، مع ضمان بطل كامل أو +10 شظايا في سحب ×10.'
                        : 'Each draw can grant a Full Hero directly or Hero Shards for unlocking & starring up. 10x Draw guarantees a Full Hero or 10+ Shards.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: HeroCatalog.heroes.length,
                      separatorBuilder: (BuildContext _, int _) =>
                          const SizedBox(width: AppSpacing.xs),
                      itemBuilder: (BuildContext context, int index) {
                        final HeroDefinition def = HeroCatalog.heroes[index];
                        final PlayerHero? owned =
                            heroState.heroByKey(def.heroKey);
                        final bool unlocked = owned?.isUnlocked ?? false;
                        return SizedBox(
                          width: 68,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              HeroPortraitAvatar(
                                heroKey: def.heroKey,
                                size: 54,
                                isLocked: !unlocked,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isArabic ? def.nameAr : def.nameEn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: unlocked
                                      ? AppColors.goldBright
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Card 1: Free Daily Draw
            KomPanelCard(
              key: const Key('hero_recruit_free_card'),
              borderColor:
                  freeReady ? AppColors.statusSuccess : AppColors.borderGoldDark,
              startAccentColor: AppColors.statusSuccess,
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.gift,
                        color: AppColors.statusSuccess,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'السحب اليومي المجاني'
                              : 'Free Daily Recruitment',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (freeReady
                                  ? AppColors.statusSuccess
                                  : AppColors.textSecondary)
                              .withValues(alpha: 0.18),
                          borderRadius: AppRadii.chipRadius,
                        ),
                        child: Text(
                          freeReady
                              ? (isArabic ? 'جاهز الآن' : 'Ready')
                              : _formatDuration(freeRemaining),
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: freeReady
                                  ? AppColors.statusSuccess
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic
                        ? 'احصل على سحب مجاني واحد كل 24 ساعة لاستكشاف الأبطال والشظايا.'
                        : 'Claim 1 free recruitment draw every 24 hours.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  KomPrimaryButton(
                    key: const Key('hero_recruit_free_button'),
                    label: freeReady
                        ? (isArabic ? 'سحب مجاني ×1' : 'Free Draw x1')
                        : (isArabic
                            ? 'متاح بعد ${_formatDuration(freeRemaining)}'
                            : 'Ready in ${_formatDuration(freeRemaining)}'),
                    icon: LucideIcons.sparkles,
                    onPressed: freeReady && !heroState.isMutating
                        ? () => unawaited(_executeDraw('free_daily', isArabic))
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Card 2: Single Recruitment x1 (1 Key OR 1,000 Bullion)
            KomPanelCard(
              key: const Key('hero_recruit_single_card'),
              borderColor: AppColors.goldPrimary,
              startAccentColor: AppColors.goldBright,
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.keyRound,
                        color: AppColors.goldBright,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isArabic ? 'سحب فردي ×1' : 'Single Draw x1',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        isArabic
                            ? '1 مفتاح أو 1,000 سبيكة'
                            : '1 Key or 1,000 Bullion',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      KomSecondaryButton(
                        key: const Key('hero_recruit_1x_key_button'),
                        label: isArabic
                            ? 'سحب بمفتاح (1)'
                            : 'Draw w/ Key (1)',
                        icon: LucideIcons.keyRound,
                        onPressed: canSingleKey && !heroState.isMutating
                            ? () => unawaited(_executeDraw('ticket', isArabic))
                            : null,
                      ),
                      KomPrimaryButton(
                        key: const Key('hero_recruit_1x_bullion_button'),
                        label: isArabic
                            ? 'سحب ×1 (1,000 سبيكة)'
                            : 'Draw x1 (1,000)',
                        icon: LucideIcons.gem,
                        onPressed: canSingleBullion && !heroState.isMutating
                            ? () =>
                                unawaited(_executeDraw('bullion', isArabic))
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Card 3: 10x Elite Recruitment (10 Keys OR 9,000 Bullion — Guaranteed Hero/Shards)
            KomPanelCard(
              key: const Key('hero_recruit_ten_card'),
              borderColor: AppColors.neonTechAccent,
              startAccentColor: AppColors.neonTechAccent,
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.flame,
                        color: AppColors.neonTechAccent,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'سحب ملكي ×10 (خصم 10%)'
                              : 'Royal 10x Draw (10% Off)',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.neonTechAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldBright.withValues(alpha: 0.18),
                          borderRadius: AppRadii.chipRadius,
                        ),
                        child: Text(
                          isArabic ? 'ضمان بطل/شظايا' : 'Guaranteed',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic
                        ? '10 سحبات متتالية بسعر 9,000 سبيكة أو 10 مفاتيح تجنيد، مع ضمان فتح بطل كامل أو +10 شظايا إضافية.'
                        : '10 consecutive draws for 9,000 Bullion or 10 Recruitment Keys, guaranteeing a Full Hero unlock or 10+ bonus shards.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      KomSecondaryButton(
                        key: const Key('hero_recruit_10x_key_button'),
                        label: isArabic
                            ? 'سحب ×10 (10 مفاتيح)'
                            : 'Draw x10 (10 Keys)',
                        icon: LucideIcons.keyRound,
                        onPressed: canTenKey && !heroState.isMutating
                            ? () =>
                                unawaited(_executeDraw('ticket_10', isArabic))
                            : null,
                      ),
                      KomPrimaryButton(
                        key: const Key('hero_recruit_10x_bullion_button'),
                        label: isArabic
                            ? 'سحب ×10 (9,000 سبيكة)'
                            : 'Draw x10 (9,000)',
                        icon: LucideIcons.gem,
                        onPressed: canTenBullion && !heroState.isMutating
                            ? () =>
                                unawaited(_executeDraw('bullion_10', isArabic))
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
                  ],
                ),
              ),

              // 6A. Bottom-Left Painted Cyan Summon Plate: Quick 1x Summon
              Positioned(
                left: w * 0.068,
                top: h * 0.862,
                width: w * 0.405,
                height: h * 0.082,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: heroState.isMutating
                        ? null
                        : (freeReady
                            ? () => unawaited(_executeDraw('free', isArabic))
                            : (canSingleKey
                                ? () =>
                                    unawaited(_executeDraw('ticket', isArabic))
                                : (canSingleBullion
                                    ? () => unawaited(
                                          _executeDraw('bullion', isArabic),
                                        )
                                    : null))),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          freeReady
                              ? (isArabic ? 'استدعاء مجاني ×1' : 'Free Summon x1')
                              : (canSingleKey
                                  ? (isArabic ? 'استدعاء ×1 (مفتاح)' : 'Summon x1 (Key)')
                                  : (isArabic ? 'استدعاء ×1 (1,000)' : 'Summon x1 (1K)')),
                          style: const TextStyle(
                            color: Color(0xFFE0F7FF),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            shadows: <Shadow>[
                              Shadow(color: Colors.black87, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 6B. Bottom-Right Painted Gold Summon Plate: Quick 10x Summon
              Positioned(
                left: w * 0.525,
                top: h * 0.862,
                width: w * 0.405,
                height: h * 0.082,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: heroState.isMutating
                        ? null
                        : (canTenKey
                            ? () =>
                                unawaited(_executeDraw('ticket_10', isArabic))
                            : (canTenBullion
                                ? () => unawaited(
                                      _executeDraw('bullion_10', isArabic),
                                    )
                                : null)),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          canTenKey
                              ? (isArabic ? 'استدعاء ×10 (10 مفاتيح)' : 'Summon x10 (Keys)')
                              : (isArabic ? 'استدعاء ملكي ×10' : 'Royal Summon x10'),
                          style: const TextStyle(
                            color: Color(0xFF1F1200),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final int total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final int hours = total ~/ 3600;
    final int minutes = (total % 3600) ~/ 60;
    final int seconds = total % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}

class _BalanceChip extends StatelessWidget {
  const _BalanceChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
            Text(
              value,
              style: AppTypography.tabular(
                textTheme.labelLarge!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SingleDrawCard extends StatelessWidget {
  const _SingleDrawCard({
    required this.entry,
    required this.isArabic,
  });

  final HeroSummonEntry entry;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        HeroPortraitAvatar(
          heroKey: entry.heroKey,
          size: 96,
          isLocked: false,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          isArabic ? entry.heroNameAr : entry.heroNameEn,
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: (entry.unlockedNewHero
                    ? AppColors.goldBright
                    : AppColors.neonTechAccent)
                .withValues(alpha: 0.18),
            borderRadius: AppRadii.pillRadius,
          ),
          child: Text(
            entry.unlockedNewHero
                ? (isArabic ? 'بطل كامل!' : 'Full Hero!')
                : (isArabic
                    ? '+${entry.heroShardsGranted} شظية بطل'
                    : '+${entry.heroShardsGranted} Hero Shards'),
            style: textTheme.labelMedium?.copyWith(
              color: entry.unlockedNewHero
                  ? AppColors.goldBright
                  : AppColors.neonTechAccent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _MultiDrawMiniCard extends StatelessWidget {
  const _MultiDrawMiniCard({
    required this.entry,
    required this.isArabic,
  });

  final HeroSummonEntry entry;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      width: 78,
      padding: const EdgeInsetsDirectional.all(6),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: entry.unlockedNewHero
              ? AppColors.goldBright
              : AppColors.borderGoldDark,
          width: entry.unlockedNewHero ? 1.4 : 0.8,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          HeroPortraitAvatar(
            heroKey: entry.heroKey,
            size: 46,
            isLocked: false,
          ),
          const SizedBox(height: 4),
          Text(
            isArabic ? entry.heroNameAr : entry.heroNameEn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(
              fontSize: 9.5,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            entry.unlockedNewHero
                ? (isArabic ? 'بطل!' : 'HERO!')
                : '+${entry.heroShardsGranted}',
            style: AppTypography.tabular(
              textTheme.labelSmall!.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: entry.unlockedNewHero
                    ? AppColors.goldBright
                    : AppColors.neonTechAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardPill extends StatelessWidget {
  const _RewardPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}
