import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_bulk_xp_dialog.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Literal Option B — Tactical Command Deck Hero Detail Screen
/// Matches hero_ui_option_b_1797843515186.jpg from scratch:
/// - Deep midnight-navy & gunmetal steel tactical war-room backdrop
/// - Clean top metallic bar (Hero Name + 5 glowing gold stars + Legendary badge)
/// - Full-body showcase on circular cyan holographic platform
/// - Flanking left: "القدرة الفريدة" dark-glass emblem card
/// - Flanking right: 3 compact metallic stat badges (Attack / Defense / Capacity)
/// - Beveled lower command console (Combat Power + Level/EXP bar + "تطوير" CTA)
/// - 4 circular metallic tab buttons ("الخصائص", "المهارات", "الترقية", "الحامية")
/// - Bottom horizontal scrollable 5-portrait hero switcher strip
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
          backgroundColor: const Color(0xFF070C16),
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
  int _selectedTab = 0; // 0: stats, 1: skills, 2: promote, 3: garrison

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

  Future<void> _openUpgradeExpDialog(
    BuildContext context,
    HeroesState heroState,
    HeroDefinition def,
    PlayerHero? owned,
    bool isArabic,
  ) async {
    if (owned == null || !owned.isUnlocked) {
      setState(() => _selectedTab = 2);
      return;
    }
    final int smallQty = heroState.xpBooksSmall;
    final int largeQty = heroState.xpBooksLarge;
    if (smallQty <= 0 && largeQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'لا تملك كتب خبرة حالياً — احصل عليها من معسكرات المتمردين والأحداث.'
                : 'No Hero XP books owned right now.',
          ),
        ),
      );
      return;
    }
    final bool useLarge = largeQty > 0 && smallQty <= 0;
    final String bookKey =
        useLarge ? 'hero_xp_book_large' : 'hero_xp_book_small';
    final int qty = await HeroBulkXpDialog.show(
          context,
          heroName: isArabic ? def.nameAr : def.nameEn,
          bookItemKey: bookKey,
          ownedQuantity: useLarge ? largeQty : smallQty,
          isArabic: isArabic,
        ) ??
        0;
    if (qty > 0 && mounted) {
      await ref.read(heroControllerProvider.notifier).grantHeroXp(
            heroKey: def.heroKey,
            bookItemKey: bookKey,
            quantity: qty,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final HeroesState heroState = ref.watch(heroControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final HeroDefinition def = HeroCatalog.byKey(_activeHeroKey);
    final PlayerHero? owned = heroState.heroByKey(_activeHeroKey);
    final bool isUnlocked = owned != null && owned.isUnlocked;
    final int level = owned?.level ?? 1;
    final int stars = owned?.stars ?? 1;
    final int xp = owned?.xp ?? 0;
    final int xpNeeded = math.max(100, HeroCatalog.xpToNextLevel(level));
    final double xpRatio = (xp / xpNeeded).clamp(0.0, 1.0);
    final int power = owned?.powerScore ?? 0;
    final int marchCap = 10000 + (level * 1200) + (stars * 4000);

    final HeroSkillSpec uniqueSkill = def.skills.first;
    final int uniquePct =
        ((uniqueSkill.baseBps + (level - 1) * 15) / 100).round();
    final int attackPct =
        ((def.skills.first.baseBps + stars * 150) / 100).round();
    final int defensePct =
        ((def.skills.length > 1 ? def.skills[1].baseBps : 600) / 100).round();

    final List<HeroDefinition> roster = HeroCatalog.heroes;

    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF0A1222),
              Color(0xFF0D182C),
              Color(0xFF070C16),
            ],
          ),
        ),
        child: Column(
          children: <Widget>[
            // 1. Clean Top Metallic Header Bar (Option B)
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 12, 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[Color(0xFF142036), Color(0xFF0C1526)],
                ),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF334E73), width: 1.2),
                ),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      LucideIcons.chevronRight,
                      color: AppColors.goldBright,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                isArabic ? def.nameAr : def.nameEn,
                                style: textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: def.rarity == HeroRarity.legendary
                                    ? AppColors.goldBright.withValues(alpha: 0.2)
                                    : AppColors.neonTechAccent
                                        .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: def.rarity == HeroRarity.legendary
                                      ? AppColors.goldBright
                                      : AppColors.neonTechAccent,
                                ),
                              ),
                              child: Text(
                                def.heroKey == 'hero_warpass_sovereign'
                                    ? (isArabic ? 'بطل War Pass' : 'War Pass')
                                    : def.rarity == HeroRarity.legendary
                                        ? (isArabic ? 'بطل أسطوري' : 'Legendary')
                                        : (isArabic ? 'بطل ملحمي' : 'Epic'),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: def.rarity == HeroRarity.legendary
                                      ? AppColors.goldBright
                                      : AppColors.neonTechAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            for (int i = 0; i < 5; i++)
                              Icon(
                                LucideIcons.star,
                                size: 13,
                                color: i < stars
                                    ? AppColors.goldBright
                                    : Colors.white24,
                              ),
                            const SizedBox(width: 8),
                            Text(
                              def.unitClass.label(isArabic: isArabic),
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.neonTechAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Fixed Top Stage + Command Console (Option B — never scrolls off-screen!)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Holographic Tactical Command Platform Stage (Option B)
                  SizedBox(
                    height: 158,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        // Holographic floor platform
                        Positioned(
                          bottom: 0,
                          left: 24,
                          right: 24,
                          height: 54,
                          child: CustomPaint(
                            painter: _HoloPlatformPainter(),
                          ),
                        ),
                        // Center Hero Full Portrait
                        Positioned(
                          top: 2,
                          bottom: 14,
                          child: HeroPortraitAvatar(
                            heroKey: def.heroKey,
                            size: 136,
                            isCircular: false,
                            isLocked: !isUnlocked,
                            zoomScale: 1.08,
                          ),
                        ),
                        // Flanking Start (Right in RTL): 3 Compact Metallic Stat Badges
                        PositionedDirectional(
                          start: 0,
                          top: 6,
                          child: Column(
                            children: <Widget>[
                              _MetallicStatBadge(
                                icon: LucideIcons.sword,
                                label: isArabic ? 'هجوم' : 'ATK',
                                value: '+$attackPct%',
                                accent: const Color(0xFFEF4444),
                              ),
                              const SizedBox(height: 5),
                              _MetallicStatBadge(
                                icon: LucideIcons.shield,
                                label: isArabic ? 'دفاع' : 'DEF',
                                value: '+$defensePct%',
                                accent: const Color(0xFF38BDF8),
                              ),
                              const SizedBox(height: 5),
                              _MetallicStatBadge(
                                icon: LucideIcons.users,
                                label: isArabic ? 'السعة' : 'CAP',
                                value: NumberFormatter.compact(marchCap),
                                accent: AppColors.goldBright,
                              ),
                            ],
                          ),
                        ),
                        // Flanking End (Left in RTL): Dark-Glass "القدرة الفريدة" Card
                        PositionedDirectional(
                          end: 0,
                          top: 12,
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedTab = 1),
                            child: Container(
                              width: 92,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[
                                    Color(0xDD13223A),
                                    Color(0xEE0B1424),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.neonTechAccent
                                      .withValues(alpha: 0.75),
                                  width: 1.3,
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: AppColors.neonTechAccent
                                        .withValues(alpha: 0.2),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.neonTechAccent
                                          .withValues(alpha: 0.18),
                                      border: Border.all(
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    child: Icon(
                                      def.icon,
                                      size: 16,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isArabic
                                        ? 'القدرة الفريدة'
                                        : 'Unique Skill',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.neonTechAccent,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isArabic
                                        ? uniqueSkill.nameAr
                                        : uniqueSkill.nameEn,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '+$uniquePct%',
                                    style: const TextStyle(
                                      color: AppColors.goldBright,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 3. Beveled Lower Command Console (Option B — pinned)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[Color(0xFF132036), Color(0xFF0B1322)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF3A5882),
                        width: 1.3,
                      ),
                    ),
                    child: Column(
                      children: <Widget>[
                        // Combat Power Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Icon(
                              LucideIcons.swords,
                              size: 14,
                              color: AppColors.goldBright,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isArabic
                                  ? 'قوة القتال: ${NumberFormatter.full(power)}'
                                  : 'Combat Power: ${NumberFormatter.full(power)}',
                              style: AppTypography.tabular(
                                textTheme.labelLarge!.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Level + EXP Progress Bar + Glowing "تطوير" Button
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          isArabic
                                              ? 'المستوى $level'
                                              : 'Level $level',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelMedium?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${NumberFormatter.compact(xp)}/${NumberFormatter.compact(xpNeeded)}',
                                        style: AppTypography.tabular(
                                          textTheme.labelSmall!.copyWith(
                                            color: AppColors.neonTechAccent,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: xpRatio,
                                      minHeight: 7,
                                      backgroundColor: const Color(0xFF0A111D),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        AppColors.statusSuccess,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 34,
                              child: ElevatedButton(
                                key: const Key('hero_console_upgrade_btn'),
                                onPressed: heroState.isMutating
                                    ? null
                                    : () => _openUpgradeExpDialog(
                                          context,
                                          heroState,
                                          def,
                                          owned,
                                          isArabic,
                                        ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.statusSuccess,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Text(
                                  isArabic ? 'تطوير' : 'Upgrade',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // 4 Circular Metallic Tab Buttons (Option B — pinned & Expanded)
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _CircularTabBtn(
                                buttonKey: const Key('hero_tab_stats'),
                                icon: LucideIcons.shield,
                                label: isArabic ? 'الخصائص' : 'Stats',
                                active: _selectedTab == 0,
                                onTap: () => setState(() => _selectedTab = 0),
                              ),
                            ),
                            Expanded(
                              child: _CircularTabBtn(
                                buttonKey: const Key('hero_tab_skills'),
                                icon: LucideIcons.sparkles,
                                label: isArabic ? 'المهارات' : 'Skills',
                                active: _selectedTab == 1,
                                onTap: () => setState(() => _selectedTab = 1),
                              ),
                            ),
                            Expanded(
                              child: _CircularTabBtn(
                                buttonKey: const Key('hero_tab_promote'),
                                icon: LucideIcons.arrowBigUpDash,
                                label: isArabic ? 'الترقية' : 'Promote',
                                active: _selectedTab == 2,
                                onTap: () => setState(() => _selectedTab = 2),
                              ),
                            ),
                            Expanded(
                              child: _CircularTabBtn(
                                buttonKey: const Key('hero_tab_garrison'),
                                icon: LucideIcons.castle,
                                label: isArabic ? 'الحامية' : 'Garrison',
                                active: _selectedTab == 3,
                                onTap: () => setState(() => _selectedTab = 3),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 4. Scrollable Focused Active Tab Content Panel
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: _buildActiveTabPanel(
                  context,
                  heroState: heroState,
                  def: def,
                  owned: owned,
                  isUnlocked: isUnlocked,
                  isArabic: isArabic,
                  textTheme: textTheme,
                ),
              ),
            ),

            // 5. Bottom Horizontal 5-Portrait Hero Roster Switcher (Option B)
            Container(
              height: 82,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF0A111E),
                border: Border(
                  top: BorderSide(color: Color(0xFF2B4366), width: 1.2),
                ),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: roster.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(width: 8),
                itemBuilder: (BuildContext _, int idx) {
                  final HeroDefinition h = roster[idx];
                  final PlayerHero? hOwned = heroState.heroByKey(h.heroKey);
                  final bool selected = h.heroKey == _activeHeroKey;
                  final bool unlocked = hOwned != null && hOwned.isUnlocked;

                  return GestureDetector(
                    key: Key('hero_switcher_${h.heroKey}'),
                    onTap: () => setState(() => _activeHeroKey = h.heroKey),
                    child: Container(
                      width: 64,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? AppColors.goldBright
                              : unlocked
                                  ? const Color(0xFF355075)
                                  : Colors.white12,
                          width: selected ? 2.2 : 1.0,
                        ),
                        color: selected
                            ? AppColors.goldBright.withValues(alpha: 0.16)
                            : const Color(0xFF111A2B),
                      ),
                      child: Stack(
                        children: <Widget>[
                          Opacity(
                            opacity: unlocked ? 1.0 : 0.45,
                            child: Center(
                              child: HeroPortraitAvatar(
                                heroKey: h.heroKey,
                                size: 54,
                                isCircular: false,
                                isLocked: !unlocked,
                              ),
                            ),
                          ),
                          PositionedDirectional(
                            top: 2,
                            end: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${hOwned?.level ?? 1}',
                                style: const TextStyle(
                                  color: AppColors.goldBright,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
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
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabPanel(
    BuildContext context, {
    required HeroesState heroState,
    required HeroDefinition def,
    required PlayerHero? owned,
    required bool isUnlocked,
    required bool isArabic,
    required TextTheme textTheme,
  }) {
    final int shards = owned?.shards ?? 0;
    final int stars = owned?.stars ?? 0;
    final int nextStarShards = isUnlocked
        ? HeroCatalog.starUpShardCost(stars)
        : def.recruitShards;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF10192A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2B4366)),
      ),
      child: switch (_selectedTab) {
        0 => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isArabic ? def.combatRoleAr : def.combatRoleEn,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.neonTechAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isArabic ? def.loreAr : def.loreEn,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '"${isArabic ? def.quoteAr : def.quoteEn}"',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.goldBright,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        1 => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < def.skills.length; i++) ...<Widget>[
                Container(
                  key: Key('hero_skill_node_$i'),
                  margin: EdgeInsets.only(
                    bottom: i == def.skills.length - 1 ? 0 : 8,
                  ),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF172338),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: i == 0
                          ? AppColors.neonTechAccent.withValues(alpha: 0.7)
                          : const Color(0xFF2C4468),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        i == 0 ? LucideIcons.sparkles : def.icon,
                        color: i == 0
                            ? AppColors.neonTechAccent
                            : AppColors.goldBright,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isArabic
                                  ? def.skills[i].nameAr
                                  : def.skills[i].nameEn,
                              style: textTheme.labelLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isArabic
                                  ? def.skills[i].descAr
                                  : def.skills[i].descEn,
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
              ],
            ],
          ),
        2 => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'شظايا البطل' : 'Hero Shards',
                    style: textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '$shards / $nextStarShards',
                    style: AppTypography.tabular(
                      textTheme.titleSmall!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                key: const Key('hero_recruit_or_star_btn'),
                onPressed: heroState.isMutating ||
                        (shards + heroState.genericShards) < nextStarShards
                    ? null
                    : () => ref
                        .read(heroControllerProvider.notifier)
                        .recruitOrStarUp(def.heroKey),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.goldBright,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(LucideIcons.star, size: 16),
                label: Text(
                  isUnlocked
                      ? (isArabic ? 'ترقية نجمة البطل' : 'Promote Hero Star')
                      : (isArabic ? 'تجنيد البطل' : 'Recruit Hero'),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('hero_use_small_book_btn'),
                      onPressed: !isUnlocked ||
                              heroState.isMutating ||
                              heroState.xpBooksSmall <= 0
                          ? null
                          : () async {
                              final int qty = await HeroBulkXpDialog.show(
                                    context,
                                    heroName: isArabic ? def.nameAr : def.nameEn,
                                    bookItemKey: 'hero_xp_book_small',
                                    ownedQuantity: heroState.xpBooksSmall,
                                    isArabic: isArabic,
                                  ) ??
                                  0;
                              if (qty > 0 && mounted) {
                                await ref
                                    .read(heroControllerProvider.notifier)
                                    .grantHeroXp(
                                      heroKey: def.heroKey,
                                      bookItemKey: 'hero_xp_book_small',
                                      quantity: qty,
                                    );
                              }
                            },
                      child: Text(
                        isArabic
                            ? 'كتاب صغير (${heroState.xpBooksSmall})'
                            : 'Small (${heroState.xpBooksSmall})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('hero_use_large_book_btn'),
                      onPressed: !isUnlocked ||
                              heroState.isMutating ||
                              heroState.xpBooksLarge <= 0
                          ? null
                          : () async {
                              final int qty = await HeroBulkXpDialog.show(
                                    context,
                                    heroName: isArabic ? def.nameAr : def.nameEn,
                                    bookItemKey: 'hero_xp_book_large',
                                    ownedQuantity: heroState.xpBooksLarge,
                                    isArabic: isArabic,
                                  ) ??
                                  0;
                              if (qty > 0 && mounted) {
                                await ref
                                    .read(heroControllerProvider.notifier)
                                    .grantHeroXp(
                                      heroKey: def.heroKey,
                                      bookItemKey: 'hero_xp_book_large',
                                      quantity: qty,
                                    );
                              }
                            },
                      child: Text(
                        isArabic
                            ? 'كتاب كبير (${heroState.xpBooksLarge})'
                            : 'Large (${heroState.xpBooksLarge})',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        _ => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'تعيين البطل في حامية المدينة للدفاع التلقائي عن القلعة:'
                    : 'Assign hero to City Garrison for automatic defense:',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('hero_assign_garrison_1'),
                      onPressed: !isUnlocked || heroState.isMutating
                          ? null
                          : () => unawaited(
                                ref
                                    .read(heroControllerProvider.notifier)
                                    .setGarrisonSlot(
                                      heroKey: def.heroKey,
                                      targetSlot: 1,
                                    ),
                              ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.neonTechAccent,
                        foregroundColor: Colors.black,
                      ),
                      child: Text(
                        isArabic ? 'قائد الحامية 1' : 'Garrison Slot 1',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('hero_assign_garrison_2'),
                      onPressed: !isUnlocked || heroState.isMutating
                          ? null
                          : () => unawaited(
                                ref
                                    .read(heroControllerProvider.notifier)
                                    .setGarrisonSlot(
                                      heroKey: def.heroKey,
                                      targetSlot: 2,
                                    ),
                              ),
                      child: Text(
                        isArabic ? 'نائب الحامية 2' : 'Garrison Slot 2',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
      },
    );
  }
}

class _MetallicStatBadge extends StatelessWidget {
  const _MetallicStatBadge({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xDD111C30),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.6), width: 1.1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: accent),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF9FB2CC),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircularTabBtn extends StatelessWidget {
  const _CircularTabBtn({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: buttonKey,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: active
                  ? const LinearGradient(
                      colors: <Color>[Color(0xFF1D4D73), Color(0xFF0E233A)],
                    )
                  : const LinearGradient(
                      colors: <Color>[Color(0xFF1A263C), Color(0xFF0D1524)],
                    ),
              border: Border.all(
                color: active ? AppColors.goldBright : const Color(0xFF3E5678),
                width: active ? 2.0 : 1.1,
              ),
              boxShadow: active
                  ? <BoxShadow>[
                      BoxShadow(
                        color: AppColors.neonTechAccent.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Icon(
              icon,
              size: 20,
              color: active ? AppColors.goldBright : const Color(0xFF9FB2CC),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              color: active ? AppColors.goldBright : const Color(0xFF9FB2CC),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoloPlatformPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height * 0.56);
    final Rect outer = Rect.fromCenter(
      center: c,
      width: size.width * 0.92,
      height: size.height * 0.72,
    );
    final Rect inner = Rect.fromCenter(
      center: c,
      width: size.width * 0.62,
      height: size.height * 0.46,
    );

    canvas.drawOval(
      outer,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            AppColors.neonTechAccent.withValues(alpha: 0.34),
            AppColors.neonTechAccent.withValues(alpha: 0.04),
          ],
        ).createShader(outer),
    );
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = AppColors.neonTechAccent.withValues(alpha: 0.75),
    );
    canvas.drawOval(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = AppColors.goldBright.withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
