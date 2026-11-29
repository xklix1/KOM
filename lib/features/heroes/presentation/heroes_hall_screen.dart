import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_detail_sheet.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum HeroSortMode {
  power,
  level,
  stars,
}

class HeroesHallScreen extends ConsumerStatefulWidget {
  const HeroesHallScreen({super.key});

  @override
  ConsumerState<HeroesHallScreen> createState() => _HeroesHallScreenState();
}

class _HeroesHallScreenState extends ConsumerState<HeroesHallScreen> {
  UnitType? _selectedClass;
  HeroSortMode _sortMode = HeroSortMode.power;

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
  }

  List<PlayerHero> _filteredAndSorted(HeroesState state) {
    final List<PlayerHero> base = state.heroes.isEmpty
        ? HeroCatalog.heroes
            .map(
              (HeroDefinition d) => PlayerHero(
                heroKey: d.heroKey,
                isUnlocked: d.isStarter,
              ),
            )
            .toList()
        : state.heroes;

    final Iterable<PlayerHero> filtered = _selectedClass == null
        ? base
        : base.where(
            (PlayerHero h) => h.definition.unitClass == _selectedClass,
          );

    final List<PlayerHero> sorted = filtered.toList()
      ..sort((PlayerHero a, PlayerHero b) {
        if (a.isUnlocked != b.isUnlocked) {
          return a.isUnlocked ? -1 : 1;
        }
        final int cmp = switch (_sortMode) {
          HeroSortMode.power => b.powerScore.compareTo(a.powerScore),
          HeroSortMode.level => b.level.compareTo(a.level),
          HeroSortMode.stars => b.stars.compareTo(a.stars),
        };
        if (cmp != 0) {
          return cmp;
        }
        return a.definition.sortOrder.compareTo(b.definition.sortOrder);
      });

    return sorted;
  }

  String _sortLabel(bool isArabic) {
    return switch (_sortMode) {
      HeroSortMode.power => isArabic ? 'قوة القتال' : 'Combat Power',
      HeroSortMode.level => isArabic ? 'المستوى' : 'Level',
      HeroSortMode.stars => isArabic ? 'النجوم' : 'Stars',
    };
  }

  void _cycleSortMode() {
    setState(() {
      _sortMode = HeroSortMode
          .values[(_sortMode.index + 1) % HeroSortMode.values.length];
    });
  }

  void _openHeroDetails(BuildContext context, PlayerHero hero) {
    SoundService.play(KomSfx.click);
    unawaited(HeroDetailSheet.show(context, heroKey: hero.heroKey));
  }

  Future<void> _handleSummon(String mode, bool isArabic) async {
    SoundService.play(KomSfx.click);
    final HeroSummonResult? res =
        await ref.read(heroControllerProvider.notifier).summonHeroBox(mode);
    if (!mounted || res == null) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.cardRadius,
            side: BorderSide(color: AppColors.goldPrimary, width: 1.5),
          ),
          title: Text(
            res.unlockedNewHero
                ? (isArabic ? 'بطل جديد منضم!' : 'New Hero Unlocked!')
                : (isArabic ? 'نتيجة استدعاء الأبطال' : 'Hero Summon Loot'),
            textAlign: TextAlign.center,
            style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w900,
                ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              HeroPortraitAvatar(
                heroKey: res.heroKey,
                size: 84,
                borderColor: AppColors.goldBright,
                borderWidth: 2,
              ),
              const SizedBox(height: 10),
              Text(
                isArabic ? res.heroNameAr : res.heroNameEn,
                style: Theme.of(dialogContext).textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  Chip(
                    label: Text(
                      isArabic
                          ? '+${res.heroShardsGranted} شظية بطل'
                          : '+${res.heroShardsGranted} Hero Shards',
                    ),
                  ),
                  if (res.genericShardsGranted > 0)
                    Chip(
                      label: Text(
                        isArabic
                            ? '+${res.genericShardsGranted} شظايا عامة'
                            : '+${res.genericShardsGranted} Generic Shards',
                      ),
                    ),
                  if (res.xpBooksSmallGranted > 0)
                    Chip(
                      label: Text(
                        isArabic
                            ? '+${res.xpBooksSmallGranted} كتاب 500XP'
                            : '+${res.xpBooksSmallGranted} Small XP Book',
                      ),
                    ),
                  if (res.xpBooksLargeGranted > 0)
                    Chip(
                      label: Text(
                        isArabic
                            ? '+${res.xpBooksLargeGranted} كتاب 2.5K XP'
                            : '+${res.xpBooksLargeGranted} Large XP Book',
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'رائع!' : 'Awesome!'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final HeroesState heroState = ref.watch(heroControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<PlayerHero> visible = _filteredAndSorted(heroState);
    final int allCount = heroState.heroes.isEmpty
        ? HeroCatalog.heroes.length
        : heroState.heroes.length;
    final int recruitedCount = heroState.heroes.isEmpty
        ? HeroCatalog.heroes.where((HeroDefinition d) => d.isStarter).length
        : heroState.heroes.where((PlayerHero h) => h.isUnlocked).length;
    final PlayerHero? slot1 =
        heroState.heroes.where((PlayerHero h) => h.garrisonSlot == 1).firstOrNull;
    final PlayerHero? slot2 =
        heroState.heroes.where((PlayerHero h) => h.garrisonSlot == 2).firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          isArabic ? 'معسكر الأبطال' : 'Heroes Camp',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: heroState.isLoading
                ? null
                : () => unawaited(
                      ref
                          .read(heroControllerProvider.notifier)
                          .initializeHeroes(),
                    ),
            icon: const Icon(LucideIcons.refreshCw, size: 19),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (heroState.isOffline) const KomOfflineBanner(),

            // 1. Conquerors Class Filter Ribbon (All + 4 Military Unit Classes)
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: const Color(0xFF14110B),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.45),
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _ClassFilterTab(
                      key: const Key('hero_filter_all'),
                      label: isArabic ? 'الكل' : 'All',
                      icon: LucideIcons.layoutGrid,
                      selected: _selectedClass == null,
                      accent: AppColors.goldBright,
                      onTap: () => setState(() => _selectedClass = null),
                    ),
                  ),
                  for (final UnitType cls in UnitType.values) ...<Widget>[
                    const SizedBox(width: 4),
                    Expanded(
                      child: _ClassFilterTab(
                        key: Key('hero_filter_${cls.key}'),
                        icon: cls.icon,
                        selected: _selectedClass == cls,
                        accent: cls.accentColor,
                        tooltip: cls.label(isArabic: isArabic),
                        onTap: () => setState(() => _selectedClass = cls),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // 2. Recruited Counter & Sort Selector Bar (Matching Image 2)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'الأبطال المجندة: $recruitedCount/$allCount'
                          : 'Recruited Heroes: $recruitedCount/$allCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelLarge!.copyWith(
                          color: const Color(0xFFD6CEBE),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    key: const Key('heroes_sort_button'),
                    onTap: _cycleSortMode,
                    borderRadius: AppRadii.chipRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A160D),
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(
                          color: AppColors.borderGoldDark.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            LucideIcons.arrowUpDown,
                            size: 13,
                            color: AppColors.goldBright,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _sortLabel(isArabic),
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Slim Shards + XP + Garrison Status Bar (tap garrison hero -> details)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 12, 6),
              child: Container(
                key: const Key('heroes_inventory_bar'),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hudPanelDark,
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _MiniCounter(
                              icon: LucideIcons.sparkles,
                              color: AppColors.goldBright,
                              label: isArabic ? 'شظايا' : 'Shards',
                              value: '${heroState.genericShards}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _MiniCounter(
                              icon: LucideIcons.book,
                              color: AppColors.statusSuccess,
                              label: '500XP',
                              value: '${heroState.xpBooksSmall}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _MiniCounter(
                              icon: LucideIcons.bookOpenCheck,
                              color: AppColors.neonTechAccent,
                              label: '2.5K',
                              value: '${heroState.xpBooksLarge}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _MiniCounter(
                              icon: LucideIcons.swords,
                              color: AppColors.goldPrimary,
                              label: isArabic ? 'مسيرة' : 'March',
                              value: '${heroState.maxMarchHeroes}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _CompactGarrisonPill(
                            key: const Key('garrison_slot_1'),
                            slot: 1,
                            hero: slot1,
                            isArabic: isArabic,
                            onTap: slot1 != null
                                ? () => _openHeroDetails(context, slot1)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _CompactGarrisonPill(
                            key: const Key('garrison_slot_2'),
                            slot: 2,
                            hero: slot2,
                            isArabic: isArabic,
                            onTap: slot2 != null
                                ? () => _openHeroDetails(context, slot2)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 3.5 Hero Summon Portal Card
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
              child: Container(
                key: const Key('hero_summon_portal_card'),
                padding: const EdgeInsetsDirectional.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF1D1628), Color(0xFF121826)],
                  ),
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: AppColors.goldPrimary.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.sparkles,
                          size: 15,
                          color: AppColors.goldBright,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isArabic
                                ? 'بوابة استدعاء الأبطال (${heroState.recruitTickets} تذكرة)'
                                : 'Hero Summon Portal (${heroState.recruitTickets} Tickets)',
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _SummonActionButton(
                            key: const Key('summon_free_button'),
                            label: heroState.freeSummonReady
                                ? (isArabic ? 'مجاني يومي' : 'Free Daily')
                                : (isArabic ? 'قيد التهدئة' : 'Cooldown'),
                            icon: LucideIcons.gift,
                            accentColor: AppColors.statusSuccess,
                            enabled: !heroState.isMutating &&
                                heroState.freeSummonReady,
                            onTap: () => _handleSummon('free_daily', isArabic),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _SummonActionButton(
                            key: const Key('summon_ticket_button'),
                            label: isArabic
                                ? 'تذكرة (${heroState.recruitTickets})'
                                : 'Ticket (${heroState.recruitTickets})',
                            icon: LucideIcons.ticket,
                            accentColor: AppColors.neonTechAccent,
                            enabled: !heroState.isMutating &&
                                heroState.recruitTickets > 0,
                            onTap: () => _handleSummon('ticket', isArabic),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _SummonActionButton(
                            key: const Key('summon_bullion_button'),
                            label: isArabic ? '300 سبيكة' : '300 Bullion',
                            icon: LucideIcons.gem,
                            accentColor: AppColors.goldBright,
                            enabled: !heroState.isMutating,
                            onTap: () => _handleSummon('bullion', isArabic),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (heroState.feedbackMessage != null ||
                heroState.errorMessage != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (heroState.errorMessage != null
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess)
                        .withValues(alpha: 0.16),
                    borderRadius: AppRadii.chipRadius,
                    border: Border.all(
                      color: heroState.errorMessage != null
                          ? AppColors.statusDanger
                          : AppColors.statusSuccess,
                    ),
                  ),
                  child: Text(
                    heroState.errorMessage ?? heroState.feedbackMessage!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: heroState.errorMessage != null
                          ? AppColors.statusDanger
                          : AppColors.statusSuccess,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

            // 4. Clean 4-Column Conquerors Hero Grid
            Expanded(
              child: GridView.builder(
                key: const Key('heroes_grid_view'),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.67,
                ),
                itemCount: visible.length,
                itemBuilder: (BuildContext context, int index) {
                  final PlayerHero hero = visible[index];
                  return _ConquerorsHeroGridTile(
                    key: Key('hero_card_${hero.heroKey}'),
                    hero: hero,
                    genericShards: heroState.genericShards,
                    isArabic: isArabic,
                    onTap: () => _openHeroDetails(context, hero),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassFilterTab extends StatelessWidget {
  const _ClassFilterTab({
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.label,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final String? label;
  final String? tooltip;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget child = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          height: 36,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: <Color>[Color(0xFF534525), Color(0xFF2B2312)],
                  )
                : null,
            color: selected ? null : const Color(0xFF1F1B13),
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: selected
                  ? AppColors.goldBright
                  : AppColors.borderGoldDark.withValues(alpha: 0.4),
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Center(
            child: label != null
                ? Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected
                              ? const Color(0xFFFDE68A)
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w800,
                        ),
                  )
                : Icon(
                    icon,
                    size: 18,
                    color: selected ? accent : AppColors.textSecondary,
                  ),
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: child);
    }
    return child;
  }
}

class _ConquerorsHeroGridTile extends StatelessWidget {
  const _ConquerorsHeroGridTile({
    required this.hero,
    required this.genericShards,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final PlayerHero hero;
  final int genericShards;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HeroDefinition def = hero.definition;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool canRecruit = !hero.isUnlocked && hero.canRecruit(genericShards);
    final Color frameColor =
        hero.isUnlocked ? AppColors.goldBright : Colors.white24;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF14110B),
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: frameColor,
                    width: hero.isUnlocked ? 1.5 : 1.0,
                  ),
                  boxShadow: hero.isUnlocked
                      ? <BoxShadow>[
                          BoxShadow(
                            color: def.rarity.color.withValues(alpha: 0.22),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    // Hero Portrait
                    ColorFiltered(
                      colorFilter: hero.isUnlocked
                          ? const ColorFilter.mode(
                              Colors.transparent,
                              BlendMode.dst,
                            )
                          : const ColorFilter.matrix(<double>[
                              0.35, 0.35, 0.30, 0, 0,
                              0.25, 0.35, 0.25, 0, 0,
                              0.20, 0.25, 0.30, 0, 0,
                              0,    0,    0,    1, 0,
                            ]),
                      child: Image.asset(
                        def.assetPath,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (
                          BuildContext _,
                          Object _,
                          StackTrace? _,
                        ) =>
                            Container(
                          color: AppColors.hudPanelDark,
                          alignment: Alignment.center,
                          child: Icon(
                            def.icon,
                            size: 32,
                            color: def.accentColor,
                          ),
                        ),
                      ),
                    ),

                    // Subtle bottom gradient for stars readability
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Colors.transparent,
                              Color(0xBB07090E),
                            ],
                            stops: <double>[0.58, 1.0],
                          ),
                        ),
                      ),
                    ),

                    // Top-end Level or Lock badge
                    PositionedDirectional(
                      top: 3,
                      end: 4,
                      child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          hero.isUnlocked ? '${hero.level}' : '🔒',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Garrison or Recruitable Top-Start Indicator
                    if (hero.isGarrison)
                      PositionedDirectional(
                        top: 3,
                        start: 3,
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neonTechAccent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'G${hero.garrisonSlot}',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.bgNightSky,
                              fontWeight: FontWeight.w900,
                              fontSize: 8.5,
                            ),
                          ),
                        ),
                      )
                    else if (canRecruit)
                      PositionedDirectional(
                        top: 3,
                        start: 3,
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusSuccess,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isArabic ? 'جديد!' : 'NEW',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.bgNightSky,
                              fontWeight: FontWeight.w900,
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),

                    // Bottom bar: Class crest + 5 Stars
                    PositionedDirectional(
                      bottom: 3,
                      start: 3,
                      end: 3,
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF1F1910),
                              border: Border.all(
                                color: def.unitClass.accentColor,
                                width: 0.9,
                              ),
                            ),
                            child: Icon(
                              def.unitClass.icon,
                              size: 9.5,
                              color: def.unitClass.accentColor,
                            ),
                          ),
                          const Spacer(),
                          for (int i = 1; i <= HeroCatalog.maxStars; i++)
                            Icon(
                              LucideIcons.star,
                              size: 9,
                              color: hero.isUnlocked && i <= hero.stars
                                  ? AppColors.goldBright
                                  : Colors.white24,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isArabic ? def.nameAr : def.nameEn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelSmall?.copyWith(
                color: hero.isUnlocked
                    ? const Color(0xFFD6BE84)
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniCounter extends StatelessWidget {
  const _MiniCounter({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          '$label ',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
        ),
        Text(
          value,
          style: AppTypography.tabular(
            Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                ),
          ),
        ),
      ],
    );
  }
}

class _CompactGarrisonPill extends StatelessWidget {
  const _CompactGarrisonPill({
    required this.slot,
    required this.hero,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final int slot;
  final PlayerHero? hero;
  final bool isArabic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final HeroDefinition? def = hero?.definition;
    return Material(
      color: AppColors.bgNightSky,
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 6,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: def != null
                  ? AppColors.neonTechAccent.withValues(alpha: 0.65)
                  : AppColors.borderGoldDark.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: <Widget>[
              if (hero != null)
                HeroPortraitAvatar(
                  heroKey: hero!.heroKey,
                  size: 20,
                  borderColor: AppColors.neonTechAccent,
                  borderWidth: 1,
                )
              else
                const Icon(
                  LucideIcons.shield,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  def != null
                      ? '${isArabic ? 'حامية' : 'G'}$slot: ${isArabic ? def.nameAr : def.nameEn}'
                      : (isArabic ? 'حامية $slot: فارغ' : 'Garrison $slot: Empty'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: def != null
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummonActionButton extends StatelessWidget {
  const _SummonActionButton({
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final Color accentColor;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled
          ? accentColor.withValues(alpha: 0.16)
          : AppColors.hudPanelDark,
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 6,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: enabled
                  ? accentColor.withValues(alpha: 0.85)
                  : AppColors.borderGoldDark.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 13,
                color: enabled ? accentColor : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: enabled
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 10.5,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
