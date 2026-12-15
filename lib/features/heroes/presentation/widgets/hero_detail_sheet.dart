import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_bulk_xp_dialog.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_living_stage.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HeroDetailSheet extends ConsumerStatefulWidget {
  const HeroDetailSheet({
    required this.heroKey,
    this.isFullScreen = false,
    super.key,
  });

  final String heroKey;
  final bool isFullScreen;

  static Future<void> show(
    BuildContext context, {
    required String heroKey,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (BuildContext _) => Scaffold(
          backgroundColor: const Color(0xFF0A0E17),
          body: HeroDetailSheet(heroKey: heroKey, isFullScreen: true),
        ),
      ),
    );
  }

  @override
  ConsumerState<HeroDetailSheet> createState() => _HeroDetailSheetState();
}

class _HeroDetailSheetState extends ConsumerState<HeroDetailSheet> {
  late String _activeHeroKey;
  bool _showcaseCleanMode = false;
  int _selectedSectionMode = 0; // 0: stats, 1: skills, 2: garrison, 3: shards
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _statsSectionKey = GlobalKey();
  final GlobalKey _promoteSectionKey = GlobalKey();
  final GlobalKey _garrisonSectionKey = GlobalKey();
  final GlobalKey _skillsSectionKey = GlobalKey();

  void _selectAndScrollSection(int mode) {
    setState(() => _selectedSectionMode = mode);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void initState() {
    super.initState();
    _activeHeroKey = widget.heroKey;
  }

  @override
  void didUpdateWidget(covariant HeroDetailSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.heroKey != widget.heroKey) {
      _activeHeroKey = widget.heroKey;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _showLoreDialog(
    BuildContext context, {
    required HeroDefinition def,
    required bool isArabic,
  }) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dlgCtx) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.cardRadius,
            side: BorderSide(color: AppColors.borderGoldDark),
          ),
          title: Text(
            isArabic ? def.nameAr : def.nameEn,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: AppColors.goldBright),
          ),
          content: Text(
            isArabic ? def.loreAr : def.loreEn,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: Text(isArabic ? 'إغلاق' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  int _computeHeroPower(PlayerHero hero) {
    final int base = 12000 +
        (hero.level * 18500) +
        (hero.stars * 45000) +
        (hero.definition.rarity.index * 28000);
    return hero.isUnlocked ? base : 0;
  }

  @override
  Widget build(BuildContext context) {
    final HeroesState heroState = ref.watch(heroControllerProvider);
    final PlayerHero hero = heroState.heroByKey(_activeHeroKey) ??
        PlayerHero(
          heroKey: _activeHeroKey,
          isUnlocked: HeroCatalog.byKey(_activeHeroKey).isStarter,
        );
    final HeroDefinition def = hero.definition;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color accent = def.accentColor;

    final int availShards = hero.availableShards(heroState.genericShards);
    final int reqShards = hero.requiredShardsForNextAction;
    final bool canRecruitOrStar = hero.isUnlocked
        ? (!hero.isMaxStars && availShards >= reqShards)
        : (availShards >= reqShards);
    final bool isBusyOnMarch = heroState.isHeroBusy(hero.heroKey);
    final int xpNext = hero.xpToNext;
    final double xpRatio = xpNext > 0 ? (hero.xp / xpNext).clamp(0.0, 1.0) : 1.0;
    final int heroPower = _computeHeroPower(hero);
    final int totalMarchCapBonus =
        hero.isUnlocked ? (2500 + hero.level * 180 + hero.stars * 650) : 0;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF0A101D),
            Color(0xFF0D1526),
            Color(0xFF080C14),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: <Widget>[
            // 1. Conquerors Gold Top Eagle Bar
            _buildTopHeader(
              context,
              def: def,
              isArabic: isArabic,
              accent: accent,
            ),

            // 2. Fixed Conquerors Full-Body Hero Pedestal Stage (never scrolls away)
            _buildHeroShowcaseStage(
              context,
              hero: hero,
              def: def,
              heroState: heroState,
              accent: accent,
              isArabic: isArabic,
              heroPower: heroPower,
              marchCapBonus: totalMarchCapBonus,
              availShards: availShards,
              reqShards: reqShards,
              canRecruitOrStar: canRecruitOrStar,
              xpNext: xpNext,
              xpRatio: xpRatio,
            ),

            if (!_showcaseCleanMode) ...<Widget>[
              // 3. Option A Holographic Horizontal Tab Bar (True Independent Tabs)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 6),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C1422),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.neonTechAccent.withValues(alpha: 0.4),
                      width: 1.1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _HolographicTabPill(
                          key: const Key('hero_tab_stats'),
                          label: isArabic ? 'الخصائص' : 'STATS',
                          selected: _selectedSectionMode == 0,
                          onTap: () => _selectAndScrollSection(0),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: _HolographicTabPill(
                          key: const Key('hero_tab_skills'),
                          label: isArabic ? 'المهارات' : 'SKILLS',
                          selected: _selectedSectionMode == 1,
                          onTap: () => _selectAndScrollSection(1),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: _HolographicTabPill(
                          key: const Key('hero_tab_garrison'),
                          label: isArabic ? 'الحامية' : 'GARRISON',
                          selected: _selectedSectionMode == 2,
                          onTap: () => _selectAndScrollSection(2),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: _HolographicTabPill(
                          key: const Key('hero_tab_promote'),
                          label: isArabic ? 'الترقية' : 'PROMOTE',
                          selected: _selectedSectionMode == 3,
                          onTap: () => _selectAndScrollSection(3),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Focused Active Tab Body (Zero Long Cross-Section Scrolling)
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // TAB 0: STATS (Option A Tactical Console)
                      if (_selectedSectionMode == 0) ...<Widget>[
                        KeyedSubtree(
                          key: _statsSectionKey,
                          child: Container(
                            padding: const EdgeInsetsDirectional.all(12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[
                                  Color(0xFF131E30),
                                  Color(0xFF0A111D),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.neonTechAccent
                                    .withValues(alpha: 0.55),
                                width: 1.2,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: AppColors.neonTechAccent
                                      .withValues(alpha: 0.08),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _HeroStatPill(
                                        label: isArabic ? 'قوة البطل' : 'POWER',
                                        value: NumberFormatter.compact(heroPower),
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 26,
                                      color: Colors.white12,
                                    ),
                                    Expanded(
                                      child: _HeroStatPill(
                                        label:
                                            isArabic ? 'سعة المسيرة' : 'MARCH CAP',
                                        value:
                                            '+${NumberFormatter.compact(totalMarchCapBonus)}',
                                        color: AppColors.statusSuccess,
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 26,
                                      color: Colors.white12,
                                    ),
                                    Expanded(
                                      child: _HeroStatPill(
                                        label: isArabic ? 'الفئة' : 'CLASS',
                                        value:
                                            def.unitClass.label(isArabic: isArabic),
                                        color: accent,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _TacticalStatBar(
                                        label: isArabic ? 'الهجوم' : 'ATTACK',
                                        percent: (0.28 +
                                                hero.level * 0.008 +
                                                hero.stars * 0.06)
                                            .clamp(0.12, 1.0),
                                        valueText:
                                            '+${(hero.level * 1.4 + hero.stars * 6).toStringAsFixed(1)}%',
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _TacticalStatBar(
                                        label: isArabic ? 'الدفاع' : 'DEFENSE',
                                        percent: (0.24 +
                                                hero.level * 0.007 +
                                                hero.stars * 0.055)
                                            .clamp(0.12, 1.0),
                                        valueText:
                                            '+${(hero.level * 1.2 + hero.stars * 5).toStringAsFixed(1)}%',
                                        color: AppColors.neonTechAccent,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _TacticalStatBar(
                                        label: isArabic ? 'الحيوية' : 'HP',
                                        percent: (0.26 +
                                                hero.level * 0.0075 +
                                                hero.stars * 0.05)
                                            .clamp(0.12, 1.0),
                                        valueText:
                                            '+${(hero.level * 1.3 + hero.stars * 4.5).toStringAsFixed(1)}%',
                                        color: AppColors.statusSuccess,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _TacticalStatBar(
                                        label: isArabic ? 'سرعة المسيرة' : 'MARCH SPD',
                                        percent: (0.22 +
                                                hero.level * 0.008 +
                                                hero.stars * 0.06)
                                            .clamp(0.12, 1.0),
                                        valueText: '+${(5 + hero.stars * 4)}%',
                                        color: const Color(0xFFB36BFF),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                KomPrimaryButton(
                                  label: hero.isUnlocked
                                      ? (isArabic ? 'ترقية البطل والمستوى' : 'Upgrade Hero')
                                      : (isArabic ? 'تجنيد البطل الآن' : 'Recruit Hero'),
                                  icon: LucideIcons.chevronsUp,
                                  isExpanded: true,
                                  onPressed: () => _selectAndScrollSection(3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // TAB 3: PROMOTE & XP BOOKS
                      if (_selectedSectionMode == 3)
                      KeyedSubtree(
                        key: _promoteSectionKey,
                        child: KomPanelCard(
                          padding: AppSpacing.compactPadding,
                          borderColor: _selectedSectionMode == 3
                              ? AppColors.goldBright
                              : AppColors.goldPrimary,
                          startAccentColor: accent,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      const Icon(
                                        LucideIcons.sparkles,
                                        size: 16,
                                        color: AppColors.goldBright,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          hero.isUnlocked
                                              ? (isArabic
                                                  ? 'ترقية النجوم بالشظايا'
                                                  : 'Star Promotion')
                                              : (isArabic
                                                  ? 'فتح وتجنيد البطل'
                                                  : 'Hero Recruitment'),
                                          style: textTheme.titleSmall?.copyWith(
                                            color: AppColors.goldBright,
                                          ),
                                        ),
                                      ),
                                      if (!hero.isMaxStars)
                                        Text(
                                          '$availShards / $reqShards',
                                          style: AppTypography.tabular(
                                            textTheme.labelMedium!.copyWith(
                                              color: canRecruitOrStar
                                                  ? AppColors.statusSuccess
                                                  : AppColors.textSecondary,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  KomPrimaryButton(
                                    key: const Key('hero_recruit_or_star_btn'),
                                    label: heroState.isMutating &&
                                            heroState.mutatingHeroKey ==
                                                hero.heroKey
                                        ? (isArabic
                                            ? 'جارٍ التأكيد...'
                                            : 'Processing...')
                                        : hero.isMaxStars
                                            ? (isArabic
                                                ? 'أقصى نجمة (5/5)'
                                                : 'Max Stars (5/5)')
                                            : hero.isUnlocked
                                                ? (isArabic
                                                    ? 'ترقية إلى ${hero.stars + 1} نجوم ($reqShards شظية)'
                                                    : 'Promote to ${hero.stars + 1} Stars ($reqShards shards)')
                                                : (isArabic
                                                    ? 'تجنيد البطل ($reqShards شظية)'
                                                    : 'Recruit Hero ($reqShards shards)'),
                                    icon: hero.isMaxStars
                                        ? LucideIcons.award
                                        : LucideIcons.star,
                                    isExpanded: true,
                                    onPressed: canRecruitOrStar &&
                                            !heroState.isMutating
                                        ? () => ref
                                            .read(
                                              heroControllerProvider.notifier,
                                            )
                                            .recruitOrStarUp(hero.heroKey)
                                        : null,
                                  ),
                                  if (hero.isUnlocked) ...<Widget>[
                                    const Divider(height: 18),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: KomSecondaryButton(
                                            key: const Key(
                                              'hero_use_small_book_btn',
                                            ),
                                            label: isArabic
                                                ? '+500 خبرة (${heroState.xpBooksSmall})'
                                                : '+500 XP (${heroState.xpBooksSmall})',
                                            icon: LucideIcons.book,
                                            isExpanded: true,
                                            onPressed: !hero.isMaxLevel &&
                                                    heroState.xpBooksSmall >
                                                        0 &&
                                                    !heroState.isMutating
                                                ? () async {
                                                    final int? qty =
                                                        await HeroBulkXpDialog
                                                            .show(
                                                      context,
                                                      heroName: isArabic
                                                          ? def.nameAr
                                                          : def.nameEn,
                                                      bookItemKey:
                                                          'hero_xp_book_small',
                                                      ownedQuantity: heroState
                                                          .xpBooksSmall,
                                                      isArabic: isArabic,
                                                    );
                                                    if (qty != null &&
                                                        qty > 0 &&
                                                        context.mounted) {
                                                      await ref
                                                          .read(
                                                            heroControllerProvider
                                                                .notifier,
                                                          )
                                                          .grantHeroXp(
                                                            heroKey:
                                                                hero.heroKey,
                                                            bookItemKey:
                                                                'hero_xp_book_small',
                                                            quantity: qty,
                                                          );
                                                    }
                                                  }
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: KomSecondaryButton(
                                            key: const Key(
                                              'hero_use_large_book_btn',
                                            ),
                                            label: isArabic
                                                ? '+2.5K خبرة (${heroState.xpBooksLarge})'
                                                : '+2.5K XP (${heroState.xpBooksLarge})',
                                            icon: LucideIcons.bookOpenCheck,
                                            isExpanded: true,
                                            onPressed: !hero.isMaxLevel &&
                                                    heroState.xpBooksLarge >
                                                        0 &&
                                                    !heroState.isMutating
                                                ? () async {
                                                    final int? qty =
                                                        await HeroBulkXpDialog
                                                            .show(
                                                      context,
                                                      heroName: isArabic
                                                          ? def.nameAr
                                                          : def.nameEn,
                                                      bookItemKey:
                                                          'hero_xp_book_large',
                                                      ownedQuantity: heroState
                                                          .xpBooksLarge,
                                                      isArabic: isArabic,
                                                    );
                                                    if (qty != null &&
                                                        qty > 0 &&
                                                        context.mounted) {
                                                      await ref
                                                          .read(
                                                            heroControllerProvider
                                                                .notifier,
                                                          )
                                                          .grantHeroXp(
                                                            heroKey:
                                                                hero.heroKey,
                                                            bookItemKey:
                                                                'hero_xp_book_large',
                                                            quantity: qty,
                                                          );
                                                    }
                                                  }
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ),

                    // TAB 2: GARRISON
                    if (_selectedSectionMode == 2 && hero.isUnlocked) ...<Widget>[
                      KeyedSubtree(
                        key: _garrisonSectionKey,
                        child: KomPanelCard(
                          padding: AppSpacing.compactPadding,
                          borderColor: _selectedSectionMode == 2
                              ? AppColors.neonTechAccent
                              : AppColors.borderGoldDark,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        const Icon(
                                          LucideIcons.castle,
                                          size: 16,
                                          color: AppColors.neonTechAccent,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            isArabic
                                                ? 'تعيين حامية المدينة (بطلان كحد أقصى)'
                                                : 'City Defense Garrison (Max 2)',
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                              color: AppColors.neonTechAccent,
                                            ),
                                          ),
                                        ),
                                        if (isBusyOnMarch)
                                          Text(
                                            isArabic
                                                ? 'في مسيرة'
                                                : 'On March',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: AppColors.statusWarning,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: KomSecondaryButton(
                                            key: const Key(
                                              'hero_assign_garrison_1',
                                            ),
                                            label: isArabic
                                                ? 'حامية 1'
                                                : 'Garrison 1',
                                            isExpanded: true,
                                            onPressed: !heroState.isMutating &&
                                                    hero.garrisonSlot != 1
                                                ? () => ref
                                                    .read(
                                                      heroControllerProvider
                                                          .notifier,
                                                    )
                                                    .setGarrisonSlot(
                                                      heroKey: hero.heroKey,
                                                      targetSlot: 1,
                                                    )
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: KomSecondaryButton(
                                            key: const Key(
                                              'hero_assign_garrison_2',
                                            ),
                                            label: isArabic
                                                ? 'حامية 2'
                                                : 'Garrison 2',
                                            isExpanded: true,
                                            onPressed: !heroState.isMutating &&
                                                    hero.garrisonSlot != 2
                                                ? () => ref
                                                    .read(
                                                      heroControllerProvider
                                                          .notifier,
                                                    )
                                                    .setGarrisonSlot(
                                                      heroKey: hero.heroKey,
                                                      targetSlot: 2,
                                                    )
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (hero.isGarrison) ...<Widget>[
                                      const SizedBox(height: 6),
                                      KomSecondaryButton(
                                        key: const Key('hero_remove_garrison'),
                                        label: isArabic
                                            ? 'إزالة من الحامية'
                                            : 'Remove from Garrison',
                                        isExpanded: true,
                                        onPressed: !heroState.isMutating
                                            ? () => ref
                                                .read(
                                                  heroControllerProvider
                                                      .notifier,
                                                )
                                                .setGarrisonSlot(
                                                  heroKey: hero.heroKey,
                                                  targetSlot: null,
                                                )
                                            : null,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            ],

                    if (_selectedSectionMode == 2 && !hero.isUnlocked)
                      KomPanelCard(
                        padding: AppSpacing.compactPadding,
                        borderColor: AppColors.borderGoldDark,
                        child: Text(
                          isArabic
                              ? 'قم بتجنيد هذا البطل أولاً لتعيينه في حامية المدينة.'
                              : 'Recruit this hero first to assign to City Garrison.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),

                    // TAB 1: SKILLS & SYNERGIES
                    if (_selectedSectionMode == 1)
                    KeyedSubtree(
                      key: _skillsSectionKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  isArabic
                                      ? 'مهارات البطل (${def.skills.length} مهارات)'
                                      : 'Hero Skills (${def.skills.length})',
                                  style: textTheme.titleSmall?.copyWith(
                                    color: AppColors.goldBright,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.neonTechAccent
                                      .withValues(alpha: 0.14),
                                  borderRadius: AppRadii.chipRadius,
                                ),
                                child: Text(
                                  isArabic
                                      ? 'كتب المهارة: ${heroState.skillBooks}'
                                      : 'Skill Books: ${heroState.skillBooks}',
                                  style: AppTypography.tabular(
                                    textTheme.labelSmall!.copyWith(
                                      color: AppColors.neonTechAccent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (int i = 0; i < def.skills.length; i++) ...<Widget>[
                            _HeroSkillCard(
                              key: Key('hero_skill_node_$i'),
                              skill: def.skills[i],
                              hero: hero,
                              skillBooks: heroState.skillBooks,
                              isMutating: heroState.isMutating,
                              isArabic: isArabic,
                              accent: accent,
                              onUpgradeSkill: () {
                                ref
                                    .read(heroControllerProvider.notifier)
                                    .upgradeHeroSkill(
                                      heroKey: hero.heroKey,
                                      skillKey: def.skills[i].key,
                                    );
                              },
                            ),
                            const SizedBox(height: 8),
                          ],
                          for (final HeroSynergySpec syn in HeroCatalog.synergies
                              .where(
                                (HeroSynergySpec s) =>
                                    s.heroKeyA == def.heroKey ||
                                    s.heroKeyB == def.heroKey,
                              )) ...<Widget>[
                            KomPanelCard(
                              key: Key('hero_synergy_${syn.key}'),
                              padding: AppSpacing.compactPadding,
                              borderColor: AppColors.goldPrimary,
                              startAccentColor: AppColors.goldBright,
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    LucideIcons.sparkles,
                                    color: AppColors.goldBright,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          isArabic
                                              ? 'تناغم الأبطال: ${syn.nameAr}'
                                              : 'Hero Synergy: ${syn.nameEn}',
                                          style: textTheme.labelLarge?.copyWith(
                                            color: AppColors.goldBright,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          isArabic ? syn.descAr : syn.descEn,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                    if (heroState.errorMessage != null) ...<Widget>[
                      Text(
                        heroState.errorMessage!,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusDanger,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            ] else
              const Spacer(),

            // 5. Sticky Bottom Conquerors Horizontal Hero Switcher Strip
            _buildBottomHeroSwitcher(
              context,
              heroState: heroState,
              isArabic: isArabic,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader(
    BuildContext context, {
    required HeroDefinition def,
    required bool isArabic,
    required Color accent,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF151F30), Color(0xFF0C121E)],
        ),
        border: Border(
          bottom: BorderSide(
            color: AppColors.goldPrimary.withValues(alpha: 0.75),
            width: 1.4,
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: const Color(0xFF1B273A),
                border: Border.all(
                  color: AppColors.goldPrimary.withValues(alpha: 0.8),
                  width: 1.2,
                ),
              ),
              child: const Icon(
                LucideIcons.arrowLeft,
                size: 18,
                color: AppColors.goldBright,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  isArabic ? def.nameAr : def.nameEn,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                Text(
                  '${isArabic ? def.titleAr : def.titleEn} • ${def.rarity.label(isArabic: isArabic)}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: def.rarity.color,
                        fontWeight: FontWeight.w800,
                        fontSize: 10.5,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: accent.withValues(alpha: 0.16),
              border: Border.all(color: accent, width: 1.2),
            ),
            child: Icon(def.unitClass.icon, size: 17, color: accent),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroShowcaseStage(
    BuildContext context, {
    required PlayerHero hero,
    required HeroDefinition def,
    required HeroesState heroState,
    required Color accent,
    required bool isArabic,
    required int heroPower,
    required int marchCapBonus,
    required int availShards,
    required int reqShards,
    required bool canRecruitOrStar,
    required int xpNext,
    required double xpRatio,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double stageImgHeight = _showcaseCleanMode
        ? (screenHeight * 0.56).clamp(260.0, 440.0)
        : (screenHeight * 0.36).clamp(220.0, 340.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: stageImgHeight,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Option A Holographic War Room backdrop
              Opacity(
                opacity: 0.22,
                child: Image.asset(
                  GameAssets.nightMetropolisBg,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const SizedBox.shrink(),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, 0.05),
                    radius: 0.9,
                    colors: <Color>[
                      AppColors.neonTechAccent.withValues(alpha: 0.22),
                      const Color(0xFF0A1424).withValues(alpha: 0.85),
                      const Color(0xFF060A12),
                    ],
                  ),
                ),
              ),
              // Glowing Holographic Pedestal Floor Ring (Option A)
              Align(
                alignment: const Alignment(0, 0.92),
                child: Container(
                  width: 210,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(120),
                    border: Border.all(
                      color: AppColors.neonTechAccent.withValues(alpha: 0.72),
                      width: 2.0,
                    ),
                    gradient: RadialGradient(
                      colors: <Color>[
                        AppColors.goldBright.withValues(alpha: 0.28),
                        AppColors.neonTechAccent.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.neonTechAccent.withValues(alpha: 0.35),
                        blurRadius: 22,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),

              // Living 60fps Hero Showcase (Idle Breathing, Rotating Pedestal Aura, Particles & Switch Transition)
              Positioned.fill(
                child: HeroLivingStage(
                  heroKey: hero.heroKey,
                  definition: def,
                  isUnlocked: hero.isUnlocked,
                  celebrationNonce: hero.level + (hero.stars * 100),
                ),
              ),

              // Option A Top-Start Floating Glass Identity Card (Name + LV + 5 Stars)
              PositionedDirectional(
                top: 10,
                start: 10,
                child: Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 10, 7),
                  decoration: BoxDecoration(
                    color: const Color(0xB80A1220),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.neonTechAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        isArabic ? def.nameAr : def.nameEn,
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        hero.isUnlocked ? 'LV. ${hero.level}' : (isArabic ? 'غير مجند' : 'LOCKED'),
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.neonTechAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (int i = 1; i <= HeroCatalog.maxStars; i++)
                            Icon(
                              LucideIcons.star,
                              size: 11,
                              color: hero.isUnlocked && i <= hero.stars
                                  ? AppColors.goldBright
                                  : Colors.white24,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Top-End Stars + Buff + March Capacity Readout
              PositionedDirectional(
                top: 8,
                end: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.borderGoldDark.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        '${def.unitClass.label(isArabic: isArabic)} · ${def.rarity.label(isArabic: isArabic)}',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (marchCapBonus > 0)
                        Text(
                          isArabic
                              ? 'قيادة المسيرة +${NumberFormatter.full(marchCapBonus)}'
                              : 'March Cap +${NumberFormatter.full(marchCapBonus)}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.statusSuccess,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(5, (int idx) {
                          final bool filled =
                              hero.isUnlocked && idx < hero.stars;
                          return Icon(
                            filled ? Icons.star : Icons.star_border,
                            size: 14,
                            color: filled
                                ? const Color(0xFFF59E0B)
                                : Colors.white38,
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),

              // Top-Start 3 Quick Action Circles in one compact row: Lore, View, Shards
              PositionedDirectional(
                top: 8,
                start: 8,
                child: Row(
                  children: <Widget>[
                    _ShowcaseCircleAction(
                      icon: LucideIcons.bookOpen,
                      label: isArabic ? 'السيرة' : 'Lore',
                      onTap: () =>
                          _showLoreDialog(context, def: def, isArabic: isArabic),
                    ),
                    const SizedBox(width: 6),
                    _ShowcaseCircleAction(
                      icon: _showcaseCleanMode
                          ? LucideIcons.eye
                          : LucideIcons.eyeOff,
                      label: isArabic ? 'عرض' : 'View',
                      onTap: () => setState(
                        () => _showcaseCleanMode = !_showcaseCleanMode,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _ShowcaseCircleAction(
                      icon: LucideIcons.gem,
                      label: '$availShards/$reqShards',
                      highlight: canRecruitOrStar,
                      onTap: () => _selectAndScrollSection(3),
                    ),
                  ],
                ),
              ),

              if (!_showcaseCleanMode) ...<Widget>[
                // Start-Side 3 Floating Skill Medallions (scaled neatly on compact heights)
                PositionedDirectional(
                  top: 58,
                  bottom: 6,
                  start: 8,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:
                          List<Widget>.generate(def.skills.length, (int idx) {
                        final HeroSkillSpec sk = def.skills[idx];
                        final bool active =
                            hero.isUnlocked && hero.stars >= sk.unlockStar;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _FlankMedallion(
                            icon: active ? LucideIcons.zap : LucideIcons.lock,
                            assetPath: GameAssets.heroSkillAsset(sk.key),
                            isDimmed: !active,
                            tint: active ? accent : Colors.white54,
                            border: active
                                ? AppColors.goldBright
                                : const Color(0xFF4B5563),
                            onTap: () => _selectAndScrollSection(1),
                          ),
                        );
                      }),
                    ),
                  ),
                ),

                // End-Side Garrison + Golden Upgrade Medallions (scaled neatly on compact heights)
                PositionedDirectional(
                  top: 66,
                  bottom: 6,
                  end: 8,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _FlankMedallion(
                          icon: LucideIcons.shield,
                          tint: hero.garrisonSlot == 1
                              ? AppColors.neonTechAccent
                              : AppColors.goldBright,
                          border: hero.garrisonSlot == 1
                              ? AppColors.neonTechAccent
                              : AppColors.borderGoldDark,
                          onTap: () => _selectAndScrollSection(2),
                        ),
                        const SizedBox(height: 8),
                        _FlankMedallion(
                          icon: LucideIcons.castle,
                          tint: hero.garrisonSlot == 2
                              ? AppColors.neonTechAccent
                              : AppColors.goldBright,
                          border: hero.garrisonSlot == 2
                              ? AppColors.neonTechAccent
                              : AppColors.borderGoldDark,
                          onTap: () => _selectAndScrollSection(2),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _selectAndScrollSection(3),
                          child: Container(
                            width: 46,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: <Color>[
                                  Color(0xFFFDE047),
                                  Color(0xFFD97706),
                                ],
                              ),
                              border: Border.all(
                                color: const Color(0xFFFEF08A),
                                width: 2.0,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.45),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Text(
                              isArabic ? 'ترقية' : 'Star',
                              style: const TextStyle(
                                color: Color(0xFF1F1607),
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Lower Pedestal Combat Power + XP Bar + Upgrade Button (below hero, never obscuring boots)
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 2),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          decoration: BoxDecoration(
            color: const Color(0xFF0E131D).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppColors.borderGoldDark.withValues(alpha: 0.8),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    LucideIcons.swords,
                    size: 13,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      isArabic
                          ? 'قوة القتال: ${NumberFormatter.full(heroPower)}'
                          : 'Combat Power: ${NumberFormatter.full(heroPower)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelMedium!.copyWith(
                          color: const Color(0xFFF3E7C9),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF143521),
                      border: Border.all(color: AppColors.statusSuccess),
                    ),
                    child: const Text(
                      'EXP',
                      style: TextStyle(
                        color: Color(0xFF86EFAC),
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                isArabic
                                    ? 'المستوى ${hero.level}/${HeroCatalog.maxLevel}'
                                    : 'Lv.${hero.level}/${HeroCatalog.maxLevel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                hero.isMaxLevel
                                    ? 'MAX'
                                    : '${NumberFormatter.compact(hero.xp)} / ${NumberFormatter.compact(xpNext)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.tabular(
                                  textTheme.labelSmall!.copyWith(
                                    color: const Color(0xFF86EFAC),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        ClipRRect(
                          borderRadius: AppRadii.pillRadius,
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: xpRatio,
                            backgroundColor: const Color(0xFF1E293B),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF22C55E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: hero.isUnlocked &&
                            !hero.isMaxLevel &&
                            !heroState.isMutating &&
                            (heroState.xpBooksSmall > 0 ||
                                heroState.xpBooksLarge > 0)
                        ? () async {
                            final bool useLarge = heroState.xpBooksLarge > 0;
                            final String bookKey = useLarge
                                ? 'hero_xp_book_large'
                                : 'hero_xp_book_small';
                            final int owned = useLarge
                                ? heroState.xpBooksLarge
                                : heroState.xpBooksSmall;
                            final int? qty = await HeroBulkXpDialog.show(
                              context,
                              heroName: isArabic ? def.nameAr : def.nameEn,
                              bookItemKey: bookKey,
                              ownedQuantity: owned,
                              isArabic: isArabic,
                            );
                            if (qty != null && qty > 0 && context.mounted) {
                              await ref
                                  .read(heroControllerProvider.notifier)
                                  .grantHeroXp(
                                    heroKey: hero.heroKey,
                                    bookItemKey: bookKey,
                                    quantity: qty,
                                  );
                            }
                          }
                        : null,
                    borderRadius: BorderRadius.circular(6),
                    child: Opacity(
                      opacity: hero.isUnlocked &&
                              !hero.isMaxLevel &&
                              (heroState.xpBooksSmall > 0 ||
                                  heroState.xpBooksLarge > 0)
                          ? 1.0
                          : 0.45,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: <Color>[
                              Color(0xFF38BDF8),
                              Color(0xFF0369A1),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: const Color(0xFFBAE6FD),
                          ),
                        ),
                        child: Text(
                          isArabic ? 'تطوير' : 'Upgrade',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomHeroSwitcher(
    BuildContext context, {
    required HeroesState heroState,
    required bool isArabic,
  }) {
    final List<HeroDefinition> allDefs = HeroCatalog.heroes;
    return Container(
      height: 78,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF0B0E15),
        border: Border(
          top: BorderSide(color: Color(0xFF5A4929), width: 1.5),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.chevronLeft,
            color: AppColors.goldBright,
            size: 18,
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: allDefs.length,
              separatorBuilder: (BuildContext _, int _) =>
                  const SizedBox(width: 6),
              itemBuilder: (BuildContext context, int idx) {
                final HeroDefinition def = allDefs[idx];
                final PlayerHero item = heroState.heroByKey(def.heroKey) ??
                    PlayerHero(
                      heroKey: def.heroKey,
                      isUnlocked: def.isStarter,
                    );
                final bool selected = def.heroKey == _activeHeroKey;
                return InkWell(
                  key: Key('hero_switcher_${def.heroKey}'),
                  onTap: () => setState(() => _activeHeroKey = def.heroKey),
                  child: Container(
                    width: 58,
                    decoration: BoxDecoration(
                      color: const Color(0xFF141923),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected
                            ? AppColors.goldBright
                            : const Color(0xFF473C27),
                        width: selected ? 2.0 : 1.0,
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Opacity(
                              opacity: item.isUnlocked ? 1.0 : 0.45,
                              child: HeroPortraitAvatar(
                                heroKey: def.heroKey,
                                size: 52,
                                isLocked: !item.isUnlocked,
                                borderColor: Colors.transparent,
                                borderWidth: 0,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 2,
                          right: 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              '${item.level}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 2,
                          left: 2,
                          right: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            color: Colors.black.withValues(alpha: 0.65),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List<Widget>.generate(5, (int s) {
                                final bool lit =
                                    item.isUnlocked && s < item.stars;
                                return Icon(
                                  Icons.star,
                                  size: 8.5,
                                  color: lit
                                      ? AppColors.goldBright
                                      : Colors.white24,
                                );
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Icon(
            LucideIcons.chevronRight,
            color: AppColors.goldBright,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class _ShowcaseCircleAction extends StatelessWidget {
  const _ShowcaseCircleAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF191D28).withValues(alpha: 0.9),
              border: Border.all(
                color:
                    highlight ? AppColors.statusSuccess : AppColors.goldPrimary,
                width: 1.5,
              ),
            ),
            child: Icon(
              icon,
              size: 17,
              color:
                  highlight ? AppColors.statusSuccess : AppColors.goldBright,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFE5E7EB),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FlankMedallion extends StatelessWidget {
  const _FlankMedallion({
    required this.icon,
    required this.tint,
    required this.border,
    required this.onTap,
    this.assetPath,
    this.isDimmed = false,
  });

  final IconData icon;
  final String? assetPath;
  final bool isDimmed;
  final Color tint;
  final Color border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF282216), Color(0xFF12161F)],
          ),
          border: Border.all(color: border, width: 1.6),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: border.withValues(alpha: 0.25),
              blurRadius: 8,
            ),
          ],
        ),
        child: assetPath != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8.5),
                child: Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: <Widget>[
                    Opacity(
                      opacity: isDimmed ? 0.36 : 1.0,
                      child: Image.asset(
                        assetPath!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) =>
                                Center(
                          child: Icon(icon, size: 20, color: tint),
                        ),
                      ),
                    ),
                    if (isDimmed)
                      const Center(
                        child: Icon(
                          LucideIcons.lock,
                          size: 16,
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              )
            : Icon(icon, size: 20, color: tint),
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.tabular(
            Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ],
    );
  }
}

class _HeroSkillCard extends StatelessWidget {
  const _HeroSkillCard({
    required this.skill,
    required this.hero,
    required this.isArabic,
    required this.accent,
    this.skillBooks = 0,
    this.isMutating = false,
    this.onUpgradeSkill,
    super.key,
  });

  final HeroSkillSpec skill;
  final PlayerHero hero;
  final bool isArabic;
  final Color accent;
  final int skillBooks;
  final bool isMutating;
  final VoidCallback? onUpgradeSkill;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool active = hero.isUnlocked && hero.stars >= skill.unlockStar;
    final int skillLv = hero.skillLevelFor(skill.key);
    final bool isMaxSkill = skillLv >= HeroCatalog.maxSkillLevel;
    final int bookCost = HeroCatalog.skillUpgradeBookCost(skillLv);
    final bool canUpgrade = active &&
        !isMaxSkill &&
        !isMutating &&
        onUpgradeSkill != null &&
        (skillBooks >= bookCost || hero.shards >= bookCost);
    final int currentBps = skill.bpsAt(
      level: hero.level,
      stars: hero.stars,
      isUnlocked: true,
      skillLevel: skillLv,
    );

    return Container(
      padding: AppSpacing.compactPadding,
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: active
              ? accent.withValues(alpha: 0.7)
              : AppColors.borderGoldDark.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  active ? accent.withValues(alpha: 0.2) : AppColors.bgNightSky,
              border: Border.all(
                color: active ? accent : AppColors.textSecondary,
              ),
            ),
            child: ClipOval(
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: <Widget>[
                  Opacity(
                    opacity: active ? 1.0 : 0.36,
                    child: Image.asset(
                      GameAssets.heroSkillAsset(skill.key),
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          Center(
                        child: Icon(
                          active ? LucideIcons.zap : LucideIcons.lock,
                          size: 16,
                          color: active ? accent : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  if (!active)
                    const Center(
                      child: Icon(
                        LucideIcons.lock,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isArabic ? skill.nameAr : skill.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelLarge?.copyWith(
                          color: active
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      active
                          ? HeroSkillSpec.formatBpsPct(
                              currentBps,
                              debuff: skill.isDebuff,
                            )
                          : (isArabic
                              ? 'تفتح بـ ${skill.unlockStar} نجوم'
                              : '${skill.unlockStar} Stars'),
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: active
                              ? (skill.isDebuff
                                  ? AppColors.statusWarning
                                  : AppColors.statusSuccess)
                              : AppColors.goldPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  isArabic ? skill.descAr : skill.descEn,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.goldPrimary.withValues(alpha: 0.16),
                        borderRadius: AppRadii.chipRadius,
                      ),
                      child: Text(
                        'Lv.$skillLv/${HeroCatalog.maxSkillLevel}',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                    if (skill.isTactical)
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.neonTechAccent.withValues(alpha: 0.16),
                          borderRadius: AppRadii.chipRadius,
                        ),
                        child: Text(
                          isArabic ? 'تكتيكية' : 'Tactical',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.neonTechAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    if (active && !isMaxSkill)
                      InkWell(
                        key: Key('upgrade_skill_${skill.key}'),
                        onTap: canUpgrade ? onUpgradeSkill : null,
                        borderRadius: AppRadii.chipRadius,
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: canUpgrade
                                ? AppColors.goldPrimary.withValues(alpha: 0.25)
                                : AppColors.bgNightSky,
                            borderRadius: AppRadii.chipRadius,
                            border: Border.all(
                              color: canUpgrade
                                  ? AppColors.goldBright
                                  : AppColors.borderGoldDark
                                      .withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            isArabic
                                ? 'ترقية ($bookCost كتاب)'
                                : 'Upgrade ($bookCost)',
                            style: textTheme.labelSmall?.copyWith(
                              color: canUpgrade
                                  ? AppColors.goldBright
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _TacticalStatBar extends StatelessWidget {
  const _TacticalStatBar({
    required this.label,
    required this.percent,
    required this.valueText,
    required this.color,
  });

  final String label;
  final double percent;
  final String valueText;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              valueText,
              maxLines: 1,
              style: AppTypography.tabular(
                textTheme.labelSmall!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 6,
            color: Colors.white.withValues(alpha: 0.08),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: percent.clamp(0.05, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[color.withValues(alpha: 0.7), color],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}


class _HolographicTabPill extends StatelessWidget {
  const _HolographicTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: <Color>[Color(0xFF1D4E6E), Color(0xFF12304A)],
                  )
                : null,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border.all(
                    color: AppColors.neonTechAccent.withValues(alpha: 0.85),
                    width: 1.2,
                  )
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? Colors.white : AppColors.textSecondary,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  fontSize: 11,
                ),
          ),
        ),
      ),
    );
  }
}
