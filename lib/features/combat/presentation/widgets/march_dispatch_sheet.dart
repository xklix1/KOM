import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/march_dispatch_screen.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MarchDispatchSheet extends ConsumerStatefulWidget {
  const MarchDispatchSheet({
    required this.marchType,
    required this.targetCoord,
    required this.targetLabel,
    this.joinRallyId,
    this.isRebelCamp = false,
    this.tileLevel = 1,
    this.targetResourceRemaining = 0,
    this.isFullScreen = false,
    super.key,
  });

  final MarchType marchType;
  final MapCoord targetCoord;
  final String targetLabel;
  final String? joinRallyId;
  final bool isRebelCamp;
  final int tileLevel;
  final int targetResourceRemaining;
  final bool isFullScreen;

  static Future<bool?> show(
    BuildContext context, {
    required MarchType marchType,
    required MapCoord targetCoord,
    required String targetLabel,
    String? joinRallyId,
    bool isRebelCamp = false,
    int tileLevel = 1,
    int targetResourceRemaining = 0,
  }) {
    return Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 140),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (
          BuildContext _,
          Animation<double> _,
          Animation<double> _,
        ) =>
            MarchDispatchScreen(
          marchType: marchType,
          targetCoord: targetCoord,
          targetLabel: targetLabel,
          joinRallyId: joinRallyId,
          isRebelCamp: isRebelCamp,
          tileLevel: tileLevel,
          targetResourceRemaining: targetResourceRemaining,
        ),
        transitionsBuilder: (
          BuildContext _,
          Animation<double> animation,
          Animation<double> _,
          Widget child,
        ) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  ConsumerState<MarchDispatchSheet> createState() => _MarchDispatchSheetState();
}

class _MarchDispatchSheetState extends ConsumerState<MarchDispatchSheet> {
  static const List<String> _romanRanks = <String>[
    'I',
    'II',
    'III',
    'IV',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
    'X',
  ];

  final Map<String, int> _selectedCounts = <String, int>{};
  final Map<String, TextEditingController> _qtyControllers =
      <String, TextEditingController>{};
  final List<String> _selectedHeroKeys = <String>[];
  final Map<int, Map<String, dynamic>> _savedPresets =
      <int, Map<String, dynamic>>{};
  int? _activePresetSlot;
  int _rallyPrepMinutes = 5;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPresets());
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final CombatState current = ref.read(combatControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && current.defense == null && !current.isLoading) {
        ref.read(combatControllerProvider.notifier).initializeCombat(
              userId: profile.id,
              fallbackProfile: profile,
            );
      }
      final HeroesState heroCurrent = ref.read(heroControllerProvider);
      if (heroCurrent.heroes.isEmpty && !heroCurrent.isLoading) {
        unawaited(ref.read(heroControllerProvider.notifier).initializeHeroes());
      }
    });
  }

  @override
  void dispose() {
    for (final TextEditingController ctrl in _qtyControllers.values) {
      ctrl.dispose();
    }
    _qtyControllers.clear();
    super.dispose();
  }

  Future<void> _loadPresets() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<int, Map<String, dynamic>> loaded =
          <int, Map<String, dynamic>>{};
      for (int slot = 1; slot <= 5; slot++) {
        final String? raw = prefs.getString('kom_dispatch_preset_$slot');
        if (raw != null && raw.isNotEmpty) {
          final dynamic decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            loaded[slot] = decoded;
          }
        }
      }
      if (mounted && loaded.isNotEmpty) {
        setState(() {
          _savedPresets
            ..clear()
            ..addAll(loaded);
        });
      }
    } catch (_) {
      // Headless tests without platform SharedPreferences mock fall back to memory
    }
  }

  Future<void> _savePreset(int slot) async {
    final Map<String, dynamic> payload = <String, dynamic>{
      'heroes': List<String>.from(_selectedHeroKeys),
      'counts': Map<String, int>.from(_selectedCounts),
    };
    setState(() {
      _savedPresets[slot] = payload;
      _activePresetSlot = slot;
    });
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('kom_dispatch_preset_$slot', jsonEncode(payload));
    } catch (_) {}
  }

  void _handlePresetTap(
    int slot, {
    required List<PlayerUnitStack> readyStacks,
    required List<PlayerHero> unlockedHeroes,
    required Set<String> busyHeroKeys,
    required int maxHeroes,
    required bool isArabic,
  }) {
    final Map<String, dynamic>? preset = _savedPresets[slot];
    if (preset == null) {
      unawaited(_savePreset(slot));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              isArabic
                  ? 'تم حفظ التشكيلة في الفتحة ${_romanPreset(slot)}'
                  : 'Saved formation into slot ${_romanPreset(slot)}',
            ),
          ),
        );
      return;
    }

    final Map<String, dynamic> countsMap =
        (preset['counts'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<String> savedHeroes = ((preset['heroes'] as List<dynamic>?) ??
            const <dynamic>[])
        .map((dynamic e) => e.toString())
        .toList();

    final Set<String> availableHeroSet = unlockedHeroes
        .where((PlayerHero h) => !busyHeroKeys.contains(h.heroKey))
        .map((PlayerHero h) => h.heroKey)
        .toSet();

    setState(() {
      _activePresetSlot = slot;
      _selectedHeroKeys
        ..clear()
        ..addAll(
          savedHeroes
              .where(availableHeroSet.contains)
              .take(maxHeroes),
        );
      for (final PlayerUnitStack s in readyStacks) {
        final String key = _stackKey(s);
        final int target =
            ((countsMap[key] as num?)?.toInt() ?? 0).clamp(0, s.readyCount);
        _selectedCounts[key] = target;
        final TextEditingController ctrl = _controllerForStack(key, target);
        final String str = '$target';
        ctrl.value = TextEditingValue(
          text: str,
          selection: TextSelection.collapsed(offset: str.length),
        );
      }
    });
  }

  String _romanPreset(int slot) =>
      slot == 1 ? '1' : _romanRanks[(slot - 1).clamp(0, 9)];

  String _romanTier(int tier) => _romanRanks[(tier - 1).clamp(0, 9)];

  TextEditingController _controllerForStack(String key, int currentValue) {
    return _qtyControllers.putIfAbsent(
      key,
      () => TextEditingController(text: '$currentValue'),
    );
  }

  void _setStackCount(
    String key,
    int value,
    int maxCount, {
    bool syncText = true,
  }) {
    final int clamped = value.clamp(0, maxCount);
    setState(() {
      _selectedCounts[key] = clamped;
    });
    if (syncText) {
      final TextEditingController ctrl = _controllerForStack(key, clamped);
      final String targetText = '$clamped';
      if (ctrl.text != targetText) {
        ctrl.value = TextEditingValue(
          text: targetText,
          selection: TextSelection.collapsed(offset: targetText.length),
        );
      }
    }
  }

  String _stackKey(PlayerUnitStack s) => '${s.unitType.key}_${s.tier}';

  List<UnitOrderEntry> _buildOrderEntries(List<PlayerUnitStack> stacks) {
    final List<UnitOrderEntry> entries = <UnitOrderEntry>[];
    for (final PlayerUnitStack s in stacks) {
      final int qty = (_selectedCounts[_stackKey(s)] ?? 0).clamp(0, s.readyCount);
      if (qty > 0) {
        entries.add(
          UnitOrderEntry(unitType: s.unitType, tier: s.tier, count: qty),
        );
      }
    }
    return entries;
  }

  void _fastPickTroops({
    required List<PlayerUnitStack> readyStacks,
    required int capacity,
  }) {
    final int currentTotal = readyStacks.fold<int>(
      0,
      (int sum, PlayerUnitStack s) =>
          sum + (_selectedCounts[_stackKey(s)] ?? 0).clamp(0, s.readyCount),
    );
    final int totalReady = readyStacks.fold<int>(
      0,
      (int sum, PlayerUnitStack s) => sum + s.readyCount,
    );
    final int targetMax = math.min(capacity, totalReady);
    final bool shouldClear = currentTotal >= targetMax && currentTotal > 0;

    final List<PlayerUnitStack> sortedDesc =
        List<PlayerUnitStack>.from(readyStacks)
          ..sort((PlayerUnitStack a, PlayerUnitStack b) {
            final int byTier = b.tier.compareTo(a.tier);
            if (byTier != 0) {
              return byTier;
            }
            return b.readyCount.compareTo(a.readyCount);
          });

    int remaining = shouldClear ? 0 : capacity;
    setState(() {
      for (final PlayerUnitStack s in sortedDesc) {
        final String key = _stackKey(s);
        final int take = remaining > 0 ? math.min(s.readyCount, remaining) : 0;
        remaining -= take;
        _selectedCounts[key] = take;
        final TextEditingController ctrl = _controllerForStack(key, take);
        final String txt = '$take';
        ctrl.value = TextEditingValue(
          text: txt,
          selection: TextSelection.collapsed(offset: txt.length),
        );
      }
    });
  }

  void _showSquadBreakdownDialog(
    BuildContext context, {
    required bool isArabic,
    required SquadEvaluation eval,
    required Duration travelEta,
    required Duration gatherEta,
    required CombatState combatState,
    required bool slotsFull,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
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
            isArabic ? 'تفاصيل التشكيلة والحملة' : 'Squad Details',
            style: textTheme.titleMedium?.copyWith(color: AppColors.goldBright),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _detailRow(
                isArabic ? 'إجمالي الجنود' : 'Total Troops',
                NumberFormatter.full(eval.totalUnits),
              ),
              _detailRow(
                isArabic ? 'القوة القتالية' : 'Combat Power',
                NumberFormatter.full(eval.totalPower),
              ),
              _detailRow(
                isArabic ? 'إجمالي الحمولة' : 'Cargo Load',
                NumberFormatter.full(eval.totalLoadCapacity),
              ),
              _detailRow(
                isArabic ? 'زمن الوصول' : 'Travel ETA',
                formatCountdown(travelEta, isArabic: isArabic),
              ),
              if (widget.marchType == MarchType.gather &&
                  gatherEta > Duration.zero)
                _detailRow(
                  isArabic ? 'زمن الجمع' : 'Gather Time',
                  formatCountdown(gatherEta, isArabic: isArabic),
                ),
              _detailRow(
                isArabic ? 'المسيرات النشطة' : 'Active Marches',
                '${combatState.activeMarches.length}/${combatState.maxMarches}',
                color: slotsFull ? AppColors.statusDanger : AppColors.goldBright,
              ),
              if (widget.isRebelCamp)
                _detailRow(
                  isArabic ? 'استهلاك الطاقة' : 'Stamina Cost',
                  '-${RebelCampCatalog.staminaCostPerAttack}',
                  color: AppColors.goldBright,
                ),
            ],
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

  Widget _detailRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          Text(
            value,
            style: AppTypography.tabular(
              TextStyle(
                color: color ?? AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CombatState combatState = ref.watch(combatControllerProvider);
    final HeroesState heroState = ref.watch(heroControllerProvider);
    final WorldMapState mapState = ref.watch(worldMapControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final ScienceBonusesSummary sciBonuses =
        ref.watch(activeScienceBonusesProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final Set<String> busyHeroKeys = <String>{
      ...heroState.busyHeroKeys,
      for (final WorldMarch m in combatState.activeMarches) ...m.heroKeys,
    };
    final List<PlayerHero> unlockedHeroes = heroState.unlockedHeroes;
    final int maxHeroes = heroState.maxMarchHeroes.clamp(2, 5);

    final List<PlayerUnitStack> readyStacks = combatState.units
        .where((PlayerUnitStack s) => s.readyCount > 0)
        .toList();
    final List<UnitOrderEntry> entries = _buildOrderEntries(readyStacks);
    final SquadEvaluation eval = CombatCalculator.evaluateSquad(entries);

    final int hqLevel = hqState.parentHqLevel.clamp(1, 30);
    final int sciMarchPct = sciBonuses.bps('mil_march_capacity_bps');
    final int baseMarchCap = 10000 +
        (hqLevel * 450) +
        (_selectedHeroKeys.length * 1200);
    final int marchCapacity =
        (baseMarchCap * (1.0 + (sciMarchPct / 10000.0))).round();

    final MapCoord origin =
        mapState.myHqCoord ?? WorldMapConfig.exchangeCoord;
    final Duration travelEta = CombatCalculator.estimateTravelDuration(
      origin: origin,
      target: widget.targetCoord,
      marchType: widget.marchType,
    );
    final int expectedCap = widget.targetResourceRemaining > 0
        ? eval.totalLoadCapacity.clamp(0, widget.targetResourceRemaining)
        : eval.totalLoadCapacity;
    final Duration gatherEta = widget.marchType == MarchType.gather
        ? CombatCalculator.estimateGatherDuration(
            targetCap: expectedCap,
            tileLevel: widget.tileLevel,
            gatherSpeedBps: sciBonuses.bps('sup_gather_speed_bps'),
          )
        : Duration.zero;
    final bool slotsFull = widget.joinRallyId == null &&
        combatState.activeMarches.length >= combatState.maxMarches;
    final bool hasShieldWarning = widget.marchType != MarchType.gather &&
        !widget.isRebelCamp &&
        (combatState.defense?.isShieldActiveAt(nowUtc) ?? false);

    return Container(
      color: const Color(0xFF0E1117),
      child: SafeArea(
        bottom: true,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool bounded = constraints.hasBoundedHeight;
            final Widget telemetryStrip = _buildTacticalTelemetryStrip(
              context,
              isArabic: isArabic,
              eval: eval,
              travelEta: travelEta,
              gatherEta: gatherEta,
              marchCapacity: marchCapacity,
            );
            final Widget heroBanner = _buildHeroBannerSection(
              context,
              isArabic: isArabic,
              unlockedHeroes: unlockedHeroes,
              busyHeroKeys: busyHeroKeys,
              maxHeroes: maxHeroes,
            );
            final Widget presetStrip = _buildPresetBar(
              context,
              readyStacks: readyStacks,
              unlockedHeroes: unlockedHeroes,
              busyHeroKeys: busyHeroKeys,
              maxHeroes: maxHeroes,
              isArabic: isArabic,
            );
            final Widget noticesBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (hasShieldWarning)
                  Container(
                    margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.statusWarning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.statusWarning),
                    ),
                    child: Text(
                      isArabic
                          ? 'تنبيه: تنفيذ عمليات هجوم أو تجسس سيلغي درع الحماية الحالي لمقرك.'
                          : 'Warning: Offensive actions drop your active Peace Shield.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.statusWarning,
                      ),
                    ),
                  ),
                if (widget.marchType == MarchType.rally &&
                    widget.joinRallyId == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                    child: Row(
                      children: <Widget>[
                        Text(
                          isArabic ? 'مدة التحضير:' : 'Rally Prep:',
                          style: textTheme.labelLarge,
                        ),
                        const SizedBox(width: 8),
                        for (final int mins in <int>[1, 5, 10])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              label: Text('${mins}m'),
                              selected: _rallyPrepMinutes == mins,
                              onSelected: (bool _) =>
                                  setState(() => _rallyPrepMinutes = mins),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );

            final Widget troopRowsContent = readyStacks.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    child: Center(
                      child: Text(
                        isArabic
                            ? 'لا توجد وحدات جاهزة في المقر حالياً — قم بتدريب القوات أولاً.'
                            : 'No ready units in HQ — train squads first.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: readyStacks.map((PlayerUnitStack s) {
                      return _buildTroopRow(context, s, isArabic: isArabic);
                    }).toList(),
                  );

            final Widget footer = _buildStickyFooter(
              context,
              isArabic: isArabic,
              combatState: combatState,
              eval: eval,
              marchCapacity: marchCapacity,
              travelEta: travelEta,
              gatherEta: gatherEta,
              slotsFull: slotsFull,
              readyStacks: readyStacks,
              entries: entries,
            );

            if (!bounded) {
              return SingleChildScrollView(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildTopHeaderBar(context, isArabic: isArabic),
                    telemetryStrip,
                    heroBanner,
                    presetStrip,
                    noticesBlock,
                    troopRowsContent,
                    footer,
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildTopHeaderBar(context, isArabic: isArabic),
                telemetryStrip,
                heroBanner,
                presetStrip,
                noticesBlock,
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: troopRowsContent,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: footer,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopHeaderBar(BuildContext context, {required bool isArabic}) {
    final String title = widget.joinRallyId != null
        ? (isArabic ? 'انضمام للحشد' : 'Join Rally')
        : (isArabic ? 'إرسال الحملة' : 'Dispatch');

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF1A1E28), Color(0xFF0E1219)],
        ),
        border: Border(
          bottom: BorderSide(color: Color(0xFF473A23), width: 1.4),
        ),
      ),
      child: Row(
        children: <Widget>[
          InkWell(
            key: const Key('dispatch_back_arrow'),
            onTap: () => Navigator.of(context).maybePop(false),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 44,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF5EEAD4), Color(0xFF0EA5E9)],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFBAE6FD),
                  width: 1.2,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.arrowLeft,
                size: 20,
                color: Color(0xFF042F2E),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFFF3E7C9),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                ),
                Text(
                  '${widget.marchType.label(isArabic: isArabic)} · ${widget.targetLabel} ${widget.targetCoord.formatted}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontSize: 10.5,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildTacticalTelemetryStrip(
    BuildContext context, {
    required bool isArabic,
    required SquadEvaluation eval,
    required Duration travelEta,
    required Duration gatherEta,
    required int marchCapacity,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    Widget cell({
      required IconData icon,
      required String label,
      required String value,
      required Color color,
    }) {
      return Expanded(
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 6,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0C121E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: color.withValues(alpha: 0.32),
              width: 0.9,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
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

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
      decoration: const BoxDecoration(
        color: Color(0xFF0A0E17),
        border: Border(
          bottom: BorderSide(color: Color(0xFF282218), width: 1.0),
        ),
      ),
      child: Row(
        children: <Widget>[
          cell(
            icon: LucideIcons.swords,
            label: isArabic ? 'قوة الحملة' : 'Power',
            value: NumberFormatter.compact(eval.totalPower),
            color: AppColors.goldBright,
          ),
          const SizedBox(width: 6),
          cell(
            icon: LucideIcons.clock,
            label: isArabic ? 'زمن الوصول' : 'ETA',
            value: formatCountdown(travelEta, isArabic: isArabic),
            color: const Color(0xFF38BDF8),
          ),
          const SizedBox(width: 6),
          cell(
            icon: LucideIcons.package,
            label: isArabic ? 'الحمولة' : 'Load',
            value: NumberFormatter.compact(eval.totalLoadCapacity),
            color: const Color(0xFF4ADE80),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBannerSection(
    BuildContext context, {
    required bool isArabic,
    required List<PlayerHero> unlockedHeroes,
    required Set<String> busyHeroKeys,
    required int maxHeroes,
  }) {
    if (widget.joinRallyId != null) {
      return const SizedBox.shrink();
    }

    return Container(
      key: const Key('march_hero_picker'),
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF1D1819),
            Color(0xFF14171F),
            Color(0xFF0E1117),
          ],
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Opacity(
              opacity: 0.22,
              child: Image.asset(
                GameAssets.nightMetropolisBg,
                fit: BoxFit.cover,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List<Widget>.generate(maxHeroes, (int slotIdx) {
                      final String? heroKey = slotIdx < _selectedHeroKeys.length
                          ? _selectedHeroKeys[slotIdx]
                          : null;
                      PlayerHero? hero;
                      if (heroKey != null) {
                        for (final PlayerHero h in unlockedHeroes) {
                          if (h.heroKey == heroKey) {
                            hero = h;
                            break;
                          }
                        }
                      }

                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: _OrnateDispatchHeroSlot(
                          hero: hero,
                          isArabic: isArabic,
                          onRemove: hero == null
                              ? null
                              : () {
                                  setState(() {
                                    _selectedHeroKeys.remove(hero!.heroKey);
                                  });
                                },
                          onAddTap: () {
                            final PlayerHero? firstFree = unlockedHeroes
                                .cast<PlayerHero?>()
                                .firstWhere(
                                  (PlayerHero? h) =>
                                      h != null &&
                                      !busyHeroKeys.contains(h.heroKey) &&
                                      !_selectedHeroKeys.contains(h.heroKey),
                                  orElse: () => null,
                                );
                            if (firstFree != null) {
                              setState(() {
                                if (_selectedHeroKeys.length < maxHeroes) {
                                  _selectedHeroKeys.add(firstFree.heroKey);
                                }
                              });
                            }
                          },
                        ),
                      );
                    }),
                  ),
                ),
                if (unlockedHeroes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 36,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: unlockedHeroes.map((PlayerHero hero) {
                          final HeroDefinition def = hero.definition;
                          final bool busy = busyHeroKeys.contains(hero.heroKey);
                          final bool selected =
                              _selectedHeroKeys.contains(hero.heroKey);
                          final bool atCap = !selected &&
                              _selectedHeroKeys.length >= maxHeroes;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: FilterChip(
                              key: Key('march_hero_chip_${hero.heroKey}'),
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              avatar: HeroPortraitAvatar(
                                heroKey: hero.heroKey,
                                size: 20,
                                borderColor: busy
                                    ? AppColors.textSecondary
                                    : def.accentColor,
                                borderWidth: 1.2,
                              ),
                              label: Text(
                                busy
                                    ? '${isArabic ? def.nameAr : def.nameEn} (${isArabic ? 'مشغول' : 'Busy'})'
                                    : '${isArabic ? def.nameAr : def.nameEn} Lv.${hero.level}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: busy
                                      ? AppColors.textSecondary
                                      : (selected
                                          ? AppColors.goldBright
                                          : AppColors.textPrimary),
                                ),
                              ),
                              selected: selected,
                              onSelected: busy || atCap
                                  ? null
                                  : (bool next) {
                                      setState(() {
                                        if (next) {
                                          if (_selectedHeroKeys.length <
                                                  maxHeroes &&
                                              !_selectedHeroKeys
                                                  .contains(hero.heroKey)) {
                                            _selectedHeroKeys
                                                .add(hero.heroKey);
                                          }
                                        } else {
                                          _selectedHeroKeys
                                              .remove(hero.heroKey);
                                        }
                                      });
                                    },
                              selectedColor:
                                  def.accentColor.withValues(alpha: 0.28),
                              backgroundColor: const Color(0xFF171C26),
                              side: BorderSide(
                                color: selected
                                    ? AppColors.goldBright
                                    : const Color(0xFF4F4229),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetBar(
    BuildContext context, {
    required List<PlayerUnitStack> readyStacks,
    required List<PlayerHero> unlockedHeroes,
    required Set<String> busyHeroKeys,
    required int maxHeroes,
    required bool isArabic,
  }) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF2B2823), Color(0xFF1A1D24)],
        ),
        border: Border.symmetric(
          horizontal: BorderSide(color: Color(0xFF56472B), width: 1.0),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              isArabic
                  ? 'التشكيلات (اضغط مطولاً للحفظ)'
                  : 'Presets (hold to save)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          for (int slot = 1; slot <= 5; slot++)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: GestureDetector(
                key: Key('march_preset_$slot'),
                onTap: () => _handlePresetTap(
                  slot,
                  readyStacks: readyStacks,
                  unlockedHeroes: unlockedHeroes,
                  busyHeroKeys: busyHeroKeys,
                  maxHeroes: maxHeroes,
                  isArabic: isArabic,
                ),
                onLongPress: () {
                  unawaited(_savePreset(slot));
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 2),
                        content: Text(
                          isArabic
                              ? 'تم تحديث التشكيلة ${_romanPreset(slot)}'
                              : 'Updated preset ${_romanPreset(slot)}',
                        ),
                      ),
                    );
                },
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _activePresetSlot == slot
                        ? const LinearGradient(
                            colors: <Color>[
                              Color(0xFFE0B349),
                              Color(0xFF9C721D),
                            ],
                          )
                        : const LinearGradient(
                            colors: <Color>[
                              Color(0xFF282E3A),
                              Color(0xFF141820),
                            ],
                          ),
                    border: Border.all(
                      color: _activePresetSlot == slot
                          ? const Color(0xFFFFE599)
                          : (_savedPresets.containsKey(slot)
                              ? AppColors.goldPrimary
                              : const Color(0xFF4B5563)),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    _romanPreset(slot),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: _activePresetSlot == slot
                          ? const Color(0xFF111827)
                          : (_savedPresets.containsKey(slot)
                              ? AppColors.goldBright
                              : Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTroopRow(
    BuildContext context,
    PlayerUnitStack s, {
    required bool isArabic,
  }) {
    final String key = _stackKey(s);
    final int selected = (_selectedCounts[key] ?? 0).clamp(0, s.readyCount);
    final TextEditingController qtyCtrl = _controllerForStack(key, selected);
    final UnitTierSpec spec = CombatCatalog.tierSpec(s.unitType, s.tier);
    final String? asset = GameAssets.unitTierAsset(s.unitType.key, s.tier);

    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(10, 4, 10, 4),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected > 0
              ? const <Color>[Color(0xFF172236), Color(0xFF0E1523)]
              : const <Color>[Color(0xFF121824), Color(0xFF0B0F17)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected > 0
              ? AppColors.goldPrimary.withValues(alpha: 0.72)
              : const Color(0xFF232C3D),
          width: selected > 0 ? 1.2 : 0.9,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          // Large Clash of Kings Unit Art + Roman Tier Pill
          SizedBox(
            width: 68,
            height: 70,
            child: Stack(
              children: <Widget>[
                Center(
                  child: asset != null
                      ? Image.asset(
                          asset,
                          width: 64,
                          height: 68,
                          fit: BoxFit.contain,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) =>
                                  UnitTierAvatar(
                            unitType: s.unitType,
                            tier: s.tier,
                            size: 58,
                            showTierBadge: false,
                          ),
                        )
                      : UnitTierAvatar(
                          unitType: s.unitType,
                          tier: s.tier,
                          size: 58,
                          showTierBadge: false,
                        ),
                ),
                Positioned(
                  left: 0,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1F27),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFF8C734B),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      _romanTier(s.tier),
                      style: const TextStyle(
                        color: Color(0xFFF3E7C9),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Top Row: Ink-brush banner name + White crisp input box + /max
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              Colors.black.withValues(alpha: 0.72),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Text(
                          spec.localizedName(isArabic: isArabic),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFE5E7EB),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 84,
                      height: 30,
                      child: TextField(
                        key: Key('march_input_${s.unitType.key}_${s.tier}'),
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: AppTypography.tabular(
                          const TextStyle(
                            color: Color(0xFFFDE68A),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFF0A0F1A),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          hintText: '0',
                          hintStyle: const TextStyle(color: Colors.white38),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(
                              color: AppColors.goldPrimary.withValues(alpha: 0.55),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(
                              color: AppColors.goldPrimary.withValues(alpha: 0.45),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(
                              color: AppColors.goldBright,
                              width: 1.5,
                            ),
                          ),
                        ),
                        onChanged: (String raw) {
                          final int parsed = int.tryParse(raw.trim()) ?? 0;
                          final int clamped = parsed.clamp(0, s.readyCount);
                          _setStackCount(
                            key,
                            clamped,
                            s.readyCount,
                            syncText: parsed != clamped,
                          );
                        },
                      ),
                    ),
                    InkWell(
                      key: Key('march_max_${s.unitType.key}_${s.tier}'),
                      onTap: () => _setStackCount(key, s.readyCount, s.readyCount),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Text(
                          '/${s.readyCount}',
                          style: AppTypography.tabular(
                            const TextStyle(
                              color: Color(0xFFF3F4F6),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // Bottom Row: Green '-' | Golden Slider + Brown Octagonal Thumb | Green '+'
                Row(
                  children: <Widget>[
                    _HoldRepeatStepButton(
                      key: Key('march_dec_${s.unitType.key}_${s.tier}'),
                      isAdd: false,
                      enabled: selected > 0,
                      onStep: (int mag) => _setStackCount(
                        key,
                        (_selectedCounts[key] ?? selected) - mag,
                        s.readyCount,
                      ),
                    ),
                    Expanded(
                      child: s.readyCount > 1
                          ? SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 6.5,
                                activeTrackColor: const Color(0xFFF3AA20),
                                inactiveTrackColor: const Color(0xFF222731),
                                thumbShape: const _BronzeOctagonThumbShape(),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 14,
                                ),
                              ),
                              child: Slider(
                                key: Key(
                                  'march_slider_${s.unitType.key}_${s.tier}',
                                ),
                                value: selected.toDouble().clamp(
                                      0,
                                      s.readyCount.toDouble(),
                                    ),
                                min: 0,
                                max: s.readyCount.toDouble(),
                                onChanged: (double v) => _setStackCount(
                                  key,
                                  v.round(),
                                  s.readyCount,
                                ),
                              ),
                            )
                          : Container(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              height: 6,
                              decoration: BoxDecoration(
                                color: selected > 0
                                    ? const Color(0xFFF3AA20)
                                    : const Color(0xFF222731),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                    ),
                    _HoldRepeatStepButton(
                      key: Key('march_inc_${s.unitType.key}_${s.tier}'),
                      isAdd: true,
                      enabled: selected < s.readyCount,
                      onStep: (int mag) => _setStackCount(
                        key,
                        (_selectedCounts[key] ?? selected) + mag,
                        s.readyCount,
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

  Widget _buildStickyFooter(
    BuildContext context, {
    required bool isArabic,
    required CombatState combatState,
    required SquadEvaluation eval,
    required int marchCapacity,
    required Duration travelEta,
    required Duration gatherEta,
    required bool slotsFull,
    required List<PlayerUnitStack> readyStacks,
    required List<UnitOrderEntry> entries,
  }) {
    final bool overCapacity = eval.totalUnits > marchCapacity;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF191C22), Color(0xFF0E1015)],
        ),
        border: Border(
          top: BorderSide(color: Color(0xFF4C3F28), width: 1.4),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (slotsFull)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                isArabic
                    ? 'بلغت الحد الأقصى للمسيرات المتزامنة (${combatState.maxMarches}).'
                    : 'Active march slots full (${combatState.maxMarches}).',
                style: const TextStyle(
                  color: AppColors.statusDanger,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (combatState.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                combatState.errorMessage!,
                style: const TextStyle(
                  color: AppColors.statusDanger,
                  fontSize: 11,
                ),
              ),
            ),
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.swords,
                size: 18,
                color: Color(0xFF60A5FA),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${eval.totalUnits}/$marchCapacity',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    TextStyle(
                      color: overCapacity
                          ? AppColors.statusDanger
                          : const Color(0xFFE7B963),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SquareUtilityIconButton(
                icon: LucideIcons.plus,
                tint: const Color(0xFF93C5FD),
                onTap: () => _fastPickTroops(
                  readyStacks: readyStacks,
                  capacity: marchCapacity,
                ),
              ),
              const Spacer(),
              const Icon(
                LucideIcons.package,
                size: 18,
                color: Color(0xFFD49A52),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  NumberFormatter.full(eval.totalLoadCapacity),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    const TextStyle(
                      color: Color(0xFFF3F4F6),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SquareUtilityIconButton(
                key: const Key('march_details_info_btn'),
                icon: LucideIcons.circleHelp,
                tint: const Color(0xFFD1D5DB),
                onTap: () => _showSquadBreakdownDialog(
                  context,
                  isArabic: isArabic,
                  eval: eval,
                  travelEta: travelEta,
                  gatherEta: gatherEta,
                  combatState: combatState,
                  slotsFull: slotsFull,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                flex: 10,
                child: _BeveledActionButton(
                  key: const Key('march_fast_pick_button'),
                  topColor: const Color(0xFF28894B),
                  bottomColor: const Color(0xFF14532D),
                  borderColor: const Color(0xFF4ADE80),
                  onPressed: readyStacks.isEmpty || combatState.isMutating
                      ? null
                      : () => _fastPickTroops(
                            readyStacks: readyStacks,
                            capacity: marchCapacity,
                          ),
                  child: Text(
                    isArabic ? 'تعبئة سريعة' : 'Fast Pick',
                    style: const TextStyle(
                      color: Color(0xFFECFDF5),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 11,
                child: _BeveledActionButton(
                  key: const Key('dispatch_march_confirm_button'),
                  topColor: const Color(0xFF2563EB),
                  bottomColor: const Color(0xFF172554),
                  borderColor: const Color(0xFF60A5FA),
                  onPressed: eval.totalUnits <= 0 ||
                          combatState.isMutating ||
                          slotsFull
                      ? null
                      : () async {
                          final CombatController notifier =
                              ref.read(combatControllerProvider.notifier);
                          final bool ok;
                          if (widget.joinRallyId != null) {
                            ok = await notifier.joinRally(
                              rallyId: widget.joinRallyId!,
                              units: entries,
                            );
                          } else if (widget.marchType == MarchType.rally) {
                            ok = await notifier.launchRally(
                              targetX: widget.targetCoord.x,
                              targetY: widget.targetCoord.y,
                              prepMinutes: _rallyPrepMinutes,
                              units: entries,
                            );
                          } else {
                            ok = await notifier.dispatchMarch(
                              marchType: widget.marchType,
                              targetX: widget.targetCoord.x,
                              targetY: widget.targetCoord.y,
                              units: entries,
                              heroKeys:
                                  List<String>.unmodifiable(_selectedHeroKeys),
                            );
                          }
                          if (ok && context.mounted) {
                            Navigator.of(context).pop(true);
                          }
                        },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.hourglass,
                        size: 16,
                        color: Color(0xFFFDE047),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          combatState.isMutating
                              ? (isArabic ? 'جارٍ الإرسال...' : 'Dispatching...')
                              : (isArabic ? 'انطلاق' : 'Dispatch'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFDE047),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (!combatState.isMutating) ...<Widget>[
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formatCountdown(travelEta, isArabic: false),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(
                              const TextStyle(
                                color: Color(0xFFBFDBFE),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrnateDispatchHeroSlot extends StatelessWidget {
  const _OrnateDispatchHeroSlot({
    required this.hero,
    required this.isArabic,
    required this.onAddTap,
    this.onRemove,
  });

  final PlayerHero? hero;
  final bool isArabic;
  final VoidCallback onAddTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    if (hero == null) {
      return GestureDetector(
        onTap: onAddTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 58,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1E28),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(0xFF6B5A3E),
                  width: 1.8,
                ),
              ),
              child: const Icon(
                LucideIcons.plus,
                color: AppColors.goldBright,
                size: 22,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isArabic ? 'اختر بطلاً' : 'Select Hero',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final HeroDefinition def = hero!.definition;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: 62,
              height: 70,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF9C7B47), Color(0xFF3E3427)],
                ),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFD6B269), width: 1.6),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: HeroPortraitAvatar(
                  heroKey: hero!.heroKey,
                  size: 62,
                  borderColor: Colors.transparent,
                  borderWidth: 0,
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: -5,
                right: -5,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: const Icon(
                      LucideIcons.minus,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              isArabic ? def.nameAr : def.nameEn,
              style: const TextStyle(
                color: Color(0xFFF3F4F6),
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Lv. ${hero!.level}',
              style: const TextStyle(
                color: Color(0xFFD1D5DB),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(
                hero!.stars.clamp(1, 5),
                (int _) => const Icon(
                  Icons.star,
                  size: 12,
                  color: Color(0xFFF59E0B),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BronzeOctagonThumbShape extends SliderComponentShape {
  const _BronzeOctagonThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(34, 24);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final Canvas canvas = context.canvas;
    const double w = 16.0;
    const double h = 11.0;
    const double cut = 5.0;
    final Path p = Path()
      ..moveTo(center.dx - w + cut, center.dy - h)
      ..lineTo(center.dx + w - cut, center.dy - h)
      ..lineTo(center.dx + w, center.dy - h + cut)
      ..lineTo(center.dx + w, center.dy + h - cut)
      ..lineTo(center.dx + w - cut, center.dy + h)
      ..lineTo(center.dx - w + cut, center.dy + h)
      ..lineTo(center.dx - w, center.dy + h - cut)
      ..lineTo(center.dx - w, center.dy - h + cut)
      ..close();

    canvas.drawPath(
      p.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.65),
    );
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF9E7037), Color(0xFF4A3115)],
        ).createShader(Rect.fromCenter(center: center, width: w * 2, height: h * 2)),
    );
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFFDFB472)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }
}

class _SquareUtilityIconButton extends StatelessWidget {
  const _SquareUtilityIconButton({
    required this.icon,
    required this.tint,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFF394254), Color(0xFF1F2530)],
          ),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFF6B7280)),
        ),
        child: Icon(icon, size: 16, color: tint),
      ),
    );
  }
}

class _BeveledActionButton extends StatelessWidget {
  const _BeveledActionButton({
    required this.topColor,
    required this.bottomColor,
    required this.borderColor,
    required this.child,
    required this.onPressed,
    super.key,
  });

  final Color topColor;
  final Color bottomColor;
  final Color borderColor;
  final Widget child;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[topColor, bottomColor],
              ),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderColor, width: 1.5),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _HoldRepeatStepButton extends StatefulWidget {
  const _HoldRepeatStepButton({
    required this.isAdd,
    required this.enabled,
    required this.onStep,
    super.key,
  });

  final bool isAdd;
  final bool enabled;
  final ValueChanged<int> onStep;

  @override
  State<_HoldRepeatStepButton> createState() => _HoldRepeatStepButtonState();
}

class _HoldRepeatStepButtonState extends State<_HoldRepeatStepButton> {
  Timer? _repeatTimer;
  int _ticks = 0;

  @override
  void dispose() {
    _stopRepeat();
    super.dispose();
  }

  void _startRepeat() {
    if (!widget.enabled) {
      return;
    }
    _stopRepeat();
    _ticks = 0;
    _repeatTimer = Timer.periodic(const Duration(milliseconds: 85), (Timer _) {
      if (!mounted || !widget.enabled) {
        _stopRepeat();
        return;
      }
      _ticks++;
      final int mag = _ticks > 16 ? 25 : (_ticks > 6 ? 5 : 1);
      widget.onStep(mag);
    });
  }

  void _stopRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
    _ticks = 0;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: widget.enabled ? (_) => _startRepeat() : null,
      onLongPressEnd: (_) => _stopRepeat(),
      onLongPressCancel: _stopRepeat,
      child: InkWell(
        onTap: widget.enabled ? () => widget.onStep(1) : null,
        borderRadius: BorderRadius.circular(4),
        child: Opacity(
          opacity: widget.enabled ? 1.0 : 0.4,
          child: Container(
            width: 30,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0xFF4ADE80), Color(0xFF15803D)],
              ),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: const Color(0xFF86EFAC),
                width: 1.2,
              ),
            ),
            child: Icon(
              widget.isAdd ? LucideIcons.plus : LucideIcons.minus,
              size: 16,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
