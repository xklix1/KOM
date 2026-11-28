import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HeroSkillsStageOverlay extends StatefulWidget {
  const HeroSkillsStageOverlay({
    required this.hero,
    required this.genericShards,
    required this.isMutating,
    required this.isArabic,
    required this.onRecruitOrStarTap,
    super.key,
  });

  final PlayerHero hero;
  final int genericShards;
  final bool isMutating;
  final bool isArabic;
  final VoidCallback? onRecruitOrStarTap;

  @override
  State<HeroSkillsStageOverlay> createState() => _HeroSkillsStageOverlayState();
}

class _HeroSkillsStageOverlayState extends State<HeroSkillsStageOverlay> {
  int _selectedSkillIndex = 0;

  @override
  void didUpdateWidget(covariant HeroSkillsStageOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hero.heroKey != widget.hero.heroKey) {
      _selectedSkillIndex = 0;
    }
  }

  IconData _skillIconFor(int index) {
    switch (index) {
      case 0:
        return LucideIcons.swords;
      case 1:
        return LucideIcons.shieldCheck;
      default:
        return LucideIcons.sparkles;
    }
  }

  @override
  Widget build(BuildContext context) {
    final HeroDefinition def = widget.hero.definition;
    final List<HeroSkillSpec> skills = def.skills;
    final int safeIdx = _selectedSkillIndex.clamp(0, skills.length - 1);
    final HeroSkillSpec selectedSkill = skills[safeIdx];
    final bool unlockedSkill =
        widget.hero.isUnlocked && widget.hero.stars >= selectedSkill.unlockStar;
    final int activeBps = selectedSkill.bpsAt(
      level: widget.hero.level,
      stars: widget.hero.stars,
      isUnlocked: widget.hero.isUnlocked,
    );
    final int maxBps = selectedSkill.maxPotentialBps();
    final int availShards = widget.hero.availableShards(widget.genericShards);
    final int reqShards = widget.hero.requiredShardsForNextAction;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _ConquerorsSkillNode(
                        key: const Key('hero_skill_node_0'),
                        icon: _skillIconFor(0),
                        assetPath: GameAssets.heroSkillAsset(skills[0].key),
                        badgeText: '${widget.hero.level}',
                        isUnlocked: widget.hero.isUnlocked &&
                            widget.hero.stars >= skills[0].unlockStar,
                        isSelected: safeIdx == 0,
                        accent: def.accentColor,
                        onTap: () => setState(() => _selectedSkillIndex = 0),
                      ),
                      if (skills.length > 2) ...<Widget>[
                        const SizedBox(height: 8),
                        _ConquerorsSkillNode(
                          key: const Key('hero_skill_node_2'),
                          icon: _skillIconFor(2),
                          assetPath: GameAssets.heroSkillAsset(skills[2].key),
                          badgeText: '★${skills[2].unlockStar}',
                          isUnlocked: widget.hero.isUnlocked &&
                              widget.hero.stars >= skills[2].unlockStar,
                          isSelected: safeIdx == 2,
                          accent: AppColors.goldBright,
                          onTap: () => setState(() => _selectedSkillIndex = 2),
                        ),
                      ],
                    ],
                  ),
                ),
                const Spacer(),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (skills.length > 1)
                      _ConquerorsSkillNode(
                        key: const Key('hero_skill_node_1'),
                        icon: _skillIconFor(1),
                        assetPath: GameAssets.heroSkillAsset(skills[1].key),
                        badgeText: '★${skills[1].unlockStar}',
                        isUnlocked: widget.hero.isUnlocked &&
                            widget.hero.stars >= skills[1].unlockStar,
                        isSelected: safeIdx == 1,
                        accent: AppColors.neonTechAccent,
                        onTap: () => setState(() => _selectedSkillIndex = 1),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsetsDirectional.all(10),
            decoration: BoxDecoration(
              color: AppColors.bgNightSky.withValues(alpha: 0.88),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: unlockedSkill
                    ? def.accentColor.withValues(alpha: 0.85)
                    : AppColors.borderGoldDark.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Image.asset(
                        GameAssets.heroSkillAsset(selectedSkill.key),
                        width: 20,
                        height: 20,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) => Icon(
                          _skillIconFor(safeIdx),
                          size: 16,
                          color: unlockedSkill
                              ? def.accentColor
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.isArabic
                            ? selectedSkill.nameAr
                            : selectedSkill.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: unlockedSkill
                              ? AppColors.goldBright
                              : AppColors.textSecondary,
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
                        color: (unlockedSkill
                                ? AppColors.statusSuccess
                                : AppColors.goldPrimary)
                            .withValues(alpha: 0.16),
                        borderRadius: AppRadii.pillRadius,
                      ),
                      child: Text(
                        unlockedSkill
                            ? HeroSkillSpec.formatBpsPct(
                                activeBps,
                                debuff: selectedSkill.isDebuff,
                              )
                            : '★${selectedSkill.unlockStar}',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: unlockedSkill
                                ? AppColors.statusSuccess
                                : AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.isArabic ? selectedSkill.descAr : selectedSkill.descEn,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.isArabic
                            ? 'الشظايا: $availShards/$reqShards • الأقصى ${HeroSkillSpec.formatBpsPct(maxBps, debuff: selectedSkill.isDebuff)}'
                            : 'Shards: $availShards/$reqShards • Max ${HeroSkillSpec.formatBpsPct(maxBps, debuff: selectedSkill.isDebuff)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: AppColors.goldBright,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    KomPrimaryButton(
                      key: const Key('hero_recruit_or_star_btn'),
                      label: widget.hero.isMaxStars
                          ? (widget.isArabic ? 'مكتمل' : 'MAX')
                          : widget.hero.isUnlocked
                              ? (widget.isArabic ? 'ترقية النجمة' : 'Star Up')
                              : (widget.isArabic ? 'تجنيد' : 'Recruit'),
                      icon: LucideIcons.star,
                      onPressed: widget.isMutating || widget.hero.isMaxStars
                          ? null
                          : widget.onRecruitOrStarTap,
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

class _ConquerorsSkillNode extends StatelessWidget {
  const _ConquerorsSkillNode({
    required this.icon,
    required this.badgeText,
    required this.isUnlocked,
    required this.isSelected,
    required this.accent,
    required this.onTap,
    this.assetPath,
    super.key,
  });

  final IconData icon;
  final String? assetPath;
  final String badgeText;
  final bool isUnlocked;
  final bool isSelected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isUnlocked
                    ? <Color>[
                        accent.withValues(alpha: 0.36),
                        AppColors.hudPanelDark,
                      ]
                    : const <Color>[
                        Color(0xCC161C29),
                        Color(0xDD0B0F18),
                      ],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? AppColors.goldBright
                    : (isUnlocked ? accent : AppColors.borderGoldDark),
                width: isSelected ? 2.2 : 1.3,
              ),
              boxShadow: isSelected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: AppColors.goldBright.withValues(alpha: 0.42),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: !isUnlocked
                ? Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (assetPath != null)
                        Opacity(
                          opacity: 0.35,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              assetPath!,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      const Icon(
                        LucideIcons.lock,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  )
                : (assetPath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          assetPath!,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (
                            BuildContext _,
                            Object _,
                            StackTrace? _,
                          ) =>
                              Icon(
                            icon,
                            size: 23,
                            color: AppColors.goldBright,
                          ),
                        ),
                      )
                    : Icon(
                        icon,
                        size: 23,
                        color: AppColors.goldBright,
                      )),
          ),
          PositionedDirectional(
            bottom: -4,
            end: -4,
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 5,
                vertical: 1,
              ),
              decoration: BoxDecoration(
                color: AppColors.bgNightSky,
                borderRadius: AppRadii.pillRadius,
                border: Border.all(
                  color: isUnlocked ? AppColors.goldPrimary : AppColors.borderGoldDark,
                ),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HeroHonorsWheelOverlay extends StatelessWidget {
  const HeroHonorsWheelOverlay({
    required this.hero,
    required this.isMutating,
    required this.isArabic,
    required this.onAssignGarrison,
    super.key,
  });

  final PlayerHero hero;
  final bool isMutating;
  final bool isArabic;
  final ValueChanged<int?> onAssignGarrison;

  @override
  Widget build(BuildContext context) {
    final HeroDefinition def = hero.definition;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      color: AppColors.bgNightSky.withValues(alpha: 0.72),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints constraints) {
          final double wheelSize =
              math.min(200.0, math.max(132.0, constraints.maxHeight - 88));
          final double radius = wheelSize * 0.40;
          final double nodeSize = wheelSize >= 170 ? 52.0 : 44.0;

          final List<({String label, String val, Color color, IconData icon, bool active})>
              nodes = <({
                String label,
                String val,
                Color color,
                IconData icon,
                bool active,
              })>[
            (
              label: '★1',
              val: HeroSkillSpec.formatBpsPct(
                def.skills[0].bpsAt(
                  level: hero.level,
                  stars: hero.stars,
                  isUnlocked: hero.isUnlocked,
                ),
                debuff: def.skills[0].isDebuff,
              ),
              color: def.accentColor,
              icon: LucideIcons.award,
              active: hero.isUnlocked,
            ),
            (
              label: '★2',
              val: hero.stars >= 2 && hero.isUnlocked
                  ? HeroSkillSpec.formatBpsPct(
                      def.skills[1].bpsAt(
                        level: hero.level,
                        stars: hero.stars,
                        isUnlocked: hero.isUnlocked,
                      ),
                      debuff: def.skills[1].isDebuff,
                    )
                  : (isArabic ? 'مقفل' : 'Locked'),
              color: AppColors.neonTechAccent,
              icon: LucideIcons.shield,
              active: hero.isUnlocked && hero.stars >= 2,
            ),
            (
              label: '★4',
              val: hero.stars >= 4 && hero.isUnlocked
                  ? HeroSkillSpec.formatBpsPct(
                      def.skills[2].bpsAt(
                        level: hero.level,
                        stars: hero.stars,
                        isUnlocked: hero.isUnlocked,
                      ),
                      debuff: def.skills[2].isDebuff,
                    )
                  : (isArabic ? 'مقفل' : 'Locked'),
              color: AppColors.goldBright,
              icon: LucideIcons.crown,
              active: hero.isUnlocked && hero.stars >= 4,
            ),
            (
              label: isArabic ? 'الحامية' : 'Garrison',
              val: hero.isGarrison
                  ? '#${hero.garrisonSlot}'
                  : (isArabic ? 'احتياط' : 'Standby'),
              color: AppColors.statusSuccess,
              icon: LucideIcons.castle,
              active: hero.isGarrison,
            ),
          ];

          return SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: wheelSize + 44,
                  height: wheelSize + 24,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      CustomPaint(
                        size: Size(wheelSize, wheelSize),
                        painter: const _StoneRingPainter(
                          accent: AppColors.goldPrimary,
                        ),
                      ),
                      HeroPortraitAvatar(
                        heroKey: hero.heroKey,
                        size: wheelSize * 0.42,
                        isLocked: !hero.isUnlocked,
                        borderColor: AppColors.goldBright,
                        borderWidth: 2.2,
                      ),
                      for (int i = 0; i < nodes.length; i++)
                        Transform.translate(
                          offset: Offset(
                            radius * math.cos((-math.pi / 2) + (i * math.pi / 2)),
                            radius * math.sin((-math.pi / 2) + (i * math.pi / 2)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                width: nodeSize,
                                height: nodeSize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.hudPanelElevated,
                                  border: Border.all(
                                    color: nodes[i].active
                                        ? nodes[i].color
                                        : AppColors.borderGoldDark,
                                    width: nodes[i].active ? 2.0 : 1.2,
                                  ),
                                  boxShadow: nodes[i].active
                                      ? <BoxShadow>[
                                          BoxShadow(
                                            color: nodes[i]
                                                .color
                                                .withValues(alpha: 0.35),
                                            blurRadius: 8,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      nodes[i].icon,
                                      size: 14,
                                      color: nodes[i].active
                                          ? nodes[i].color
                                          : AppColors.textSecondary,
                                    ),
                                    Text(
                                      nodes[i].val,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: nodes[i].active
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                nodes[i].label,
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 9,
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (hero.isUnlocked)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      KomSecondaryButton(
                        key: const Key('hero_assign_garrison_1'),
                        label: isArabic ? 'حامية 1' : 'Garrison 1',
                        icon: LucideIcons.castle,
                        onPressed: !isMutating && hero.garrisonSlot != 1
                            ? () => onAssignGarrison(1)
                            : null,
                      ),
                      KomSecondaryButton(
                        key: const Key('hero_assign_garrison_2'),
                        label: isArabic ? 'حامية 2' : 'Garrison 2',
                        icon: LucideIcons.shieldCheck,
                        onPressed: !isMutating && hero.garrisonSlot != 2
                            ? () => onAssignGarrison(2)
                            : null,
                      ),
                      if (hero.isGarrison)
                        KomSecondaryButton(
                          key: const Key('hero_remove_garrison'),
                          label: isArabic ? 'إزالة' : 'Remove',
                          icon: LucideIcons.xCircle,
                          onPressed: !isMutating ? () => onAssignGarrison(null) : null,
                        ),
                    ],
                  )
                else
                  Text(
                    isArabic
                        ? 'قم بتجنيد البطل أولاً لفتح الأوسمة وتعيين الحامية.'
                        : 'Recruit this hero first to activate honors & garrison.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StoneRingPainter extends CustomPainter {
  const _StoneRingPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double rOuter = size.width * 0.44;
    final double rInner = size.width * 0.28;

    final Paint ringPaint = Paint()
      ..color = const Color(0xFF1F2736)
      ..style = PaintingStyle.stroke
      ..strokeWidth = rOuter - rInner;
    canvas.drawCircle(c, (rOuter + rInner) / 2, ringPaint);

    final Paint goldBorder = Paint()
      ..color = accent.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(c, rOuter, goldBorder);
    canvas.drawCircle(c, rInner, goldBorder);

    final Paint tickPaint = Paint()
      ..color = accent.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    for (int i = 0; i < 24; i++) {
      final double a = i * (2 * math.pi / 24);
      final Offset p1 = c + Offset(math.cos(a) * rInner, math.sin(a) * rInner);
      final Offset p2 = c + Offset(math.cos(a) * rOuter, math.sin(a) * rOuter);
      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StoneRingPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class HeroDetailsStagePanel extends StatefulWidget {
  const HeroDetailsStagePanel({
    required this.hero,
    required this.isArabic,
    required this.onSelectPartner,
    super.key,
  });

  final PlayerHero hero;
  final bool isArabic;
  final ValueChanged<String> onSelectPartner;

  @override
  State<HeroDetailsStagePanel> createState() => _HeroDetailsStagePanelState();
}

class _HeroDetailsStagePanelState extends State<HeroDetailsStagePanel> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    final HeroDefinition def = widget.hero.definition;
    final bool isAr = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final UnitType unitType = def.unitClass;
    final UnitTierStats t5 = CombatCatalog.statsFor(unitType, 5);

    return Container(
      color: AppColors.bgNightSky.withValues(alpha: 0.90),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _SubTabPill(
                  key: const Key('hero_details_subtab_0'),
                  label: isAr ? 'معلومات البطل' : 'Hero Info',
                  selected: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SubTabPill(
                  key: const Key('hero_details_subtab_1'),
                  label: isAr ? 'معلومات القوات' : 'Troop Class',
                  selected: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: _subTab == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            HeroPortraitAvatar(
                              heroKey: widget.hero.heroKey,
                              size: 54,
                              isCircular: false,
                              isLocked: !widget.hero.isUnlocked,
                              borderColor: def.rarity.color,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    isAr ? def.nameAr : def.nameEn,
                                    style: textTheme.titleMedium?.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${def.rarity.label(isArabic: isAr)} • ${unitType.label(isArabic: isAr)}',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: def.accentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _SectionHeader(
                          title: isAr ? 'موقع البطل' : 'Combat Role',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr ? def.combatRoleAr : def.combatRoleEn,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SectionHeader(
                          title: isAr ? 'مقولة البطل' : 'Signature Quote',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '«${isAr ? def.quoteAr : def.quoteEn}»',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.goldBright,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SectionHeader(
                          title: isAr ? 'مقدمة عن البطل' : 'Biography',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr ? def.loreAr : def.loreEn,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        if (def.recommendedPartnerKeys.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          _SectionHeader(
                            title: isAr
                                ? 'التشكيلات المقترحة'
                                : 'Recommended Synergies',
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: def.recommendedPartnerKeys.map((String k) {
                              final HeroDefinition partner = HeroCatalog.byKey(k);
                              return InkWell(
                                onTap: () => widget.onSelectPartner(k),
                                borderRadius: AppRadii.chipRadius,
                                child: Container(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.hudPanelDark,
                                    borderRadius: AppRadii.chipRadius,
                                    border: Border.all(
                                      color: partner.accentColor
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      HeroPortraitAvatar(
                                        heroKey: k,
                                        size: 28,
                                        isCircular: false,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isAr ? partner.nameAr : partner.nameEn,
                                        style: textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _SectionHeader(
                          title: isAr
                              ? 'تخصص القوات: ${unitType.label(isArabic: true)}'
                              : 'Unit Specialty: ${unitType.label(isArabic: false)}',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            if (unitType.counters != null)
                              _TroopChip(
                                label: isAr
                                    ? 'يتفوق على: ${unitType.counters!.label(isArabic: true)} (+15%)'
                                    : 'Counters: ${unitType.counters!.label(isArabic: false)} (+15%)',
                                color: AppColors.statusSuccess,
                              ),
                            if (unitType.counteredBy != null)
                              _TroopChip(
                                label: isAr
                                    ? 'يتأثر أمام: ${unitType.counteredBy!.label(isArabic: true)}'
                                    : 'Weak vs: ${unitType.counteredBy!.label(isArabic: false)}',
                                color: AppColors.statusDanger,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _SectionHeader(
                          title: isAr
                              ? 'خصائص الفئة الأساسية (المستوى T5)'
                              : 'Base Unit Profile (Tier 5)',
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            _TroopChip(
                              label: '${isAr ? 'الهجوم' : 'ATK'}: ${t5.attack}',
                              color: AppColors.statusDanger,
                            ),
                            _TroopChip(
                              label: '${isAr ? 'الدفاع' : 'DEF'}: ${t5.defense}',
                              color: AppColors.statusInfo,
                            ),
                            _TroopChip(
                              label: '${isAr ? 'الحيوية' : 'VIT'}: ${t5.vitality}',
                              color: AppColors.statusSuccess,
                            ),
                            _TroopChip(
                              label: '${isAr ? 'السرعة' : 'SPD'}: ${t5.speed}',
                              color: AppColors.goldBright,
                            ),
                            _TroopChip(
                              label: '${isAr ? 'التفادي' : 'EVA'}: ${t5.evasion}',
                              color: const Color(0xFFA855F7),
                            ),
                            _TroopChip(
                              label:
                                  '${isAr ? 'الحمولة' : 'Load'}: ${NumberFormatter.compact(t5.loadCapacity)}',
                              color: AppColors.goldPrimary,
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubTabPill extends StatelessWidget {
  const _SubTabPill({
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
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.chipRadius,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 7, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.goldPrimary.withValues(alpha: 0.24)
              : AppColors.hudPanelDark,
          borderRadius: AppRadii.chipRadius,
          border: Border.all(
            color: selected ? AppColors.goldBright : AppColors.borderGoldDark,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? AppColors.goldBright : AppColors.textSecondary,
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.goldPrimary.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.goldBright,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class _TroopChip extends StatelessWidget {
  const _TroopChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
