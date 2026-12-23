import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/resource_cost_strip.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/hq/presentation/widgets/conquerors_speedup_dialog.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:kom/features/vip/application/vip_controller.dart';
import 'package:kom/features/vip/domain/vip_catalog.dart';
import 'package:kom/features/vip/domain/vip_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BarracksRecruitScreen extends ConsumerStatefulWidget {
  const BarracksRecruitScreen({
    required this.unitType,
    super.key,
  });

  final UnitType unitType;

  @override
  ConsumerState<BarracksRecruitScreen> createState() =>
      _BarracksRecruitScreenState();
}

class _BarracksRecruitScreenState extends ConsumerState<BarracksRecruitScreen> {
  int _selectedTier = 1;
  int _quantity = 10;
  int _currentMaxBatch = 500;
  late final TextEditingController _qtyController = TextEditingController(
    text: '$_quantity',
  );
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final CombatState current = ref.read(combatControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && current.defense == null && !current.isLoading) {
        unawaited(
          ref.read(combatControllerProvider.notifier).initializeCombat(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      } else if (!current.isLoading) {
        unawaited(ref.read(combatControllerProvider.notifier).refreshCombat());
      }
      final HqState hqState = ref.read(hqControllerProvider);
      final int barracksLevel = _barracksLevelFor(hqState);
      int highestUnlocked = 1;
      for (int t = CombatCatalog.minTier; t <= CombatCatalog.maxTier; t++) {
        if (CombatCatalog.statsFor(widget.unitType, t)
                .requiredBarracksLevel <=
            barracksLevel) {
          highestUnlocked = t;
        }
      }
      if (highestUnlocked != _selectedTier && mounted) {
        setState(() => _selectedTier = highestUnlocked);
      }
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final CombatState cs = ref.read(combatControllerProvider);
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final bool hasActive = cs.units.any(
        (PlayerUnitStack u) =>
            u.unitType == widget.unitType && u.isTrainingActiveAt(nowUtc),
      );
      if (hasActive) {
        setState(() {});
        unawaited(
          ref.read(combatControllerProvider.notifier).syncCompletedTimersIfDue(),
        );
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _qtyController.dispose();
    super.dispose();
  }

  void _setQuantity(int next) {
    final int clamped = next.clamp(0, _currentMaxBatch);
    setState(() {
      _quantity = clamped;
    });
    final String text = '$clamped';
    if (_qtyController.text != text) {
      _qtyController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  int _barracksLevelFor(HqState hqState) {
    final String key = widget.unitType.barracksBuildingKey;
    final String? legacyKey = switch (widget.unitType) {
      UnitType.infantry => 'guards_barracks',
      UnitType.snipers => 'hackers_barracks',
      UnitType.warMachines => 'media_barracks',
      UnitType.cargo => null,
    };
    int lvl = hqState.buildingByKey(key)?.level ?? 0;
    if (legacyKey != null) {
      lvl = math.max(lvl, hqState.buildingByKey(legacyKey)?.level ?? 0);
    }
    return lvl;
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final CombatState combatState = ref.watch(combatControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final BootState bootState = ref.watch(bootControllerProvider);
    final VipState vipState = ref.watch(vipControllerProvider);
    final ScienceBonusesSummary sciBonuses =
        ref.watch(activeScienceBonusesProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final PlayerProfile? profile =
        hqState.profile ?? combatState.profile ?? bootState.playerProfile;
    final ResourceBundle balances = ResourceBundle(
      cash: profile?.cash ?? 0,
      food: profile?.food ?? 0,
      iron: profile?.iron ?? 0,
      oil: profile?.oil ?? 0,
    );
    final int bullionBalance = profile?.bullion ?? 0;
    final int barracksLevel = _barracksLevelFor(hqState);
    final int hqLevel = profile?.hqLevel ?? 1;
    final int batchResearchCap = sciBonuses.bps('mil_batch_training_cap');
    final int maxBatch =
        500 + (hqLevel * 120) + (math.max(1, barracksLevel) * 80) + batchResearchCap;
    _currentMaxBatch = maxBatch;
    if (_quantity > maxBatch) {
      _quantity = maxBatch;
    }
    final int scienceTrainBps =
        sciBonuses.bps('${widget.unitType.key}_train_speed_bps');
    final int totalTrainSpeedBps =
        scienceTrainBps + (math.max(0, barracksLevel) * 200);

    final UnitTierSpec spec =
        CombatCatalog.tierSpec(widget.unitType, _selectedTier);
    final UnitTierStats stats =
        CombatCatalog.statsFor(widget.unitType, _selectedTier);
    final UnitTierStats maxStats =
        CombatCatalog.statsFor(widget.unitType, CombatCatalog.maxTier);
    final PlayerUnitStack? stack =
        combatState.stackFor(widget.unitType, _selectedTier);

    final int totalReadyClass = combatState.units
        .where((PlayerUnitStack u) => u.unitType == widget.unitType)
        .fold<int>(0, (int s, PlayerUnitStack u) => s + u.readyCount);

    int highestUnlockedTier = CombatCatalog.minTier;
    for (int t = CombatCatalog.minTier; t <= CombatCatalog.maxTier; t++) {
      if (CombatCatalog.statsFor(widget.unitType, t).requiredBarracksLevel <=
          barracksLevel) {
        highestUnlockedTier = t;
      }
    }
    final bool isUnlocked = barracksLevel >= stats.requiredBarracksLevel;
    final bool isSupersededTier =
        isUnlocked && _selectedTier < highestUnlockedTier;
    final bool isTrainingThis = stack?.isTrainingActiveAt(nowUtc) ?? false;
    final Duration activeRem = isTrainingThis && stack?.trainingEndsAtUtc != null
        ? stack!.trainingEndsAtUtc!.toUtc().difference(nowUtc.toUtc())
        : Duration.zero;
    final Duration safeActiveRem =
        activeRem.isNegative ? Duration.zero : activeRem;

    final int qty = _quantity;
    final ResourceBundle costBundle = stats.trainCostBundle.scaledBy(qty);
    final int rawTotalSeconds = math.max(5, stats.trainSeconds * math.max(1, qty));
    final int buffedTotalSeconds = math.max(
      5,
      (rawTotalSeconds / (1.0 + (totalTrainSpeedBps / 10000.0))).round(),
    );

    final VipTierConfig vipTier = VipCatalog.tierFor(
      profile?.vipLevel ?? vipState.vipLevel,
      tiers: vipState.tiers,
    );
    final int instantBullionCost = BullionSpeedupCalculator.costForDuration(
      Duration(seconds: qty > 0 ? buffedTotalSeconds : 0),
      config: hqState.economyGlobalConfig,
      vipFreeMinutes: vipTier.freeSpeedupMinutes,
    );

    final bool canStartTrain = !combatState.isMutating &&
        isUnlocked &&
        !isSupersededTier &&
        !isTrainingThis &&
        qty > 0 &&
        balances.canAfford(costBundle);
    final bool canInstantTrain = canStartTrain &&
        bullionBalance >= instantBullionCost;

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
              // 1. Clean Full-Height Blank AAA Military Vault Template
              Positioned.fill(
                child: Image.asset(
                  'assets/images/ui/vault_clean_template.jpg',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const ColoredBox(color: Color(0xFF080D18)),
                ),
              ),

              // 2. Top Header Title + Top-Right Back Button (inside painted bevel)
              Positioned(
                left: w * 0.14,
                right: w * 0.14,
                top: h * 0.014,
                height: h * 0.058,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          widget.unitType.barracksLabel(isArabic: isArabic),
                          style: textTheme.titleMedium?.copyWith(
                            color: const Color(0xFFF6E7C3),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          ' · Lv.$barracksLevel',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.neonTechAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: w * 0.862,
                top: h * 0.016,
                width: w * 0.120,
                height: h * 0.056,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(10),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFF6E7C3),
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Full T1–T10 Tier Selector Strip (cleanly seated inside top of vault)
              Positioned(
                left: w * 0.062,
                right: w * 0.062,
                top: h * 0.152,
                height: h * 0.056,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1322),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.borderGoldDark.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: <Widget>[
                        for (int t = CombatCatalog.minTier;
                            t <= CombatCatalog.maxTier;
                            t++)
                          Expanded(
                            child: Builder(
                              builder: (BuildContext _) {
                                final bool tierUnlocked = barracksLevel >=
                                    CombatCatalog.statsFor(widget.unitType, t)
                                        .requiredBarracksLevel;
                                final bool isSelected = _selectedTier == t;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Material(
                                    color: isSelected
                                        ? const Color(0xFF3E3016)
                                        : const Color(0xFF142136),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(7),
                                      side: BorderSide(
                                        color: isSelected
                                            ? AppColors.goldBright
                                            : (tierUnlocked
                                                ? AppColors.borderGoldDark
                                                    .withValues(alpha: 0.6)
                                                : Colors.white12),
                                        width: isSelected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: InkWell(
                                      key: Key('barracks_tier_tab_$t'),
                                      onTap: () =>
                                          setState(() => _selectedTier = t),
                                      borderRadius: BorderRadius.circular(7),
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                if (!tierUnlocked) ...<Widget>[
                                                  const Icon(
                                                    LucideIcons.lock,
                                                    size: 10,
                                                    color: Colors.white38,
                                                  ),
                                                  const SizedBox(width: 2),
                                                ],
                                                Text(
                                                  'T$t',
                                                  style: AppTypography.tabular(
                                                    textTheme.labelSmall!
                                                        .copyWith(
                                                      color: isSelected
                                                          ? const Color(
                                                              0xFFFFE7A0,
                                                            )
                                                          : (tierUnlocked
                                                              ? Colors.white
                                                              : Colors.white38),
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // 4. Main Barracks Training Showcase & Controls (clean full-height vault)
              Positioned(
                left: w * 0.058,
                right: w * 0.058,
                top: h * 0.214,
                bottom: h * 0.095,
                child: Column(
                    children: <Widget>[
                      if (combatState.isOffline) const KomOfflineBanner(),
                      if (combatState.errorMessage != null ||
                          combatState.feedbackMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: KomPanelCard(
                            padding: AppSpacing.compactPadding,
                            borderColor: combatState.errorMessage != null
                                ? AppColors.statusDanger
                                : AppColors.statusSuccess,
                            startAccentColor: combatState.errorMessage != null
                                ? AppColors.statusDanger
                                : AppColors.statusSuccess,
                            child: Text(
                              combatState.errorMessage ??
                                  combatState.feedbackMessage!,
                              style: textTheme.labelSmall?.copyWith(
                                color: combatState.errorMessage != null
                                    ? AppColors.statusDanger
                                    : AppColors.statusSuccess,
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // 1. AAA 3D Holographic Military Hangar Stage
                              Container(
                                padding: const EdgeInsetsDirectional.all(12),
                                decoration: BoxDecoration(
                                  image: const DecorationImage(
                                    image: AssetImage(
                                      'assets/images/ui/hero_stage_bg.jpg',
                                    ),
                                    fit: BoxFit.cover,
                                    colorFilter: ColorFilter.mode(
                                      Color(0x66060A12),
                                      BlendMode.darken,
                                    ),
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.goldPrimary.withValues(
                                      alpha: 0.72,
                                    ),
                                    width: 1.3,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                            // Unit Title + Tier + Owned Pill
                            Row(
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: <Color>[
                                        AppColors.goldPrimary,
                                        AppColors.goldBright,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'T$_selectedTier',
                                    style: AppTypography.tabular(
                                      textTheme.labelSmall!.copyWith(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        spec.localizedName(isArabic: isArabic),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleMedium?.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        spec.localizedWeapon(isArabic: isArabic),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppColors.neonTechAccent,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0A111D),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.goldPrimary
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Text(
                                    isArabic
                                        ? 'لديك: ${NumberFormatter.compact(stack?.readyCount ?? 0)}'
                                        : 'Owned: ${NumberFormatter.compact(stack?.readyCount ?? 0)}',
                                    style: AppTypography.tabular(
                                      textTheme.labelSmall!.copyWith(
                                        color: AppColors.goldBright,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Centered Holographic Pedestal + Large Unit Art
                            Center(
                              child: Stack(
                                alignment: Alignment.bottomCenter,
                                children: <Widget>[
                                  Container(
                                    width: 170,
                                    height: 28,
                                    margin: const EdgeInsets.only(bottom: 2),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(90),
                                      border: Border.all(
                                        color: AppColors.neonTechAccent
                                            .withValues(alpha: 0.65),
                                        width: 1.6,
                                      ),
                                      gradient: RadialGradient(
                                        colors: <Color>[
                                          AppColors.goldBright
                                              .withValues(alpha: 0.25),
                                          AppColors.neonTechAccent
                                              .withValues(alpha: 0.16),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: UnitTierAvatar(
                                      unitType: widget.unitType,
                                      tier: _selectedTier,
                                      size: 128,
                                      showTierBadge: false,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Clean 2-Column Tactical Stat Bars
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'الهجوم' : 'Attack',
                                    value: stats.attack,
                                    ratio: stats.attack /
                                        math.max(1, maxStats.attack),
                                    color: const Color(0xFF4ADE80),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'الدفاع' : 'Defense',
                                    value: stats.defense,
                                    ratio: stats.defense /
                                        math.max(1, maxStats.defense),
                                    color: const Color(0xFF38BDF8),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'الحيوية' : 'Vitality',
                                    value: stats.vitality,
                                    ratio: stats.vitality /
                                        math.max(1, maxStats.vitality),
                                    color: const Color(0xFFF59E0B),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'السرعة' : 'Speed',
                                    value: stats.speed,
                                    ratio: stats.speed /
                                        math.max(1, maxStats.speed),
                                    color: const Color(0xFFC084FC),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'القوة' : 'Power',
                                    value: stats.power,
                                    ratio: stats.power /
                                        math.max(1, maxStats.power),
                                    color: AppColors.goldBright,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _StatBarBlock(
                                    label: isArabic ? 'الحمولة' : 'Load',
                                    value: stats.loadCapacity,
                                    ratio: stats.loadCapacity /
                                        math.max(1, maxStats.loadCapacity),
                                    color: const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                            if (isSupersededTier) ...<Widget>[
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: () => setState(
                                  () => _selectedTier = highestUnlockedTier,
                                ),
                                borderRadius: AppRadii.chipRadius,
                                child: Container(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.statusSuccess
                                        .withValues(alpha: 0.14),
                                    borderRadius: AppRadii.chipRadius,
                                    border: Border.all(
                                      color: AppColors.statusSuccess
                                          .withValues(alpha: 0.65),
                                    ),
                                  ),
                                  child: Text(
                                    isArabic
                                        ? 'مُرقّى تلقائياً إلى T$highestUnlockedTier — يتم التجنيد على أعلى فئة مفتوحة (اضغط للانتقال)'
                                        : 'Auto-promoted to T$highestUnlockedTier — training is locked to highest unlocked tier (tap to switch)',
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.statusSuccess,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (!isUnlocked) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.statusDanger
                                      .withValues(alpha: 0.16),
                                  borderRadius: AppRadii.chipRadius,
                                  border: Border.all(
                                    color: AppColors.statusDanger,
                                  ),
                                ),
                                child: Text(
                                  isArabic
                                      ? 'مقفل — يتطلب ${widget.unitType.barracksLabel(isArabic: true)} المستوى ${stats.requiredBarracksLevel} (الحالي: $barracksLevel)'
                                      : 'Locked — requires ${widget.unitType.barracksLabel(isArabic: false)} Lv.${stats.requiredBarracksLevel} (Current: $barracksLevel)',
                                  textAlign: TextAlign.center,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.statusDanger,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 2. Illustrated T1..T10 Tactical Tier Card Ribbon
                      SizedBox(
                        height: 76,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: CombatCatalog.maxTier,
                          separatorBuilder: (BuildContext _, int _) =>
                              const SizedBox(width: 8),
                          itemBuilder: (BuildContext context, int idx) {
                            final int tier = idx + 1;
                            final bool selected = _selectedTier == tier;
                            final UnitTierStats tierStats =
                                CombatCatalog.statsFor(widget.unitType, tier);
                            final bool unlocked =
                                barracksLevel >= tierStats.requiredBarracksLevel;

                            return InkWell(
                              key: Key('recruit_tier_chip_$tier'),
                              onTap: () => setState(() => _selectedTier = tier),
                              borderRadius: BorderRadius.circular(11),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 64,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  gradient: selected
                                      ? const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: <Color>[
                                            Color(0xFF1D4E6E),
                                            Color(0xFF0E1B2D),
                                          ],
                                        )
                                      : const LinearGradient(
                                          colors: <Color>[
                                            Color(0xFF121A28),
                                            Color(0xFF0C121E),
                                          ],
                                        ),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.goldBright
                                        : unlocked
                                            ? AppColors.neonTechAccent
                                                .withValues(alpha: 0.35)
                                            : Colors.white12,
                                    width: selected ? 1.8 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Stack(
                                      alignment: Alignment.center,
                                      children: <Widget>[
                                        Opacity(
                                          opacity: unlocked ? 1.0 : 0.4,
                                          child: UnitTierAvatar(
                                            unitType: widget.unitType,
                                            tier: tier,
                                            size: 42,
                                            showTierBadge: false,
                                          ),
                                        ),
                                        if (!unlocked)
                                          const Icon(
                                            LucideIcons.lock,
                                            size: 16,
                                            color: AppColors.statusWarning,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'T$tier',
                                      style: AppTypography.tabular(
                                        textTheme.labelSmall!.copyWith(
                                          color: selected
                                              ? AppColors.goldBright
                                              : unlocked
                                                  ? AppColors.textPrimary
                                                  : AppColors.textSecondary,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 10.5,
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

                      // Active Queue Timer (if this tier is training right now)
                      if (isTrainingThis && stack != null) ...<Widget>[
                        const SizedBox(height: 8),
                        KomPanelCard(
                          borderColor: AppColors.neonTechAccent,
                          padding: AppSpacing.compactPadding,
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.timer,
                                size: 18,
                                color: AppColors.neonTechAccent,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isArabic
                                      ? 'قيد التجنيد (${stack.trainingCount}): ${formatCountdown(safeActiveRem, isArabic: true)}'
                                      : 'Recruiting (${stack.trainingCount}): ${formatCountdown(safeActiveRem, isArabic: false)}',
                                  style: AppTypography.tabular(
                                    textTheme.labelLarge!.copyWith(
                                      color: AppColors.neonTechAccent,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              if (stack.trainingEndsAtUtc != null) ...<Widget>[
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 34,
                                  child: ElevatedButton.icon(
                                    key: const Key(
                                      'barracks_active_speedup_button',
                                    ),
                                    onPressed: () {
                                      final int remBullion =
                                          BullionSpeedupCalculator
                                              .costForDuration(
                                        safeActiveRem,
                                        config: hqState.economyGlobalConfig,
                                      );
                                      unawaited(
                                        ConquerorsSpeedupDialog.show(
                                          context,
                                          titleAr:
                                              'تسريع تدريب ${widget.unitType.label(isArabic: true)}',
                                          titleEn:
                                              'Speed Up ${widget.unitType.label(isArabic: false)} Training',
                                          targetType: 'training',
                                          targetKey: stack.id,
                                          endsAtUtc: stack.trainingEndsAtUtc!,
                                          bullionCost: remBullion,
                                          onInstantBullionSpeedup: () => ref
                                              .read(
                                                combatControllerProvider
                                                    .notifier,
                                              )
                                              .speedupUnitTraining(
                                                unitType: stack.unitType,
                                                tier: stack.tier,
                                              ),
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.neonTechAccent
                                          .withValues(alpha: 0.22),
                                      foregroundColor: AppColors.neonTechAccent,
                                      side: const BorderSide(
                                        color: AppColors.neonTechAccent,
                                        width: 1.1,
                                      ),
                                      padding: const EdgeInsetsDirectional
                                          .symmetric(horizontal: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      elevation: 0,
                                    ),
                                    icon: const Icon(
                                      LucideIcons.fastForward,
                                      size: 14,
                                    ),
                                    label: Text(
                                      isArabic ? 'تسريع' : 'Speed Up',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: AppColors.neonTechAccent,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // 3. Bottom Recruitment Console (Cost, Slider, Buffed Time, Dual Buttons)
                      KomPanelCard(
                        elevated: true,
                        borderColor: AppColors.borderGoldDark,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            ResourceCostStrip(
                              key: const Key('recruit_resource_cost_strip'),
                              cost: costBundle,
                              balance: balances,
                              isArabic: isArabic,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                OutlinedButton(
                                  onPressed: qty > 1
                                      ? () => _setQuantity(qty - 1)
                                      : null,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(38, 38),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: const Icon(LucideIcons.minus, size: 16),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: qty.toDouble().clamp(0, maxBatch.toDouble()),
                                    min: 0,
                                    max: maxBatch.toDouble(),
                                    activeColor: AppColors.goldBright,
                                    onChanged: (double v) =>
                                        _setQuantity(v.round()),
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: qty < maxBatch
                                      ? () => _setQuantity(qty + 1)
                                      : null,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(38, 38),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: const Icon(LucideIcons.plus, size: 16),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 96,
                                  child: TextField(
                                    key: const Key('recruit_quantity_field'),
                                    controller: _qtyController,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    textDirection: TextDirection.ltr,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: AppTypography.tabular(
                                      textTheme.titleSmall!.copyWith(
                                        color: AppColors.goldBright,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      suffixText: '/$maxBatch',
                                      contentPadding:
                                          const EdgeInsetsDirectional.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                    ),
                                    onChanged: (String v) {
                                      final int parsed =
                                          int.tryParse(v.trim()) ?? 0;
                                      setState(() {
                                        _quantity = parsed.clamp(0, maxBatch);
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Original vs Buffed Duration
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                const Icon(
                                  LucideIcons.clock,
                                  size: 14,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                if (totalTrainSpeedBps > 0) ...<Widget>[
                                  Text(
                                    formatCountdown(
                                      Duration(seconds: rawTotalSeconds),
                                      isArabic: isArabic,
                                    ),
                                    style: AppTypography.tabular(
                                      textTheme.labelMedium!.copyWith(
                                        color: AppColors.textSecondary,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  formatCountdown(
                                    Duration(seconds: buffedTotalSeconds),
                                    isArabic: isArabic,
                                  ),
                                  style: AppTypography.tabular(
                                    textTheme.labelLarge!.copyWith(
                                      color: AppColors.statusSuccess,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Dual Conquerors Recruit Buttons: Recruit (Timed) | Instant Recruit (Bullion)
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: KomPrimaryButton(
                                    key: const Key('recruit_train_button'),
                                    label: isArabic ? 'تجنيد' : 'Recruit',
                                    icon: widget.unitType.icon,
                                    isExpanded: true,
                                    onPressed: canStartTrain
                                        ? () => ref
                                            .read(combatControllerProvider
                                                .notifier)
                                            .trainUnits(
                                              unitType: widget.unitType,
                                              tier: _selectedTier,
                                              quantity: qty,
                                            )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: KomAccentButton(
                                    key: const Key('recruit_instant_button'),
                                    label: instantBullionCost == 0
                                        ? (isArabic
                                            ? 'تجنيد فوري (مجاني)'
                                            : 'Instant (Free)')
                                        : (isArabic
                                            ? 'فوري ($instantBullionCost سبيكة)'
                                            : 'Instant ($instantBullionCost)'),
                                    icon: LucideIcons.zap,
                                    isExpanded: true,
                                    onPressed: canInstantTrain
                                        ? () async {
                                            final bool confirmed =
                                                await showBullionSpeedupConfirmDialog(
                                              context,
                                              isArabic: isArabic,
                                              actionTitle: isArabic
                                                  ? 'تجنيد فوري لـ $qty من ${spec.nameAr} (T$_selectedTier).'
                                                  : 'Instantly recruit $qty ${spec.nameEn} (T$_selectedTier).',
                                              bullionCost: instantBullionCost,
                                              bullionBalance: bullionBalance,
                                            );
                                            if (confirmed && mounted) {
                                              await ref
                                                  .read(
                                                    combatControllerProvider
                                                        .notifier,
                                                  )
                                                  .trainUnitsInstant(
                                                    unitType: widget.unitType,
                                                    tier: _selectedTier,
                                                    quantity: qty,
                                                    maxBullionCost:
                                                        instantBullionCost,
                                                  );
                                            }
                                          }
                                        : null,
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
                      ),
                    ],
                  ),
                ),

                // 5. Bottom 2 Painted Action Plates: Ready Count + Max Batch Quick Fill
                Positioned(
                  left: w * 0.112,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isArabic
                            ? 'جاهز: ${NumberFormatter.compact(totalReadyClass)}'
                            : 'Ready: ${NumberFormatter.compact(totalReadyClass)}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.528,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _setQuantity(maxBatch),
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic
                                ? 'الحد الأقصى ($maxBatch)'
                                : 'Max ($maxBatch)',
                            style: textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              shadows: const <Shadow>[
                                Shadow(color: Colors.black87, blurRadius: 4),
                              ],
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
}

class _StatBarBlock extends StatelessWidget {
  const _StatBarBlock({
    required this.label,
    required this.value,
    required this.ratio,
    required this.color,
  });

  final String label;
  final int value;
  final double ratio;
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
                  fontSize: 10,
                ),
              ),
            ),
            Text(
              NumberFormatter.compact(value),
              style: AppTypography.tabular(
                textTheme.labelSmall!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: AppRadii.pillRadius,
          child: LinearProgressIndicator(
            value: ratio.clamp(0.06, 1.0),
            minHeight: 5,
            backgroundColor: AppColors.bgNightSky,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
