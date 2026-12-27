import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/chapters/application/story_chapters_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Option 2 ("Modern Tactical Briefing") AAA Painted Story Chapters & Mandatory Chapter 1 FTUE Overlay.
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
  static const String panelTemplateAsset = 'assets/images/ui/chapters_panel_template.jpg';
  static const String chestIconAsset = 'assets/images/ui/quest_chest_icon.png';

  /// Maps a chapter mission's swordTarget / navAction to a live canvas building key
  /// when the target is a city building (so MetropolisCityCanvas pins the sword to it).
  static String? buildingKeyForTarget(String? target, String? navAction) {
    if (navAction != null) {
      switch (navAction) {
        case 'upgrade_hq':
          return 'parent_hq';
        case 'train_infantry':
          return 'infantry_barracks';
        case 'train_snipers':
          return 'snipers_barracks';
        case 'train_war_machines':
          return 'war_machines_barracks';
        case 'train_cargo':
          return 'cargo_barracks';
        case 'open_research':
          return 'research_center';
        case 'open_hospital':
          return 'hospital';
      }
    }
    return switch (target) {
      'hq_center' => 'parent_hq',
      'barracks' => 'infantry_barracks',
      _ => null,
    };
  }

  @override
  ConsumerState<TacticalFtueChaptersOverlay> createState() =>
      _TacticalFtueChaptersOverlayState();
}

class _TacticalFtueChaptersOverlayState
    extends ConsumerState<TacticalFtueChaptersOverlay> {
  int _welcomeStep = 0;

  static const List<({String title, String body, String cta})> _welcomeSlides =
      <({String title, String body, String cta})>[
    (
      title: 'المستشارة العسكرية — إمبراطورية العرب',
      body: 'مرحباً أيها القائد! سأرافقك خطوة بخطوة لبناء أقوى إمبراطورية عسكرية واقتصادية.',
      cta: 'التالي',
    ),
    (
      title: 'خطة الفصل الأول: فجر الإمبراطورية',
      body: 'سنتعلّم معاً تطوير الشركة الأم، تدريب المشاة، تجنيد أول بطل، جمع الموارد، وتخصيص صورتك المصغرة.',
      cta: 'التالي',
    ),
    (
      title: 'جاهز لأول معركة ضد المتمردين؟',
      body: 'أكمل مهام الفصل الأول لتحصل على الجائزة الكبرى (5 مفاتيح تجنيد + 10 شظايا بطل + 4× مسرّع 60د + 500K موارد)!',
      cta: 'ابدأ الآن',
    ),
  ];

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
    final ChapterMissionItem? nextMission = st.nextPendingMission;
    final String? canvasBuildingKey = TacticalFtueChaptersOverlay.buildingKeyForTarget(
      showWelcome ? 'hq_center' : st.activeSwordTarget,
      showWelcome ? 'upgrade_hq' : nextMission?.navAction,
    );
    // Only render screen-space HUD sword when target is a HUD button (buildings are world-space locked in MetropolisCityCanvas!).
    final bool showHudSword = !showWelcome &&
        st.showSwordGuide &&
        st.activeSwordTarget != null &&
        canvasBuildingKey == null;

    return Stack(
      children: <Widget>[
        // 1. Right-Edge Collapsible Chapters Drawer Tab (never covers Power crest!)
        Positioned(
          top: 162,
          right: 0,
          child: InkWell(
            key: const Key('story_chapter_tracker_pill'),
            onTap: () {
              ref.read(storyChaptersProvider.notifier).togglePanelExpanded();
            },
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(14),
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xF2152A4A), Color(0xF20B1526)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(14),
                ),
                border: Border(
                  top: BorderSide(
                    color: st.claimableCount > 0
                        ? const Color(0xFF4ADE80)
                        : AppColors.goldBright,
                    width: 1.5,
                  ),
                  bottom: BorderSide(
                    color: st.claimableCount > 0
                        ? const Color(0xFF4ADE80)
                        : AppColors.goldBright,
                    width: 1.5,
                  ),
                  left: BorderSide(
                    color: st.claimableCount > 0
                        ? const Color(0xFF4ADE80)
                        : AppColors.goldBright,
                    width: 1.5,
                  ),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: (st.claimableCount > 0
                            ? const Color(0xFF22C55E)
                            : const Color(0xFF56CFE1))
                        .withValues(alpha: 0.35),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    st.isPanelExpanded
                        ? LucideIcons.chevronRight
                        : LucideIcons.chevronLeft,
                    size: 16,
                    color: const Color(0xFF56CFE1),
                  ),
                  const SizedBox(width: 4),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Image.asset(
                          TacticalFtueChaptersOverlay.chestIconAsset,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            LucideIcons.compass,
                            size: 18,
                            color: AppColors.goldBright,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'الفصل ${st.currentChapter}',
                        style: const TextStyle(
                          color: Color(0xFFFFF4D2),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${st.claimedMissionsCount}/${st.totalMissionsCount}',
                        style: TextStyle(
                          color: st.claimableCount > 0
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF8BE9FD),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        // 2. HUD-Space Cyan-Gold Reticle + Glowing Golden Tactical Sword Pointer (for dock/avatar targets)
        if (showHudSword)
          IgnorePointer(
            child: Align(
              alignment: _alignmentForSwordTarget(st.activeSwordTarget!),
              child: const TacticalSwordPointerWidget(),
            ),
          ),

        // 3. Slide-Out Right-Side AAA Painted Chapter Missions Panel (مهام الفصل X)
        if (st.isPanelExpanded && !showWelcome)
          Positioned(
            right: 8,
            top: 148,
            bottom: 124,
            width: (MediaQuery.sizeOf(context).width - 24).clamp(280.0, 410.0),
            child: _buildAaaChaptersPanel(context, st),
          ),

        // 4. Option 2 Tactical Officer Briefing Box (Welcome OR Sword Guide)
        if (showWelcome)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.45),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 114),
                  child: _buildOption2BriefingBox(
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
            left: 10,
            right: 10,
            bottom: 114,
            child: _buildOption2BriefingBox(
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

  Widget _buildAaaChaptersPanel(
    BuildContext context,
    StoryChaptersState st,
  ) {
    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.loose,
          children: <Widget>[
            // Painted AAA Blank Chapters Frame Background
            Positioned.fill(
              child: Image.asset(
                TacticalFtueChaptersOverlay.panelTemplateAsset,
                fit: BoxFit.fill,
                errorBuilder: (_, _, _) => const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[Color(0xFF132442), Color(0xFF0A1221)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
            ),
            // Subtle dark glass inner tint for maximum text legibility
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.goldBright.withValues(alpha: 0.75),
                    width: 1.5,
                  ),
                  color: const Color(0x6607101E),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Ornate Header Plaque Text
                  Row(
                    children: <Widget>[
                      const SizedBox(width: 28),
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            Text(
                              'مهام ${st.chapterTitleAr}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFFF0C2),
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                shadows: <Shadow>[
                                  Shadow(color: Colors.black, blurRadius: 6),
                                ],
                              ),
                            ),
                            if (st.isMandatoryChapter)
                              const Text(
                                'الفصل الأول إجباري لإتقان أساسيات اللعبة',
                                style: TextStyle(
                                  color: Color(0xFF8BE9FD),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          ref
                              .read(storyChaptersProvider.notifier)
                              .setPanelExpanded(false);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: const Color(0xAA0C172B),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.goldPrimary),
                          ),
                          child: const Icon(
                            LucideIcons.chevronRight,
                            color: AppColors.goldBright,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Progress Track
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: st.totalMissionsCount <= 0
                          ? 0
                          : (st.claimedMissionsCount / st.totalMissionsCount)
                              .clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: const Color(0xCC070E1A),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF56CFE1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Missions List
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: st.missions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (BuildContext _, int i) {
                        final ChapterMissionItem m = st.missions[i];
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: m.claimed
                                  ? const <Color>[
                                      Color(0xBB0A111D),
                                      Color(0xBB070C14),
                                    ]
                                  : const <Color>[
                                      Color(0xDD152644),
                                      Color(0xDD0D182D),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: m.canClaim
                                  ? const Color(0xFF4ADE80)
                                  : m.claimed
                                      ? const Color(0xFF23324D)
                                      : const Color(0xFF8C6D32),
                              width: m.canClaim ? 1.5 : 1.1,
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
                                            : const Color(0xFFF6F9FF),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${NumberFormatter.compact(m.progress)}/${NumberFormatter.compact(m.target)}  •  ${NumberFormatter.compact(m.rewardCash)} كاش${m.rewardItemQty > 0 ? '  •  ${m.rewardItemQty}× ${_itemLabel(m.rewardItemKey)}' : ''}',
                                      style: const TextStyle(
                                        color: Color(0xFFD5E4F7),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (m.claimed)
                                const Icon(
                                  LucideIcons.check,
                                  color: Color(0xFF4ADE80),
                                  size: 20,
                                )
                              else if (m.canClaim)
                                _AaaBeveledActionButton(
                                  label: 'استلام',
                                  isGreen: true,
                                  onTap: st.isSubmitting
                                      ? null
                                      : () async {
                                          final String msg = await ref
                                              .read(
                                                storyChaptersProvider.notifier,
                                              )
                                              .claimMission(m);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(content: Text(msg)),
                                            );
                                        },
                                )
                              else
                                _AaaBeveledActionButton(
                                  label: 'انتقال',
                                  isGreen: false,
                                  onTap: () {
                                    ref
                                        .read(storyChaptersProvider.notifier)
                                        .startSwordGuideForMission(m);
                                  },
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Grand Chapter Reward Showcase Tray
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[Color(0xDD1C2E50), Color(0xDD0E1A30)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: st.canClaimChapterReward
                            ? const Color(0xFF4ADE80)
                            : AppColors.goldBright,
                        width: 1.3,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 42,
                          height: 42,
                          child: Image.asset(
                            TacticalFtueChaptersOverlay.chestIconAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              LucideIcons.trophy,
                              color: AppColors.goldBright,
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'صندوق جائزة الفصل الكبرى:',
                                style: TextStyle(
                                  color: AppColors.goldBright,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                st.grandRewardAr,
                                style: const TextStyle(
                                  color: Color(0xFFE2EEFF),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AaaBeveledActionButton(
                          label: st.canClaimChapterReward ? 'استلام' : 'مقفل',
                          isGreen: st.canClaimChapterReward,
                          disabled: !st.canClaimChapterReward || st.isSubmitting,
                          onTap: (!st.canClaimChapterReward || st.isSubmitting)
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
                        ),
                      ],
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

  /// Option 2 Tactical Briefing Dialogue Box with Officer Portrait emerging above the top edge.
  Widget _buildOption2BriefingBox(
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
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            // Main Beveled Glassmorphic Cyan-Gold Briefing Panel
            Container(
              margin: const EdgeInsets.only(top: 26),
              padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 114, 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xF5112340), Color(0xF5091324)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF56CFE1),
                  width: 1.5,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0xBB000000),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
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
                  const SizedBox(height: 5),
                  Text(
                    body,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      _AaaBeveledActionButton(
                        label: ctaLabel,
                        isGreen: false,
                        minWidth: 96,
                        onTap: onCtaTap,
                      ),
                      if (secondaryLabel != null &&
                          onSecondaryTap != null) ...<Widget>[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: onSecondaryTap,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC0D1B33),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF56CFE1),
                              ),
                            ),
                            child: Text(
                              secondaryLabel,
                              style: const TextStyle(
                                color: Color(0xFF8BE9FD),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Emerging Female Arab Tactical Officer Portrait (protruding cleanly above top border!)
            PositionedDirectional(
              end: 6,
              top: 0,
              bottom: 2,
              child: Container(
                width: 102,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.goldBright, width: 1.8),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0xAA000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    TacticalFtueChaptersOverlay.advisorAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, _, _) => const Icon(
                      LucideIcons.userCheck,
                      color: AppColors.goldBright,
                      size: 40,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable animated Cyan-Gold Reticle + Glowing Golden Tactical Sword pointer.
/// Used both in world-space inside MetropolisCityCanvas (pinned directly onto
/// target buildings as the user pans/zooms) and in HUD-space for dock/avatar targets.
class TacticalSwordPointerWidget extends StatefulWidget {
  const TacticalSwordPointerWidget({super.key});

  @override
  State<TacticalSwordPointerWidget> createState() =>
      _TacticalSwordPointerWidgetState();
}

class _TacticalSwordPointerWidgetState extends State<TacticalSwordPointerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext _, Widget? _) {
        final double t = _ctrl.value;
        return SizedBox(
          width: 132,
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: 76 + (t * 24),
                height: 76 + (t * 24),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF56CFE1)
                        .withValues(alpha: 0.9 - (t * 0.45)),
                    width: 2.6,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: const Color(0xFF56CFE1).withValues(alpha: 0.45),
                      blurRadius: 16,
                    ),
                  ],
                ),
              ),
              Container(
                width: 56 + (t * 10),
                height: 56 + (t * 10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.goldBright
                        .withValues(alpha: 0.75 - (t * 0.35)),
                    width: 1.6,
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(22 - (t * 11), -24 + (t * 11)),
                child: SizedBox(
                  width: 82,
                  height: 82,
                  child: Image.asset(
                    TacticalFtueChaptersOverlay.swordAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      LucideIcons.sword,
                      color: AppColors.goldBright,
                      size: 48,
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

class _AaaBeveledActionButton extends StatelessWidget {
  const _AaaBeveledActionButton({
    required this.label,
    required this.isGreen,
    required this.onTap,
    this.disabled = false,
    this.minWidth = 70,
  });

  final String label;
  final bool isGreen;
  final VoidCallback? onTap;
  final bool disabled;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = disabled
        ? const <Color>[Color(0xFF2E3B52), Color(0xFF1A2233)]
        : isGreen
            ? const <Color>[
                Color(0xFF4ADE80),
                Color(0xFF16A34A),
                Color(0xFF14532D),
              ]
            : const <Color>[
                Color(0xFFF6D97C),
                Color(0xFFC9952C),
                Color(0xFF8C5D11),
              ];
    final Color borderColor = disabled
        ? const Color(0xFF475569)
        : isGreen
            ? const Color(0xFFBBF7D0)
            : const Color(0xFFFFF3C4);

    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x88000000),
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: disabled
                ? Colors.white54
                : isGreen
                    ? Colors.white
                    : const Color(0xFF1D1203),
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
