import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/chapters/application/story_chapters_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Option 2 ("Modern Tactical Briefing") Story Chapters & Mandatory Chapter 1 FTUE Overlay.
/// Renders:
/// 1. Floating Chapter Tracker Pill right below the top Power Crest.
/// 2. Expandable/Collapsible Chapter Missions Card (mandatory during Chapter 1, freely collapsible in Ch2+).
/// 3. Animated Cyan-Gold Reticle + Glowing Golden Tactical Sword Pointer + Tactical Officer Dialogue Box.
class TacticalFtueChaptersOverlay extends ConsumerStatefulWidget {
  const TacticalFtueChaptersOverlay({
    required this.isArabic,
    required this.onNavigateMissionAction,
    super.key,
  });

  final bool isArabic;
  final void Function(String navAction) onNavigateMissionAction;

  static const String advisorAsset = 'assets/images/ui/advisor_tactical_officer.png';
  static const String swordAsset = 'assets/images/ui/tutorial_golden_sword.png';

  @override
  ConsumerState<TacticalFtueChaptersOverlay> createState() =>
      _TacticalFtueChaptersOverlayState();
}

class _TacticalFtueChaptersOverlayState
    extends ConsumerState<TacticalFtueChaptersOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  int _welcomeStep = 0;

  static const List<({String title, String body, String cta})> _welcomeSlides =
      <({String title, String body, String cta})>[
    (
      title: 'مرحباً بك في إمبراطورية العرب!',
      body: 'أنا المستشارة العسكرية وسأرافقك خطوة بخطوة لبناء أقوى إمبراطورية عسكرية واقتصادية في المنطقة.',
      cta: 'التالي',
    ),
    (
      title: 'طوّر مدينتك، درّب جيشك، وجنّد الأبطال',
      body: 'في الفصل الأول سنتعلّم معاً تطوير الشركة الأم، تدريب المشاة، تجنيد أول بطل، جمع الموارد، وتخصيص صورتك المصغرة.',
      cta: 'التالي',
    ),
    (
      title: 'استعد لأول معركة ضد المتمردين!',
      body: 'أنهِ مهام الفصل الأول لتحصل على جائزة كبرى (500 ذهب + 5 مفاتيح تجنيد + 10 شظايا بطل) وتفتح باقي الفصول!',
      cta: 'ابدأ الآن',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  String _itemLabel(String key) {
    return switch (key) {
      'speedup_15m' => 'مسرّع 15د',
      'speedup_train_15m' => 'مسرّع تدريب 15د',
      'speedup_research_15m' => 'مسرّع أبحاث 15د',
      'speedup_heal_15m' => 'مسرّع علاج 15د',
      'speedup_60m' => 'مسرّع 60د',
      'speedup_train_60m' => 'مسرّع تدريب 60د',
      'speedup_research_60m' => 'مسرّع أبحاث 60د',
      'speedup_3h' => 'مسرّع 3س',
      'hero_shard_generic' => 'شظية بطل',
      'hero_recruit_ticket' => 'مفتاح تجنيد',
      'hero_skill_book' => 'كتاب مهارة',
      'shield_8h' => 'درع 8س',
      'shield_24h' => 'درع 24س',
      _ => key,
    };
  }

  /// Computes the on-screen alignment for the glowing Cyan-Gold Reticle + Golden Sword.
  Alignment _alignmentForSwordTarget(String target) {
    return switch (target) {
      'hq_center' => const Alignment(0.0, -0.40),
      'barracks' => const Alignment(-0.32, 0.08),
      'dock_heroes' => const Alignment(0.28, 0.84),
      'dock_map' => const Alignment(0.74, 0.82),
      'dock_alliance' => const Alignment(-0.78, 0.84),
      'collect_pill' => const Alignment(0.0, 0.64),
      'top_avatar' => const Alignment(0.76, -0.82),
      'hud_defense' => const Alignment(-0.82, -0.22),
      _ => const Alignment(0.0, -0.38),
    };
  }

  @override
  Widget build(BuildContext context) {
    final StoryChaptersState st = ref.watch(storyChaptersProvider);
    if (!st.loaded || st.allChaptersCompleted) {
      return const SizedBox.shrink();
    }

    final bool showWelcome = st.isMandatoryChapter && !st.ftueWelcomeSeen;

    return Stack(
      children: <Widget>[
        // 1. Floating Top Chapter Tracker Pill (Option 2: right below Power Crest)
        Positioned(
          top: 108,
          left: 64,
          right: 64,
          child: Center(
            child: InkWell(
              key: const Key('story_chapter_tracker_pill'),
              onTap: () {
                ref.read(storyChaptersProvider.notifier).togglePanelExpanded();
              },
              borderRadius: BorderRadius.circular(99),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xEE132542), Color(0xEE0B1424)],
                  ),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: st.claimableCount > 0
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF56CFE1),
                    width: 1.4,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      st.claimableCount > 0
                          ? LucideIcons.gift
                          : LucideIcons.compass,
                      size: 14,
                      color: st.claimableCount > 0
                          ? const Color(0xFF4ADE80)
                          : AppColors.goldBright,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${st.chapterTitleAr} • ${st.claimedMissionsCount}/${st.totalMissionsCount}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      st.isPanelExpanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                      color: const Color(0xFF56CFE1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // 2. Active Tactical Sword Pointer + Reticle (when guiding player to a target)
        if (st.showSwordGuide && st.activeSwordTarget != null && !showWelcome)
          IgnorePointer(
            child: Align(
              alignment: _alignmentForSwordTarget(st.activeSwordTarget!),
              child: AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (BuildContext _, Widget? _) {
                  final double t = _pulseCtrl.value;
                  return SizedBox(
                    width: 120,
                    height: 120,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        // Cyan-Gold Target Reticle
                        Container(
                          width: 72 + (t * 22),
                          height: 72 + (t * 22),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF56CFE1)
                                  .withValues(alpha: 0.85 - (t * 0.45)),
                              width: 2.4,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: const Color(0xFF56CFE1)
                                    .withValues(alpha: 0.35),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                        ),
                        // Bobbing Golden Tactical Sword Pointer
                        Transform.translate(
                          offset: Offset(18 - (t * 10), -22 + (t * 10)),
                          child: SizedBox(
                            width: 76,
                            height: 76,
                            child: Image.asset(
                              TacticalFtueChaptersOverlay.swordAsset,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                LucideIcons.sword,
                                color: AppColors.goldBright,
                                size: 46,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

        // 3. Expandable Option 2 Chapter Missions Panel (مهام الفصل X)
        if (st.isPanelExpanded && !showWelcome)
          Positioned(
            left: 16,
            right: 16,
            top: 152,
            bottom: 136,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _buildChapterMissionsCard(context, st),
              ),
            ),
          ),

        // 4. Bottom Tactical Officer Briefing Box (during Welcome Intro OR Active Sword Guide)
        if (showWelcome)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.55),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 112),
                  child: _buildTacticalBriefingBox(
                    context,
                    title: _welcomeSlides[_welcomeStep].title,
                    body: _welcomeSlides[_welcomeStep].body,
                    ctaLabel: _welcomeSlides[_welcomeStep].cta,
                    onCtaTap: () {
                      if (_welcomeStep < _welcomeSlides.length - 1) {
                        setState(() => _welcomeStep++);
                      } else {
                        unawaited(
                          ref
                              .read(storyChaptersProvider.notifier)
                              .completeWelcomeBriefing(),
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
          )
        else if (st.showSwordGuide && st.activeGuideMessage != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 112,
            child: _buildTacticalBriefingBox(
              context,
              title: st.chapterTitleAr,
              body: st.activeGuideMessage!,
              ctaLabel: 'تنفيذ الآن',
              secondaryLabel: 'المهام',
              onSecondaryTap: () {
                ref.read(storyChaptersProvider.notifier)
                  ..clearSwordGuide()
                  ..setPanelExpanded(true);
              },
              onCtaTap: () {
                final ChapterMissionItem? next = st.nextPendingMission;
                ref.read(storyChaptersProvider.notifier).clearSwordGuide();
                if (next != null) {
                  widget.onNavigateMissionAction(next.navAction);
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _buildChapterMissionsCard(
    BuildContext context,
    StoryChaptersState st,
  ) {
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[Color(0xF5111E36), Color(0xF50A1221)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.goldBright, width: 1.5),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0xAA000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[Color(0xFF1A3054), Color(0xFF0E1B32)],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF56CFE1), width: 1.0),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.shieldCheck,
                    color: AppColors.goldBright,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'مهام ${st.chapterTitleAr}',
                          style: const TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (st.isMandatoryChapter)
                          const Text(
                            'أكمل الفصل الأول لإتقان أساسيات اللعبة وفتح باقي الفصول',
                            style: TextStyle(
                              color: Color(0xFF8BE9FD),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!st.isMandatoryChapter)
                    IconButton(
                      tooltip: 'تصغير',
                      onPressed: () {
                        ref
                            .read(storyChaptersProvider.notifier)
                            .setPanelExpanded(false);
                      },
                      icon: const Icon(
                        LucideIcons.minimize2,
                        color: Colors.white70,
                        size: 18,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A240B),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: AppColors.goldBright),
                      ),
                      child: const Text(
                        'إجباري',
                        style: TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Progress Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: st.totalMissionsCount <= 0
                      ? 0
                      : (st.claimedMissionsCount / st.totalMissionsCount)
                          .clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: const Color(0xFF090F1C),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF56CFE1),
                  ),
                ),
              ),
            ),

            // Missions List
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                itemCount: st.missions.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (BuildContext _, int i) {
                  final ChapterMissionItem m = st.missions[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: m.claimed
                          ? const Color(0xFF0A111D)
                          : const Color(0xFF14223B),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: m.canClaim
                            ? const Color(0xFF22C55E)
                            : m.claimed
                                ? const Color(0xFF1E2D45)
                                : const Color(0xFF344D73),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                m.titleAr,
                                style: TextStyle(
                                  color: m.claimed
                                      ? Colors.white54
                                      : Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${NumberFormatter.compact(m.progress)}/${NumberFormatter.compact(m.target)}  •  ${m.rewardBullion} ذهب${m.rewardItemQty > 0 ? ' + ${m.rewardItemQty}× ${_itemLabel(m.rewardItemKey)}' : ''}',
                                style: const TextStyle(
                                  color: Color(0xFFB8CCE6),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (m.claimed)
                          const Icon(
                            LucideIcons.check,
                            color: Color(0xFF22C55E),
                            size: 18,
                          )
                        else if (m.canClaim)
                          ElevatedButton(
                            onPressed: st.isSubmitting
                                ? null
                                : () async {
                                    final String msg = await ref
                                        .read(storyChaptersProvider.notifier)
                                        .claimMission(m);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(content: Text(msg)),
                                      );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(64, 32),
                            ),
                            child: const Text(
                              'استلام',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          )
                        else
                          ElevatedButton(
                            onPressed: () {
                              ref
                                  .read(storyChaptersProvider.notifier)
                                  .startSwordGuideForMission(m);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.goldPrimary,
                              foregroundColor: const Color(0xFF1A1104),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(64, 32),
                            ),
                            child: const Text(
                              'انتقال',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Grand Chapter Reward Footer
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFF0E1A2E),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
                border: Border(
                  top: BorderSide(color: Color(0xFF6B532A)),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.trophy,
                    color: AppColors.goldBright,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'جائزة إكمال الفصل:',
                          style: TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          st.grandRewardAr,
                          style: const TextStyle(
                            color: Color(0xFFD5E4F7),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: (!st.canClaimChapterReward || st.isSubmitting)
                        ? null
                        : () async {
                            final String msg = await ref
                                .read(storyChaptersProvider.notifier)
                                .claimChapterCompletion();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(content: Text(msg)));
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: st.canClaimChapterReward
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF24324B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: Text(
                      st.canClaimChapterReward ? 'استلام الكبرى' : 'مقفل',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTacticalBriefingBox(
    BuildContext context, {
    required String title,
    required String body,
    required String ctaLabel,
    required VoidCallback onCtaTap,
    String? secondaryLabel,
    VoidCallback? onSecondaryTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xF212223E), Color(0xF20A1324)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF56CFE1),
              width: 1.4,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0xAA000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              // Female Arab Tactical Operations Officer Portrait
              Container(
                width: 78,
                height: 88,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.goldBright, width: 1.5),
                  color: const Color(0xFF0B1322),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    TacticalFtueChaptersOverlay.advisorAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      LucideIcons.userCheck,
                      color: AppColors.goldBright,
                      size: 36,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        ElevatedButton(
                          onPressed: onCtaTap,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.goldPrimary,
                            foregroundColor: const Color(0xFF1A1104),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            minimumSize: const Size(86, 34),
                          ),
                          child: Text(
                            ctaLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (secondaryLabel != null &&
                            onSecondaryTap != null) ...<Widget>[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: onSecondaryTap,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF8BE9FD),
                              side: const BorderSide(color: Color(0xFF56CFE1)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              minimumSize: const Size(64, 34),
                            ),
                            child: Text(
                              secondaryLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
