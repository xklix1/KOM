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
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/research/application/science_controller.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      unawaited(ref.read(heroControllerProvider.notifier).refreshHeroes());
    });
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
    final int hqLevel =
        ref.watch(hqControllerProvider).parentHqLevel.clamp(1, 30);
    final int sciMarchPct =
        ref.watch(activeScienceBonusesProvider).bps('mil_march_capacity_bps');
    final int marchCap = HeroCatalog.heroCommandCapacity(
      level: level,
      stars: stars,
      hqLevel: hqLevel,
      sciMarchPct: sciMarchPct,
    );

    final HeroSkillSpec uniqueSkill = def.skills.first;
    final int attackScore =
        (def.skills.first.baseBps * (1 + level * 0.08 + stars * 0.25)).round();
    final int defenseScore = ((def.skills.length > 1
                ? def.skills[1].baseBps
                : 650) *
            (1 + level * 0.07 + stars * 0.22))
        .round();
    final List<HeroDefinition> roster = HeroCatalog.heroes;

    final String rarityText = def.heroKey == 'hero_warpass_sovereign'
        ? (isArabic ? 'بطل War Pass' : 'War Pass')
        : def.rarity == HeroRarity.legendary
            ? (isArabic ? 'بطل أسطوري' : 'Legendary')
            : def.rarity == HeroRarity.epic
                ? (isArabic ? 'بطل ملحمي' : 'Epic')
                : (isArabic ? 'بطل نادر' : 'Rare');

    return Container(
      color: const Color(0xFF060A12),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double w = constraints.maxWidth;
            final double h = constraints.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Rendered AAA Blank Hero Detail Template Canvas (Option B)
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/ui/hero_detail_template.jpg',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const ColoredBox(color: Color(0xFF0A111D)),
                  ),
                ),

                // 2. Full-bleed Transparent Cutout Hero standing on the 3D Pedestal
                Positioned(
                  left: w * 0.22,
                  right: w * 0.22,
                  top: h * 0.105,
                  bottom: h * 0.340,
                  child: Opacity(
                    opacity: isUnlocked ? 1.0 : 0.62,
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
                          size: 88,
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Top-Left Rarity Pill (mounted inside painted left chamfered pill)
                Positioned(
                  left: w * 0.012,
                  top: h * 0.036,
                  width: w * 0.215,
                  height: h * 0.044,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          rarityText,
                          style: textTheme.labelSmall?.copyWith(
                            color: def.rarity == HeroRarity.legendary
                                ? const Color(0xFFF6D983)
                                : const Color(0xFF8CD3F5),
                            fontWeight: FontWeight.w900,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Top-Center Hero Name + 5 Gold Stars (inside center plaque)
                Positioned(
                  left: w * 0.24,
                  top: h * 0.006,
                  width: w * 0.52,
                  height: h * 0.086,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          isArabic ? def.nameAr : def.nameEn,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: textTheme.titleLarge?.copyWith(
                            color: const Color(0xFFF6E7C3),
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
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
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (int i = 0; i < 5; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1.2,
                                ),
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 16,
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
                ),

                // 5. Top-Right Back Button (mounted inside painted right octagonal plate)
                Positioned(
                  left: w * 0.835,
                  top: h * 0.028,
                  width: w * 0.155,
                  height: h * 0.056,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(10),
                      child: const Center(
                        child: Icon(
                          LucideIcons.arrowRight,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 6. Left Floating Card — Unique Skill PNG & 3 Mini Bars (inside painted card)
                Positioned(
                  left: w * 0.052,
                  top: h * 0.270,
                  width: w * 0.194,
                  height: h * 0.206,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = 1),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Column(
                        children: <Widget>[
                          // Real Skill PNG centered DEAD-CENTER inside the painted gold circle
                          SizedBox(
                            height: h * 0.082,
                            child: Center(
                              child: ClipOval(
                                child: Image.asset(
                                  _heroSkillAsset(def, 0),
                                  width: (w * 0.115).clamp(38.0, 56.0),
                                  height: (w * 0.115).clamp(38.0, 56.0),
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                  errorBuilder: (
                                    BuildContext _,
                                    Object _,
                                    StackTrace? _,
                                  ) =>
                                      Icon(
                                    def.icon,
                                    size: 24,
                                    color: const Color(0xFFF5C451),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: (w * 0.18).clamp(56.0, 96.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      isArabic
                                          ? 'القدرة الفريدة'
                                          : 'Unique Skill',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFF91D5F7),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      isArabic
                                          ? uniqueSkill.nameAr
                                          : uniqueSkill.nameEn,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.0,
                                        fontWeight: FontWeight.w700,
                                        height: 1.15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _MiniTacticalBar(
                                      label: isArabic ? 'القوة' : 'ATK',
                                      ratio: (level / 60).clamp(0.18, 1.0),
                                      color: const Color(0xFFF5C451),
                                    ),
                                    const SizedBox(height: 2),
                                    _MiniTacticalBar(
                                      label: isArabic ? 'الدفاع' : 'DEF',
                                      ratio: (stars / 5).clamp(0.2, 1.0),
                                      color: const Color(0xFF38BDF8),
                                    ),
                                    const SizedBox(height: 2),
                                    _MiniTacticalBar(
                                      label: isArabic ? 'المستوى' : 'LVL',
                                      ratio: xpRatio.clamp(0.12, 1.0),
                                      color: const Color(0xFF34D399),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 7. Right 3 Stacked Stat Shields (mounted inside painted shields)
                Positioned(
                  left: w * 0.780,
                  top: h * 0.244,
                  width: w * 0.168,
                  height: h * 0.094,
                  child: _TemplateStatContent(
                    icon: LucideIcons.swords,
                    value: NumberFormatter.full(attackScore),
                    label: isArabic ? 'الهجوم' : 'Attack',
                  ),
                ),
                Positioned(
                  left: w * 0.780,
                  top: h * 0.356,
                  width: w * 0.168,
                  height: h * 0.094,
                  child: _TemplateStatContent(
                    icon: LucideIcons.shield,
                    value: NumberFormatter.full(defenseScore),
                    label: isArabic ? 'الدفاع' : 'Defense',
                  ),
                ),
                Positioned(
                  left: w * 0.780,
                  top: h * 0.468,
                  width: w * 0.168,
                  height: h * 0.094,
                  child: _TemplateStatContent(
                    icon: LucideIcons.users,
                    value: NumberFormatter.compact(marchCap),
                    label: isArabic ? 'المسيرة' : 'March',
                  ),
                ),

                // 8. Floating Gold Combat Power Ribbon (mounted inside painted crest)
                Positioned(
                  left: w * 0.235,
                  top: h * 0.684,
                  width: w * 0.530,
                  height: h * 0.044,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              LucideIcons.shield,
                              size: 14,
                              color: Color(0xFFF5C451),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isArabic
                                  ? 'قوة القتال: ${NumberFormatter.full(power)}'
                                  : 'Combat Power: ${NumberFormatter.full(power)}',
                              style: AppTypography.tabular(
                                textTheme.titleSmall!.copyWith(
                                  color: const Color(0xFFF6D983),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 9. Emerald Upgrade Button (mounted inside painted green-gold button)
                Positioned(
                  left: w * 0.086,
                  top: h * 0.742,
                  width: w * 0.226,
                  height: h * 0.043,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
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
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic ? 'تطوير' : 'Upgrade',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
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

                // 10. Level + XP Readout & Live Fill Bar (inside painted EXP groove)
                Positioned(
                  left: w * 0.352,
                  top: h * 0.730,
                  width: w * 0.562,
                  height: h * 0.058,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: (w * 0.562).clamp(160.0, 320.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  isArabic ? 'المستوى $level' : 'Level $level',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${NumberFormatter.compact(xp)}/${NumberFormatter.compact(xpNeeded)}',
                                style: AppTypography.tabular(
                                  textTheme.labelSmall!.copyWith(
                                    color: const Color(0xFF8CD3F5),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: xpRatio.clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: Colors.transparent,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF2CC5D8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 11. Four Circular Tab Rings (real generated PNGs inside painted circles)
                Positioned(
                  left: w * 0.105,
                  top: h * 0.798,
                  width: w * 0.165,
                  height: h * 0.082,
                  child: _TemplateCircleTab(
                    buttonKey: const Key('hero_tab_garrison'),
                    assetPath: 'assets/images/ui_actions/btn_peace_shield.png',
                    icon: LucideIcons.shield,
                    label: isArabic ? 'الحامية' : 'Garrison',
                    active: _selectedTab == 3,
                    onTap: () => setState(() => _selectedTab = 3),
                  ),
                ),
                Positioned(
                  left: w * 0.312,
                  top: h * 0.798,
                  width: w * 0.165,
                  height: h * 0.082,
                  child: _TemplateCircleTab(
                    buttonKey: const Key('hero_tab_promote'),
                    assetPath: 'assets/images/ui_actions/btn_upgrade.png',
                    icon: LucideIcons.arrowBigUpDash,
                    label: isArabic ? 'الترقية' : 'Promote',
                    active: _selectedTab == 2,
                    onTap: () => setState(() => _selectedTab = 2),
                  ),
                ),
                Positioned(
                  left: w * 0.520,
                  top: h * 0.798,
                  width: w * 0.165,
                  height: h * 0.082,
                  child: _TemplateCircleTab(
                    buttonKey: const Key('hero_tab_skills'),
                    assetPath: _heroSkillAsset(def, 0),
                    icon: LucideIcons.crosshair,
                    label: isArabic ? 'المهارات' : 'Skills',
                    active: _selectedTab == 1,
                    onTap: () => setState(() => _selectedTab = 1),
                  ),
                ),
                Positioned(
                  left: w * 0.728,
                  top: h * 0.798,
                  width: w * 0.165,
                  height: h * 0.082,
                  child: _TemplateCircleTab(
                    buttonKey: const Key('hero_tab_stats'),
                    assetPath: 'assets/images/hud/power.png',
                    icon: LucideIcons.userCheck,
                    label: isArabic ? 'الخصائص' : 'Stats',
                    active: _selectedTab == 0,
                    onTap: () => setState(() => _selectedTab = 0),
                  ),
                ),

                // 12. Bottom Scrollable Hero Roster Bar (inside painted bottom tray)
                Positioned(
                  left: w * 0.024,
                  top: h * 0.896,
                  width: w * 0.952,
                  height: h * 0.096,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: roster.length,
                    separatorBuilder: (BuildContext _, int _) =>
                        const SizedBox(width: 7),
                    itemBuilder: (BuildContext _, int idx) {
                      final HeroDefinition hDef = roster[idx];
                      final PlayerHero? hOwned =
                          heroState.heroByKey(hDef.heroKey);
                      final bool selected = hDef.heroKey == _activeHeroKey;
                      final bool unlocked =
                          hOwned != null && hOwned.isUnlocked;

                      return GestureDetector(
                        key: Key('hero_switcher_${hDef.heroKey}'),
                        onTap: () => setState(() {
                          _activeHeroKey = hDef.heroKey;
                          _selectedTab = 0;
                        }),
                        child: _ChamferedBox(
                          width: (w * 0.172).clamp(56.0, 74.0),
                          cut: 7,
                          padding: const EdgeInsets.all(2),
                          fillColors: selected
                              ? const <Color>[
                                  Color(0xFF3D3117),
                                  Color(0xFF1B160B),
                                ]
                              : const <Color>[
                                  Color(0xFF192436),
                                  Color(0xFF0D1420),
                                ],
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
                                  heroKey: hDef.heroKey,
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
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 1.5,
                                  ),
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
                                      fontSize: 8.5,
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

                // 13. Sleek Overlay Drawer when Skills / Promote / Garrison is active
                if (_selectedTab != 0)
                  Positioned(
                    left: w * 0.04,
                    right: w * 0.04,
                    top: h * 0.095,
                    bottom: h * 0.325,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xF00B1322),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.neonTechAccent
                              .withValues(alpha: 0.72),
                          width: 1.5,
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
                                    2 => isArabic
                                        ? 'ترقية وتجنيد البطل'
                                        : 'Promote',
                                    _ =>
                                      isArabic ? 'حامية المدينة' : 'Garrison',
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
            );
          },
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
            // Owned Hero Skill Books Header Strip
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF132238),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.goldPrimary.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Image.asset(
                      'assets/images/bag/hero_skill_book.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        LucideIcons.bookOpen,
                        color: AppColors.goldBright,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'كتب تطوير المهارات المتوفرة'
                          : 'Available Skill Books',
                      style: const TextStyle(
                        color: Color(0xFFD5E4F7),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${heroState.skillBooks}',
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            for (int i = 0; i < def.skills.length; i++) ...<Widget>[
              Builder(
                builder: (BuildContext context) {
                  final HeroSkillSpec skill = def.skills[i];
                  final int skillLv = owned?.skillLevelFor(skill.key) ?? 1;
                  final bool isMaxSkill = skillLv >= HeroCatalog.maxSkillLevel;
                  final int bookCost = skillLv * 2;
                  final bool canAfford =
                      isUnlocked &&
                      !isMaxSkill &&
                      (heroState.skillBooks >= bookCost || shards >= bookCost);

                  return Container(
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
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: i == 0
                                  ? AppColors.neonTechAccent
                                  : AppColors.goldBright,
                              width: 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              _heroSkillAsset(def, i),
                              fit: BoxFit.cover,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  Icon(
                                i == 0 ? LucideIcons.sparkles : def.icon,
                                color: i == 0
                                    ? AppColors.neonTechAccent
                                    : AppColors.goldBright,
                                size: 20,
                              ),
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
                                      style: textTheme.labelLarge?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0B1424),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: AppColors.goldPrimary,
                                      ),
                                    ),
                                    child: Text(
                                      'Lv.$skillLv/${HeroCatalog.maxSkillLevel}',
                                      style: const TextStyle(
                                        color: AppColors.goldBright,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isArabic ? skill.descAr : skill.descEn,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (isUnlocked && !isMaxSkill) ...<Widget>[
                                const SizedBox(height: 6),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        isArabic
                                            ? 'التكلفة: $bookCost كتاب مهارة'
                                            : 'Cost: $bookCost Skill Books',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: canAfford
                                              ? const Color(0xFF86EFAC)
                                              : const Color(0xFFFCA5A5),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(
                                      key: Key('hero_skill_upgrade_btn_$i'),
                                      onPressed: heroState.isMutating
                                          ? null
                                          : () async {
                                              final bool ok = await ref
                                                  .read(
                                                    heroControllerProvider
                                                        .notifier,
                                                  )
                                                  .upgradeHeroSkill(
                                                    heroKey: def.heroKey,
                                                    skillKey: skill.key,
                                                  );
                                              if (!context.mounted) return;
                                              final HeroesState latest = ref
                                                  .read(heroControllerProvider);
                                              final String msg = ok
                                                  ? (latest.feedbackMessage ??
                                                      'تمت ترقية المهارة بنجاح!')
                                                  : (latest.errorMessage ??
                                                      'تحتاج $bookCost كتاب مهارة للترقية.');
                                              ScaffoldMessenger.of(context)
                                                ..hideCurrentSnackBar()
                                                ..showSnackBar(
                                                  SnackBar(content: Text(msg)),
                                                );
                                            },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: canAfford
                                            ? AppColors.goldPrimary
                                            : const Color(0xFF28354B),
                                        foregroundColor: canAfford
                                            ? const Color(0xFF1A1104)
                                            : Colors.white60,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: const Size(62, 28),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        isArabic ? 'ترقية' : 'Upgrade',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (isMaxSkill)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    isArabic ? 'المستوى الأقصى ✓' : 'MAX LEVEL ✓',
                                    style: const TextStyle(
                                      color: Color(0xFF4ADE80),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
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

class _TemplateStatContent extends StatelessWidget {
  const _TemplateStatContent({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 17, color: const Color(0xFFF5C451)),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFFA2B8D1),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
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

String _heroSkillAsset(HeroDefinition def, int index) {
  final int i = index.clamp(0, 2);
  final String k = def.heroKey;
  if (k.contains('tariq') || k.contains('khalid') || k.contains('salah')) {
    return const <String>[
      'assets/images/hero_skills/tariq_iron_wall.png',
      'assets/images/hero_skills/tariq_garrison_oath.png',
      'assets/images/hero_skills/tariq_unyielding_core.png',
    ][i];
  }
  if (k.contains('layla') || k.contains('amira') || k.contains('sovereign')) {
    return const <String>[
      'assets/images/hero_skills/layla_steel_salvo.png',
      'assets/images/hero_skills/layla_supreme_guard.png',
      'assets/images/hero_skills/layla_titan_pulse.png',
    ][i];
  }
  if (k.contains('zaid') || k.contains('rami') || k.contains('eagle')) {
    return const <String>[
      'assets/images/hero_skills/zaid_armor_breach.png',
      'assets/images/hero_skills/zaid_overclock.png',
      'assets/images/hero_skills/zaid_zero_day.png',
    ][i];
  }
  if (k.contains('noor') || k.contains('dina')) {
    return const <String>[
      'assets/images/hero_skills/noor_encrypted_aegis.png',
      'assets/images/hero_skills/noor_phantom_mask.png',
      'assets/images/hero_skills/noor_signal_mirage.png',
    ][i];
  }
  if (k.contains('karim') || k.contains('faisal') || k.contains('titan')) {
    return const <String>[
      'assets/images/hero_skills/karim_flash_tempo.png',
      'assets/images/hero_skills/karim_swift_column.png',
      'assets/images/hero_skills/karim_viral_strike.png',
    ][i];
  }
  if (k.contains('salma') || k.contains('reem')) {
    return const <String>[
      'assets/images/hero_skills/salma_demoralize.png',
      'assets/images/hero_skills/salma_resilience.png',
      'assets/images/hero_skills/salma_spark_dash.png',
    ][i];
  }
  if (k.contains('omar') || k.contains('sami') || k.contains('qasr')) {
    return const <String>[
      'assets/images/hero_skills/omar_heavy_ram.png',
      'assets/images/hero_skills/omar_hull_plate.png',
      'assets/images/hero_skills/omar_trap_crusher.png',
    ][i];
  }
  return const <String>[
    'assets/images/hero_skills/hana_convoy_guard.png',
    'assets/images/hero_skills/hana_mega_freight.png',
    'assets/images/hero_skills/hana_rapid_extract.png',
  ][i];
}

class _TemplateCircleTab extends StatelessWidget {
  const _TemplateCircleTab({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.assetPath,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: buttonKey,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? const Color(0x4438BDF8)
                    : Colors.transparent,
                border: active
                    ? Border.all(color: const Color(0xFFF5C451), width: 1.8)
                    : null,
              ),
              child: assetPath != null
                  ? ClipOval(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Image.asset(
                          assetPath!,
                          fit: BoxFit.cover,
                          errorBuilder: (
                            BuildContext _,
                            Object _,
                            StackTrace? _,
                          ) =>
                              Icon(
                            icon,
                            size: 18,
                            color: active
                                ? const Color(0xFFF6E7C3)
                                : const Color(0xFF9FB5CE),
                          ),
                        ),
                      ),
                    )
                  : Icon(
                      icon,
                      size: 18,
                      color: active
                          ? const Color(0xFFF6E7C3)
                          : const Color(0xFF9FB5CE),
                    ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                color:
                    active ? const Color(0xFFF6E7C3) : const Color(0xFF9FB5CE),
              ),
            ),
          ],
        ),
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
    this.cut = 8,
    this.borderWidth = 1.3,
    this.padding,
  });

  final Widget child;
  final List<Color> fillColors;
  final Color borderColor;
  final double? width;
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
