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

/// Pixel-faithful implementation of Option B (hero_ui_option_b_1797843515186.jpg):
/// - Full-screen dark tactical war-room backdrop with overhead spotlight & cyan floor glow
/// - Hero portrait fills the entire upper ~58% seamlessly blended into the backdrop (no ugly box!)
/// - Floating transparent top header: chamfered back button, bold Hero Name, 5 solid gold stars, angled rarity crest
/// - Left (RTL end): tall chamfered "القدرة الفريدة" glass card with emblem + 3 tactical stat bars
/// - Right (RTL start): 3 chamfered gunmetal stat shields (الهجوم / الدفاع / حجم المسيرة)
/// - Lower beveled command console flush above bottom roster:
///   * Trapezoidal floating "قوة القتال" gold-trimmed crest
///   * Level & cyan-gold EXP progress bar + chamfered glowing emerald "تطوير" button
///   * 4 circular metallic tab buttons (الخصائص / المهارات / الترقية / الحامية) with cyan active spotlight
/// - Tapping Skills / Promote / Garrison reveals a sleek tactical glass drawer over the stage
/// - Bottom edge: 5-portrait chamfered hero roster bar with "مستوى XX" badges & gold active frame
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
          backgroundColor: const Color(0xFF070C14),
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
  int _selectedTab = 0; // 0: stats (full showcase), 1: skills, 2: promote, 3: garrison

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
    final int attackScore =
        (def.skills.first.baseBps * (1 + level * 0.08 + stars * 0.25)).round();
    final int defenseScore = ((def.skills.length > 1
                ? def.skills[1].baseBps
                : 650) *
            (1 + level * 0.07 + stars * 0.22))
        .round();
    final List<HeroDefinition> roster = HeroCatalog.heroes;

    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.15,
          colors: <Color>[
            Color(0xFF192B42),
            Color(0xFF0C1524),
            Color(0xFF060A12),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: <Widget>[
            // =================================================================
            // UPPER 58% — FULL-BLEED TACTICAL HERO SHOWCASE STAGE (Option B)
            // =================================================================
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  // Subtle vertical overhead war-room spotlight beam
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _WarRoomBackdropPainter(),
                    ),
                  ),

                  // Glowing circular cyan holographic platform at hero's feet
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 4,
                    height: 96,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HoloPlatformPainter(),
                      ),
                    ),
                  ),

                  // Full-bleed seamless Hero Portrait (NO square border!)
                  Positioned(
                    top: 52,
                    bottom: 24,
                    left: 56,
                    right: 56,
                    child: Opacity(
                      opacity: isUnlocked ? 1.0 : 0.6,
                      child: ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return const RadialGradient(
                            center: Alignment(0, -0.08),
                            radius: 0.78,
                            colors: <Color>[
                              Colors.white,
                              Colors.white,
                              Color(0xCCFFFFFF),
                              Colors.transparent,
                            ],
                            stops: <double>[0.0, 0.58, 0.80, 1.0],
                          ).createShader(bounds);
                        },
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          def.assetPath,
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                          filterQuality: FilterQuality.high,
                          errorBuilder: (
                            BuildContext _,
                            Object _,
                            StackTrace? _,
                          ) =>
                              Center(
                            child: Icon(
                              def.icon,
                              size: 96,
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Floating Top Header (Back button + Hero Name + 5 solid stars + Rarity ribbon)
                  Positioned(
                    top: 4,
                    left: 8,
                    right: 8,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // Chamfered Metallic Back Button (top-start in RTL)
                        GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: const _ChamferedBox(
                            width: 48,
                            height: 36,
                            cut: 8,
                            fillColors: <Color>[
                              Color(0xFF283A52),
                              Color(0xFF141F30),
                            ],
                            borderColor: Color(0xFF7FA3C7),
                            child: Center(
                              child: Icon(
                                LucideIcons.arrowRight,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                isArabic ? def.nameAr : def.nameEn,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleLarge?.copyWith(
                                  color: const Color(0xFFF6E7C3),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 19,
                                  shadows: const <Shadow>[
                                    Shadow(
                                      color: Colors.black87,
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  for (int i = 0; i < 5; i++)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 1.5,
                                      ),
                                      child: Icon(
                                        Icons.star_rounded,
                                        size: 17,
                                        color: i < stars
                                            ? const Color(0xFFF5C451)
                                            : Colors.white24,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Rarity Ribbon Badge (top-end)
                        _ChamferedBox(
                          cut: 7,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          fillColors: def.rarity == HeroRarity.legendary
                              ? const <Color>[
                                  Color(0xFF3E3018),
                                  Color(0xFF1E170C),
                                ]
                              : const <Color>[
                                  Color(0xFF1B334D),
                                  Color(0xFF0E1B2B),
                                ],
                          borderColor: def.rarity == HeroRarity.legendary
                              ? const Color(0xFFE5B84B)
                              : AppColors.neonTechAccent,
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
                                  ? const Color(0xFFF7D06B)
                                  : AppColors.neonTechAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Flanking Start (Right in RTL): 3 Beveled Gunmetal Stat Shields
                  PositionedDirectional(
                    start: 8,
                    top: 64,
                    bottom: 24,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _TacticalStatShield(
                              icon: LucideIcons.swords,
                              value: NumberFormatter.full(attackScore),
                              label: isArabic ? 'الهجوم' : 'Attack',
                            ),
                            const SizedBox(height: 10),
                            _TacticalStatShield(
                              icon: LucideIcons.shield,
                              value: NumberFormatter.full(defenseScore),
                              label: isArabic ? 'الدفاع' : 'Defense',
                            ),
                            const SizedBox(height: 10),
                            _TacticalStatShield(
                              icon: LucideIcons.users,
                              value: NumberFormatter.full(marchCap),
                              label: isArabic ? 'حجم المسيرة' : 'March Cap',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Flanking End (Left in RTL): Tall Chamfered "القدرة الفريدة" Card
                  PositionedDirectional(
                    end: 8,
                    top: 68,
                    bottom: 32,
                    child: Center(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 1),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _ChamferedBox(
                            width: 96,
                            cut: 10,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 12,
                            ),
                            fillColors: const <Color>[
                              Color(0xCC16253A),
                              Color(0xE60B1320),
                            ],
                            borderColor: const Color(0xFF5D87B0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const RadialGradient(
                                      colors: <Color>[
                                        Color(0xFF284B66),
                                        Color(0xFF101E2E),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: const Color(0xFFE5B84B),
                                      width: 1.8,
                                    ),
                                  ),
                                  child: Icon(
                                    def.icon,
                                    size: 24,
                                    color: const Color(0xFFF5D06B),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isArabic ? 'القدرة الفريدة' : 'Unique Skill',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFF6E7C3),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isArabic
                                      ? uniqueSkill.nameAr
                                      : uniqueSkill.nameEn,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF8CD3F5),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _MiniTacticalBar(
                                  label: isArabic ? 'القوة' : 'PWR',
                                  ratio: (0.45 + stars * 0.1).clamp(0.2, 1.0),
                                  color: const Color(0xFFE5B84B),
                                ),
                                const SizedBox(height: 5),
                                _MiniTacticalBar(
                                  label: isArabic ? 'الدفاع' : 'DEF',
                                  ratio: (0.35 + level / 90).clamp(0.2, 1.0),
                                  color: const Color(0xFF38BDF8),
                                ),
                                const SizedBox(height: 5),
                                _MiniTacticalBar(
                                  label: isArabic ? 'المستوى' : 'LVL',
                                  ratio: (level / 60).clamp(0.15, 1.0),
                                  color: const Color(0xFF34D399),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Sleek Tactical Overlay Drawer when tab != 0 (Skills / Promote / Garrison)
                  if (_selectedTab != 0)
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      top: 58,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xEB0B1322),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.neonTechAccent
                                .withValues(alpha: 0.7),
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                12,
                                8,
                                6,
                                4,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Text(
                                    switch (_selectedTab) {
                                      1 => isArabic ? 'مهارات البطل' : 'Skills',
                                      2 =>
                                        isArabic ? 'ترقية وتجنيد البطل' : 'Promote',
                                      _ => isArabic ? 'حامية المدينة' : 'Garrison',
                                    },
                                    style: textTheme.titleSmall?.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        setState(() => _selectedTab = 0),
                                    icon: const Icon(
                                      LucideIcons.x,
                                      size: 18,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, color: Color(0xFF284060)),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(10),
                                child: _buildTabOverlayContent(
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
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // =================================================================
            // LOWER BEVELED METALLIC COMMAND CONSOLE (Flush above roster bar!)
            // =================================================================
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: <Widget>[
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 16, 8, 0),
                  padding: const EdgeInsets.fromLTRB(12, 22, 12, 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0xFF17253A), Color(0xFF0C1422)],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                    border: Border.all(
                      color: const Color(0xFF53759B),
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // Level + Cyan-Gold EXP Bar + Emerald-Gold Chamfered "تطوير" Button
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
                                        style: textTheme.titleSmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${NumberFormatter.compact(xp)}/${NumberFormatter.compact(xpNeeded)}',
                                      style: AppTypography.tabular(
                                        textTheme.labelSmall!.copyWith(
                                          color: const Color(0xFF8CD3F5),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Container(
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0A111D),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: const Color(0xFF3E5E82),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: FractionallySizedBox(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      widthFactor: xpRatio.clamp(0.04, 1.0),
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: <Color>[
                                              Color(0xFF2CC5D8),
                                              Color(0xFFF0C65A),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            key: const Key('hero_console_upgrade_btn'),
                            onTap: heroState.isMutating
                                ? null
                                : () => _openUpgradeExpDialog(
                                      context,
                                      heroState,
                                      def,
                                      owned,
                                      isArabic,
                                    ),
                            child: _ChamferedBox(
                              cut: 8,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 9,
                              ),
                              fillColors: const <Color>[
                                Color(0xFF28A763),
                                Color(0xFF14663A),
                              ],
                              borderColor: const Color(0xFFE5C158),
                              child: Text(
                                isArabic ? 'تطوير' : 'Upgrade',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 4 Circular Metallic Tabs (Option B)
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _CircularTabBtn(
                              buttonKey: const Key('hero_tab_stats'),
                              icon: LucideIcons.userCheck,
                              label: isArabic ? 'الخصائص' : 'Stats',
                              active: _selectedTab == 0,
                              onTap: () => setState(() => _selectedTab = 0),
                            ),
                          ),
                          Expanded(
                            child: _CircularTabBtn(
                              buttonKey: const Key('hero_tab_skills'),
                              icon: LucideIcons.crosshair,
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
                              icon: LucideIcons.shield,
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

                // Floating Trapezoidal "قوة القتال" Crest overlapping console top edge
                Positioned(
                  top: 0,
                  child: _ChamferedBox(
                    cut: 10,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 5,
                    ),
                    fillColors: const <Color>[
                      Color(0xFF212D40),
                      Color(0xFF101826),
                    ],
                    borderColor: const Color(0xFFE5B84B),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          LucideIcons.shield,
                          size: 15,
                          color: Color(0xFFF5C451),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isArabic
                              ? 'قوة القتال: ${NumberFormatter.full(power)}'
                              : 'Combat Power: ${NumberFormatter.full(power)}',
                          style: AppTypography.tabular(
                            textTheme.titleSmall!.copyWith(
                              color: const Color(0xFFF6D983),
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // =================================================================
            // BOTTOM 5-PORTRAIT CHAMFERED HERO ROSTER BAR (Option B)
            // =================================================================
            Container(
              height: 84,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[Color(0xFF111B2B), Color(0xFF090E18)],
                ),
                border: Border(
                  top: BorderSide(color: Color(0xFF3E597B), width: 1.4),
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
                    onTap: () => setState(() {
                      _activeHeroKey = h.heroKey;
                      _selectedTab = 0;
                    }),
                    child: _ChamferedBox(
                      width: 66,
                      cut: 7,
                      padding: const EdgeInsets.all(2),
                      fillColors: selected
                          ? const <Color>[Color(0xFF3D3117), Color(0xFF1B160B)]
                          : const <Color>[Color(0xFF192436), Color(0xFF0D1420)],
                      borderColor: selected
                          ? const Color(0xFFF5C451)
                          : unlocked
                              ? const Color(0xFF49668A)
                              : Colors.white12,
                      borderWidth: selected ? 2.0 : 1.0,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Opacity(
                            opacity: unlocked ? 1.0 : 0.45,
                            child: HeroPortraitAvatar(
                              heroKey: h.heroKey,
                              size: 62,
                              isCircular: false,
                              isLocked: !unlocked,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 1.5),
                              color: Colors.black.withValues(alpha: 0.78),
                              child: Text(
                                isArabic
                                    ? 'مستوى ${hOwned?.level ?? 1}'
                                    : 'Lv.${hOwned?.level ?? 1}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: selected
                                      ? const Color(0xFFF5C451)
                                      : Colors.white,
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

  Widget _buildTabOverlayContent(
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
    final int nextStarShards =
        isUnlocked ? HeroCatalog.starUpShardCost(stars) : def.recruitShards;

    return switch (_selectedTab) {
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
                        ? AppColors.neonTechAccent.withValues(alpha: 0.75)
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
            const SizedBox(height: 12),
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
    };
  }
}

class _TacticalStatShield extends StatelessWidget {
  const _TacticalStatShield({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return _ChamferedBox(
      width: 84,
      cut: 9,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      fillColors: const <Color>[Color(0xD91A2A40), Color(0xEB0E1828)],
      borderColor: const Color(0xFF6B8CB0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 19, color: const Color(0xFFDCE8F7)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFA2B8D1),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTacticalBar extends StatelessWidget {
  const _MiniTacticalBar({
    required this.label,
    required this.ratio,
    required this.color,
  });

  final String label;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(color: Color(0xFF9FB4CC), fontSize: 8.5),
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 4,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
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
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: active
                  ? const RadialGradient(
                      colors: <Color>[Color(0xFF236685), Color(0xFF0E2538)],
                    )
                  : const RadialGradient(
                      colors: <Color>[Color(0xFF24344B), Color(0xFF101928)],
                    ),
              border: Border.all(
                color: active
                    ? const Color(0xFFF5C451)
                    : const Color(0xFF536F91),
                width: active ? 2.2 : 1.3,
              ),
              boxShadow: active
                  ? <BoxShadow>[
                      BoxShadow(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.55),
                        blurRadius: 12,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Icon(
              icon,
              size: 21,
              color: active ? Colors.white : const Color(0xFF9FB5CE),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              color: active ? const Color(0xFFF6E7C3) : const Color(0xFF9FB5CE),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChamferedBox extends StatelessWidget {
  const _ChamferedBox({
    required this.child,
    required this.fillColors,
    required this.borderColor,
    this.width,
    this.height,
    this.cut = 8,
    this.borderWidth = 1.3,
    this.padding,
  });

  final Widget child;
  final List<Color> fillColors;
  final Color borderColor;
  final double? width;
  final double? height;
  final double cut;
  final double borderWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ChamferedBorderPainter(
        cut: cut,
        fillColors: fillColors,
        borderColor: borderColor,
        borderWidth: borderWidth,
      ),
      child: ClipPath(
        clipper: _ChamferedClipper(cut: cut),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class _ChamferedClipper extends CustomClipper<Path> {
  const _ChamferedClipper({required this.cut});
  final double cut;

  @override
  Path getClip(Size size) {
    final double c = cut.clamp(0, math.min(size.width, size.height) / 3);
    return Path()
      ..moveTo(c, 0)
      ..lineTo(size.width - c, 0)
      ..lineTo(size.width, c)
      ..lineTo(size.width, size.height - c)
      ..lineTo(size.width - c, size.height)
      ..lineTo(c, size.height)
      ..lineTo(0, size.height - c)
      ..lineTo(0, c)
      ..close();
  }

  @override
  bool shouldReclip(covariant _ChamferedClipper oldClipper) =>
      oldClipper.cut != cut;
}

class _ChamferedBorderPainter extends CustomPainter {
  const _ChamferedBorderPainter({
    required this.cut,
    required this.fillColors,
    required this.borderColor,
    required this.borderWidth,
  });

  final double cut;
  final List<Color> fillColors;
  final Color borderColor;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _ChamferedClipper(cut: cut).getClip(size);
    final Rect rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fillColors,
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ChamferedBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor || oldDelegate.cut != cut;
}

class _WarRoomBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Path beam = Path()
      ..moveTo(size.width * 0.30, 0)
      ..lineTo(size.width * 0.70, 0)
      ..lineTo(size.width * 0.90, size.height)
      ..lineTo(size.width * 0.10, size.height)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            const Color(0xFF4CC9F0).withValues(alpha: 0.10),
            const Color(0xFF4CC9F0).withValues(alpha: 0.02),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HoloPlatformPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height * 0.62);
    final Rect outer = Rect.fromCenter(
      center: c,
      width: size.width * 0.90,
      height: size.height * 0.62,
    );
    final Rect mid = Rect.fromCenter(
      center: c,
      width: size.width * 0.68,
      height: size.height * 0.44,
    );
    final Rect inner = Rect.fromCenter(
      center: c,
      width: size.width * 0.44,
      height: size.height * 0.28,
    );

    // Upward cyan energy glow
    final Rect glowRect = Rect.fromLTWH(
      size.width * 0.14,
      0,
      size.width * 0.72,
      size.height * 0.72,
    );
    canvas.drawRect(
      glowRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[
            const Color(0xFF38BDF8).withValues(alpha: 0.32),
            Colors.transparent,
          ],
        ).createShader(glowRect),
    );

    canvas.drawOval(
      outer,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            const Color(0xFF38BDF8).withValues(alpha: 0.45),
            const Color(0xFF0E2B42).withValues(alpha: 0.65),
            Colors.transparent,
          ],
        ).createShader(outer),
    );
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xFF56CCF2).withValues(alpha: 0.85),
    );
    canvas.drawOval(
      mid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF9BE7FF).withValues(alpha: 0.75),
    );
    canvas.drawOval(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFF5C451).withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
