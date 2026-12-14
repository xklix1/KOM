import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/research/presentation/widgets/science_node_detail_sheet.dart';
import 'package:kom/features/research/presentation/widgets/science_tech_tree_view.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScienceHubScreen extends ConsumerStatefulWidget {
  const ScienceHubScreen({
    this.initialBranch,
    super.key,
  });

  final ScienceBranch? initialBranch;

  @override
  ConsumerState<ScienceHubScreen> createState() => _ScienceHubScreenState();
}

class _ScienceHubScreenState extends ConsumerState<ScienceHubScreen> {
  Timer? _ticker;
  ScienceBranch? _selectedBranch;

  @override
  void initState() {
    super.initState();
    _selectedBranch = widget.initialBranch;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final HqState hqState = ref.read(hqControllerProvider);
      final PlayerProfile? profile =
          hqState.profile ?? ref.read(bootControllerProvider).playerProfile;
      final PlayerBuilding? centerBuilding =
          hqState.buildingByKey('research_center');
      final int centerLevel = centerBuilding?.level ?? 1;
      if (profile != null && profile.id.isNotEmpty) {
        unawaited(
          ref.read(scienceControllerProvider.notifier).initializeScience(
                userId: profile.id,
                fallbackProfile: profile,
                fallbackCenterLevel: centerLevel,
              ),
        );
      }
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final ScienceState sState = ref.read(scienceControllerProvider);
      if (sState.activeResearchAt(nowUtc) != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _handleSpeedupActive(
    BuildContext context,
    ScienceController controller,
    ScienceState state,
    PlayerScienceProgress activeProg,
    DateTime serverNowUtc,
    bool isArabic,
  ) async {
    final ScienceTechNode? node = ScienceCatalog.byKey(activeProg.techKey);
    final Duration rem = activeProg.upgradingEndsAt != null &&
            activeProg.upgradingEndsAt!.isAfter(serverNowUtc)
        ? activeProg.upgradingEndsAt!.difference(serverNowUtc)
        : Duration.zero;
    final int cost = BullionSpeedupCalculator.costForDuration(rem);
    final bool ok = await showBullionSpeedupConfirmDialog(
      context,
      isArabic: isArabic,
      actionTitle: node?.localizedName(isArabic: isArabic) ?? activeProg.techKey,
      bullionCost: cost,
      bullionBalance: state.profile?.bullion ?? 0,
    );
    if (ok && mounted) {
      await controller.speedupResearch(activeProg.techKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ScienceState state = ref.watch(scienceControllerProvider);
    final ScienceController controller =
        ref.read(scienceControllerProvider.notifier);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final ScienceBranch? activeBranch = _selectedBranch;
    final PlayerScienceProgress? activeProg =
        state.activeResearchAt(serverNowUtc);

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          activeBranch == null
              ? (isArabic
                  ? 'المعهد الملكي للأبحاث'
                  : 'Conquerors Research Institute')
              : '${isArabic ? 'المعهد' : 'Institute'} · ${activeBranch.localizedTitle(isArabic: isArabic)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('science_sync_button'),
            tooltip: isArabic ? 'مزامنة العلوم' : 'Sync Science',
            onPressed: state.isSubmitting ? null : () => controller.syncNow(),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: state.isLoading && state.progressByKey.isEmpty
              ? const Padding(
                  padding: EdgeInsetsDirectional.all(AppSpacing.md),
                  child: Column(
                    children: <Widget>[
                      KomSkeletonCard(),
                      SizedBox(height: AppSpacing.md),
                      KomSkeletonCard(),
                    ],
                  ),
                )
              : Column(
                  children: <Widget>[
                    if (state.errorMessage != null)
                      KomOfflineBanner(message: state.errorMessage!),
                    if (state.statusMessage != null)
                      _StatusBar(
                        message: state.statusMessage!,
                        onDismiss: controller.clearMessages,
                      ),
                    _ScienceHeader(state: state, isArabic: isArabic),
                    if (activeProg != null)
                      _ActiveResearchBanner(
                        progress: activeProg,
                        bullionBalance: state.profile?.bullion ?? 0,
                        serverNowUtc: serverNowUtc,
                        isSubmitting: state.isSubmitting,
                        isArabic: isArabic,
                        onSpeedup: () => _handleSpeedupActive(
                          context,
                          controller,
                          state,
                          activeProg,
                          serverNowUtc,
                          isArabic,
                        ),
                        onCancel: () =>
                            controller.cancelResearch(activeProg.techKey),
                      ),
                    if (activeBranch == null)
                      Expanded(
                        child: _InstituteRadialHub(
                          state: state,
                          isArabic: isArabic,
                          onSelectBranch: (ScienceBranch b) {
                            setState(() => _selectedBranch = b);
                          },
                        ),
                      )
                    else ...<Widget>[
                      _buildBranchTabs(
                        context,
                        activeBranch: activeBranch,
                        isArabic: isArabic,
                      ),
                      Expanded(
                        child: ScienceTechTreeView(
                          branch: activeBranch,
                          nodes: ScienceCatalog.byBranch(activeBranch),
                          progressByKey: state.progressByKey,
                          researchCenterLevel: state.researchCenterLevel,
                          serverNowUtc: serverNowUtc,
                          isArabic: isArabic,
                          onSelectNode: (ScienceTechNode node) {
                            ScienceNodeDetailSheet.show(
                              context,
                              techKey: node.techKey,
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildBranchTabs(
    BuildContext context, {
    required ScienceBranch activeBranch,
    required bool isArabic,
  }) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark.withValues(alpha: 0.78),
        border: const Border(
          bottom: BorderSide(color: AppColors.borderGoldDark),
        ),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            key: const Key('science_back_to_hub_button'),
            tooltip: isArabic ? 'عودة إلى المعهد' : 'Back to Institute',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _selectedBranch = null),
            icon: const Icon(
              LucideIcons.layoutGrid,
              size: 18,
              color: AppColors.goldBright,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    List<Widget>.generate(ScienceBranch.values.length, (int i) {
                  final ScienceBranch br = ScienceBranch.values[i];
                  final bool selected = activeBranch == br;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: ChoiceChip(
                      key: Key('science_branch_tab_$i'),
                      avatar: Image.asset(
                        GameAssets.researchBranchAsset(br.key),
                        width: 18,
                        height: 18,
                        fit: BoxFit.contain,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) => Icon(
                          br.icon,
                          size: 15,
                          color: selected ? AppColors.bgNightSky : br.accentColor,
                        ),
                      ),
                      label: Text(br.localizedTitle(isArabic: isArabic)),
                      selected: selected,
                      selectedColor: AppColors.goldPrimary,
                      onSelected: (_) {
                        setState(() {
                          _selectedBranch = br;
                        });
                      },
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstituteRadialHub extends StatelessWidget {
  const _InstituteRadialHub({
    required this.state,
    required this.isArabic,
    required this.onSelectBranch,
  });

  final ScienceState state;
  final bool isArabic;
  final ValueChanged<ScienceBranch> onSelectBranch;

  static const List<ScienceBranch> _pentagonOrder = <ScienceBranch>[
    ScienceBranch.military,
    ScienceBranch.artOfWar,
    ScienceBranch.economy,
    ScienceBranch.support,
    ScienceBranch.defense,
  ];

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    int totalDoneLevels = 0;
    int totalMaxLevels = 0;
    for (final ScienceTechNode node in ScienceCatalog.nodes) {
      totalDoneLevels += (state.progressByKey[node.techKey]?.level ?? 0)
          .clamp(0, node.maxLevel);
      totalMaxLevels += node.maxLevel;
    }

    return LayoutBuilder(
      key: const Key('science_radial_hub'),
      builder: (BuildContext context, BoxConstraints constraints) {
        final double wheelSize = math
            .min(constraints.maxWidth - 16, math.max(300.0, constraints.maxHeight - 86))
            .clamp(288.0, 440.0);
        final double cx = wheelSize * 0.5;
        final double cy = wheelSize * 0.5;
        final double orbitR = wheelSize * 0.345;
        final double centerDiam = (wheelSize * 0.30).clamp(90.0, 132.0);
        final double nodeBoxW = (wheelSize * 0.275).clamp(84.0, 118.0);
        final double nodeBoxH = (wheelSize * 0.265).clamp(82.0, 112.0);
        final double medallionDiam = (wheelSize * 0.165).clamp(50.0, 68.0);

        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Column(
            children: <Widget>[
              Center(
                child: Container(
                  width: wheelSize,
                  height: wheelSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        AppColors.goldPrimary.withValues(alpha: 0.14),
                        const Color(0xFF151924).withValues(alpha: 0.90),
                        AppColors.bgNightSky.withValues(alpha: 0.96),
                      ],
                    ),
                    border: Border.all(
                      color: AppColors.borderGoldDark.withValues(alpha: 0.55),
                      width: 1.4,
                    ),
                  ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RadialHubAstrolabePainter(
                              center: Offset(cx, cy),
                              orbitR: orbitR,
                              branches: _pentagonOrder,
                            ),
                          ),
                        ),
                        // Central Astrolabe Core Sphere
                        Positioned(
                          left: cx - (centerDiam * 0.5),
                          top: cy - (centerDiam * 0.5),
                          width: centerDiam,
                          height: centerDiam,
                          child: Directionality(
                            textDirection:
                                isArabic ? TextDirection.rtl : TextDirection.ltr,
                            child: Container(
                              padding: const EdgeInsetsDirectional.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AppColors.goldBevelGradient,
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color:
                                        AppColors.goldBright.withValues(alpha: 0.30),
                                    blurRadius: 18,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Container(
                                padding: const EdgeInsetsDirectional.all(6),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    center: Alignment(-0.2, -0.25),
                                    colors: <Color>[
                                      Color(0xFF3E3018),
                                      Color(0xFF17130C),
                                    ],
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Image.asset(
                                      GameAssets.researchCore,
                                      width: 34,
                                      height: 34,
                                      fit: BoxFit.contain,
                                      errorBuilder: (
                                        BuildContext _,
                                        Object _,
                                        StackTrace? _,
                                      ) =>
                                          const Icon(
                                        LucideIcons.compass,
                                        size: 20,
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isArabic
                                          ? 'المعهد Lv.${state.researchCenterLevel}'
                                          : 'Lab Lv.${state.researchCenterLevel}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.tabular(
                                        textTheme.labelMedium!.copyWith(
                                          color: AppColors.goldBright,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$totalDoneLevels / $totalMaxLevels',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.tabular(
                                        textTheme.labelSmall!.copyWith(
                                          color: AppColors.textSecondary,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 5 Radial Branch Medallions
                        for (int i = 0; i < _pentagonOrder.length; i++)
                          _buildBranchNode(
                            context,
                            branch: _pentagonOrder[i],
                            index: i,
                            cx: cx,
                            cy: cy,
                            orbitR: orbitR,
                            nodeBoxW: nodeBoxW,
                            nodeBoxH: nodeBoxH,
                            medallionDiam: medallionDiam,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                ),
                child: KomPanelCard(
                  padding: AppSpacing.compactPadding,
                  borderColor: AppColors.borderGoldDark,
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.sparkles,
                        size: 16,
                        color: AppColors.goldBright,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'اختر أي فرع من المعهد الدائري لفتح شجرة التقنيات والديبفات'
                              : 'Select any radial medallion to open its tech tree',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.goldPrimary.withValues(alpha: 0.16),
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(
                            color: AppColors.goldPrimary.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          isArabic
                              ? 'المسيرات: ${state.bonuses.maxConcurrentMarches}'
                              : 'Marches: ${state.bonuses.maxConcurrentMarches}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBranchNode(
    BuildContext context, {
    required ScienceBranch branch,
    required int index,
    required double cx,
    required double cy,
    required double orbitR,
    required double nodeBoxW,
    required double nodeBoxH,
    required double medallionDiam,
  }) {
    final double angle =
        (-math.pi / 2) + (index * (2 * math.pi / _pentagonOrder.length));
    final double nx = cx + orbitR * math.cos(angle);
    final double ny = cy + orbitR * math.sin(angle);

    final List<ScienceTechNode> branchNodes = ScienceCatalog.byBranch(branch);
    int doneLv = 0;
    int maxLv = 0;
    for (final ScienceTechNode n in branchNodes) {
      doneLv +=
          (state.progressByKey[n.techKey]?.level ?? 0).clamp(0, n.maxLevel);
      maxLv += n.maxLevel;
    }

    return Positioned(
      left: nx - (nodeBoxW * 0.5),
      top: ny - (nodeBoxH * 0.5),
      width: nodeBoxW,
      height: nodeBoxH,
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: InkWell(
          key: Key('science_hub_branch_${branch.key}'),
          onTap: () => onSelectBranch(branch),
          borderRadius: AppRadii.cardRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: medallionDiam,
                height: medallionDiam,
                padding: const EdgeInsetsDirectional.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      branch.accentColor,
                      const Color(0xFF4F3B1A),
                      AppColors.goldBright.withValues(alpha: 0.75),
                    ],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: branch.accentColor.withValues(alpha: 0.30),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.25, -0.3),
                      colors: <Color>[
                        Color(0xFF282018),
                        AppColors.hudPanelDark,
                      ],
                    ),
                    border: Border.all(
                      color: branch.accentColor.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Image.asset(
                      GameAssets.researchBranchAsset(branch.key),
                      fit: BoxFit.contain,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          Icon(
                        branch.icon,
                        size: medallionDiam * 0.44,
                        color: branch.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: double.infinity,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 4,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF151822),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: branch.accentColor.withValues(alpha: 0.6),
                    width: 0.9,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      branch.localizedTitle(isArabic: isArabic),
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 9.2,
                            height: 1.15,
                          ),
                    ),
                    Text(
                      '$doneLv/$maxLv',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                              fontSize: 8.2,
                              height: 1.1,
                            ),
                      ),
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

class _RadialHubAstrolabePainter extends CustomPainter {
  const _RadialHubAstrolabePainter({
    required this.center,
    required this.orbitR,
    required this.branches,
  });

  final Offset center;
  final double orbitR;
  final List<ScienceBranch> branches;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint ringPaint = Paint()
      ..color = AppColors.goldPrimary.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, orbitR, ringPaint);
    canvas.drawCircle(
      center,
      orbitR * 0.62,
      Paint()
        ..color = AppColors.borderGoldDark.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    for (int i = 0; i < branches.length; i++) {
      final double angle =
          (-math.pi / 2) + (i * (2 * math.pi / branches.length));
      final Offset nodePos = Offset(
        center.dx + orbitR * math.cos(angle),
        center.dy + orbitR * math.sin(angle),
      );
      final Paint spokePaint = Paint()
        ..color = branches[i].accentColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;

      final Offset delta = nodePos - center;
      final double len = delta.distance;
      if (len <= 1) continue;
      final Offset dir = delta / len;
      for (double d = orbitR * 0.34; d < len - 14; d += 9.0) {
        final double endD = math.min(d + 5.0, len - 14);
        canvas.drawLine(center + dir * d, center + dir * endD, spokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RadialHubAstrolabePainter oldDelegate) =>
      oldDelegate.orbitR != orbitR || oldDelegate.center != center;
}

class _ScienceHeader extends StatelessWidget {
  const _ScienceHeader({required this.state, required this.isArabic});

  final ScienceState state;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      color: AppColors.hudPanelDark.withValues(alpha: 0.9),
      child: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xxs,
        children: <Widget>[
          if (state.profile != null) ...<Widget>[
            _metric(
              textTheme,
              icon: LucideIcons.banknote,
              color: AppColors.statusSuccess,
              value: NumberFormatter.compact(state.profile!.cash),
            ),
            _metric(
              textTheme,
              icon: LucideIcons.coins,
              color: AppColors.goldBright,
              value: NumberFormatter.full(state.profile!.bullion),
            ),
          ],
          _metric(
            textTheme,
            icon: LucideIcons.cpu,
            color: AppColors.neonTechAccent,
            value: isArabic
                ? 'مركز الأبحاث Lv ${state.researchCenterLevel}'
                : 'Center Lv ${state.researchCenterLevel}',
          ),
          _metric(
            textTheme,
            icon: LucideIcons.shield,
            color: AppColors.goldPrimary,
            value: isArabic
                ? 'قوة العلوم: ${NumberFormatter.full(state.bonuses.totalSciencePower)}'
                : 'Science Power: ${NumberFormatter.full(state.bonuses.totalSciencePower)}',
          ),
        ],
      ),
    );
  }

  Widget _metric(
    TextTheme textTheme, {
    required IconData icon,
    required Color color,
    required String value,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: color),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          value,
          style: AppTypography.tabular(
            textTheme.labelMedium!.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActiveResearchBanner extends StatelessWidget {
  const _ActiveResearchBanner({
    required this.progress,
    required this.bullionBalance,
    required this.serverNowUtc,
    required this.isSubmitting,
    required this.isArabic,
    required this.onSpeedup,
    required this.onCancel,
  });

  final PlayerScienceProgress progress;
  final int bullionBalance;
  final DateTime serverNowUtc;
  final bool isSubmitting;
  final bool isArabic;
  final VoidCallback onSpeedup;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final ScienceTechNode? node = ScienceCatalog.byKey(progress.techKey);
    final Duration rem = progress.upgradingEndsAt != null &&
            progress.upgradingEndsAt!.isAfter(serverNowUtc)
        ? progress.upgradingEndsAt!.difference(serverNowUtc)
        : Duration.zero;
    final int cost = BullionSpeedupCalculator.costForDuration(rem);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: KomPanelCard(
        elevated: true,
        borderColor: AppColors.neonTechAccent,
        padding: AppSpacing.compactPadding,
        child: Row(
          children: <Widget>[
            const Icon(
              LucideIcons.flaskConical,
              size: 18,
              color: AppColors.neonTechAccent,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    node?.localizedName(isArabic: isArabic) ?? progress.techKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    formatCountdown(rem, isArabic: isArabic),
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.labelSmall!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            KomAccentButton(
              key: const Key('banner_speedup_science_button'),
              label: isArabic ? '$cost سبيكة' : '$cost B',
              icon: LucideIcons.zap,
              onPressed: isSubmitting ? null : onSpeedup,
            ),
            const SizedBox(width: AppSpacing.xxs),
            IconButton(
              key: const Key('banner_cancel_science_button'),
              tooltip: isArabic ? 'إلغاء (50%)' : 'Cancel (50%)',
              onPressed: isSubmitting ? null : onCancel,
              icon: const Icon(
                LucideIcons.xCircle,
                color: AppColors.statusDanger,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      color: AppColors.statusSuccess.withValues(alpha: 0.16),
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.check,
            size: 16,
            color: AppColors.statusSuccess,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: const Icon(
              LucideIcons.x,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
