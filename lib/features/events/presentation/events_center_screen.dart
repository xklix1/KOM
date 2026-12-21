import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_vault_scaffold.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/events/application/events_controller.dart';
import 'package:kom/features/events/domain/events_catalog.dart';
import 'package:kom/features/events/domain/events_models.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/conquest_event_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Conquerors-style Recurring Competitive Events Center:
/// - 4 recurring events: Construction (4h), House of Wisdom (6h), Troop Training (8h), PvP Kill (24h)
/// - Wide panoramic banner + 3 tabs: تفاصيل الحدث | جوائز النقاط | جوائز الترتيب
/// - 5 illustrated 3D progressive chests on a live score progress track
/// - Illustrated reward item grids using real PNG assets (zero plain icon clutter)
/// - Live Top-15 qualified leaderboard & 1-tap previous-cycle rank reward claim
class EventsCenterScreen extends ConsumerStatefulWidget {
  const EventsCenterScreen({super.key});

  @override
  ConsumerState<EventsCenterScreen> createState() => _EventsCenterScreenState();
}

class _EventsCenterScreenState extends ConsumerState<EventsCenterScreen> {
  String _selectedEventKey = EventsCatalog.all.first.eventKey;
  String? _openedEventKey;
  int _hubTab = 0; // 0: الأحداث الجارية, 1: حرب العاصمة, 2: التقويم الأسبوعي
  int _activeTab = 0; // 0: تفاصيل الحدث, 1: جوائز النقاط, 2: جوائز الترتيب
  Timer? _countdownTicker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        unawaited(ref.read(eventsControllerProvider.notifier).loadEvents());
      }
    });
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  String _formatHms(Duration d) {
    final int totalSecs = d.inSeconds < 0 ? 0 : d.inSeconds;
    final int h = totalSecs ~/ 3600;
    final int m = (totalSecs % 3600) ~/ 60;
    final int s = totalSecs % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final EventsState state = ref.watch(eventsControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final EventDefinition def = EventsCatalog.byKey(_selectedEventKey);
    final ActiveEventStatus status = state.statusFor(_selectedEventKey) ??
        ActiveEventStatus(
          eventKey: def.eventKey,
          cycleId: 0,
          periodSeconds: def.periodSeconds,
          endsAtUtc: nowUtc.add(Duration(hours: def.periodHours)),
          minRankScore: def.minRankScore,
          myScore: 0,
          claimedChests: const <int>{},
          leaderboard: const <EventLeaderboardEntry>[],
        );

    final Duration remaining = status.endsAtUtc.difference(nowUtc);

    ref.listen<EventsState>(
      eventsControllerProvider,
      (EventsState? prev, EventsState next) {
        if (next.feedbackMessage != null &&
            next.feedbackMessage != prev?.feedbackMessage) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(next.feedbackMessage!),
                backgroundColor: AppColors.hudPanelDark,
              ),
            );
        } else if (next.errorMessage != null &&
            next.errorMessage != prev?.errorMessage) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(next.errorMessage!),
                backgroundColor: AppColors.statusDanger,
              ),
            );
        }
      },
    );

    final bool inEventDetail = _openedEventKey != null;

    return AaaVaultScaffold(
      key: const Key('events_center_screen'),
      title: inEventDetail
          ? (isArabic ? def.titleAr : def.titleEn)
          : (isArabic ? 'مركز الأحداث' : 'Events Center'),
      onBack: inEventDetail
          ? () => setState(() => _openedEventKey = null)
          : null,
      leadingActions: <Widget>[
        if (inEventDetail)
          IconButton(
            key: const Key('events_back_to_hub_btn'),
            onPressed: () => setState(() => _openedEventKey = null),
            icon: const Icon(
              LucideIcons.layoutGrid,
              size: 18,
              color: Color(0xFFFFE59A),
            ),
          ),
        IconButton(
          tooltip: isArabic ? 'تحديث' : 'Refresh',
          onPressed: state.isLoading
              ? null
              : () =>
                  ref.read(eventsControllerProvider.notifier).loadEvents(),
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 18,
            color: Color(0xFFFFE59A),
          ),
        ),
      ],
      child: !inEventDetail
          ? _buildConquerorsEventsHub(
              context,
              state: state,
              nowUtc: nowUtc,
              isArabic: isArabic,
            )
          : Column(
        children: <Widget>[
          // 1. Horizontal Event Selector Strip (4 Recurring Events)
          Container(
            color: const Color(0xFF18140F),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final EventDefinition ev in EventsCatalog.all)
                    _buildEventChip(
                      context,
                      ev: ev,
                      selected: ev.eventKey == _selectedEventKey,
                      claimableCount: state
                              .statusFor(ev.eventKey)
                              ?.claimableCountFor(ev) ??
                          0,
                      isArabic: isArabic,
                    ),
                ],
              ),
            ),
          ),

          // 2. Wide Cinematic Event Banner (16:7)
          SizedBox(
            height: 128,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  def.bannerAssetPath,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Image.asset(
                    def.fallbackBannerAssetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        Container(color: const Color(0xFF231D15)),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.black.withValues(alpha: 0.20),
                        const Color(0xFF13110E).withValues(alpha: 0.88),
                      ],
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: 10,
                  start: 14,
                  end: 14,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          isArabic
                              ? '${def.titleAr} — يتكرر كل ${def.periodHours} ساعات'
                              : '${def.titleEn} — Every ${def.periodHours}h',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w900,
                                  ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.goldBright.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          _formatHms(remaining),
                          style: AppTypography.tabular(
                            Theme.of(context).textTheme.labelMedium!.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Conquerors 3-Tab Bar (تفاصيل الحدث | جوائز النقاط | جوائز الترتيب)
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF1D1812),
              border: Border(
                top: BorderSide(color: Color(0xFF473A24), width: 1),
                bottom: BorderSide(color: Color(0xFF473A24), width: 1),
              ),
            ),
            child: Row(
              children: <Widget>[
                _buildTabButton(
                  index: 0,
                  label: isArabic ? 'تفاصيل الحدث' : 'Event Details',
                ),
                _buildTabButton(
                  index: 1,
                  label: isArabic ? 'جوائز النقاط' : 'Point Rewards',
                ),
                _buildTabButton(
                  index: 2,
                  label: isArabic ? 'جوائز الترتيب' : 'Rank Rewards',
                ),
              ],
            ),
          ),

          // 4. Tab Content Body
          Expanded(
            child: switch (_activeTab) {
              0 => _buildDetailsTab(
                  context,
                  def: def,
                  status: status,
                  remaining: remaining,
                  isMutating: state.isMutating,
                  isArabic: isArabic,
                ),
              1 => _buildPointRewardsTab(
                  context,
                  def: def,
                  status: status,
                  isMutating: state.isMutating,
                  isArabic: isArabic,
                ),
              _ => _buildRankRewardsTab(
                  context,
                  def: def,
                  status: status,
                  isMutating: state.isMutating,
                  isArabic: isArabic,
                ),
            },
          ),

          // 5. Sticky Bottom Conquerors Status Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
              decoration: const BoxDecoration(
                color: Color(0xFF1A150F),
                border: Border(
                  top: BorderSide(color: Color(0xFF544429), width: 1.2),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          isArabic
                              ? 'نقاطي: ${NumberFormatter.full(status.myScore)}'
                              : 'My Points: ${NumberFormatter.full(status.myScore)}',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        Text(
                          status.myRank != null
                              ? (isArabic
                                  ? 'ترتيبي الحالي: #${status.myRank}'
                                  : 'My Rank: #${status.myRank}')
                              : (isArabic
                                  ? 'ترتيبي: غير مؤهل بعد (الحد ${NumberFormatter.full(status.minRankScore)})'
                                  : 'Rank: Unranked (Min ${NumberFormatter.full(status.minRankScore)})'),
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  KomSecondaryButton(
                    key: const Key('events_open_leaderboard_button'),
                    label: isArabic ? 'الترتيب المباشر' : 'Leaderboard',
                    onPressed: () => _showLeaderboardSheet(
                      context,
                      def: def,
                      status: status,
                      isArabic: isArabic,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventChip(
    BuildContext context, {
    required EventDefinition ev,
    required bool selected,
    required int claimableCount,
    required bool isArabic,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: GestureDetector(
        key: Key('event_chip_${ev.eventKey}'),
        onTap: () => setState(() => _selectedEventKey = ev.eventKey),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: <Color>[Color(0xFF7D5D28), Color(0xFF473314)],
                      )
                    : null,
                color: selected ? null : const Color(0xFF241E17),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected
                      ? AppColors.goldBright
                      : const Color(0xFF4A3D29),
                  width: selected ? 1.5 : 1.0,
                ),
              ),
              child: Text(
                '${isArabic ? ev.titleAr : ev.titleEn} (${ev.periodHours}h)',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected
                          ? AppColors.goldBright
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            if (claimableCount > 0)
              PositionedDirectional(
                top: -5,
                end: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusDanger,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$claimableCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({required int index, required String label}) {
    final bool active = _activeTab == index;
    return Expanded(
      child: InkWell(
        key: Key('event_tab_$index'),
        onTap: () => setState(() => _activeTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFF564427), Color(0xFF2E2414)],
                  )
                : null,
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.goldBright : Colors.transparent,
                width: 2.2,
              ),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: active ? AppColors.goldBright : AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsTab(
    BuildContext context, {
    required EventDefinition def,
    required ActiveEventStatus status,
    required Duration remaining,
    required bool isMutating,
    required bool isArabic,
  }) {
    final double ratio =
        (status.myScore / def.maxChestScore).clamp(0.0, 1.0);

    return ListView(
      key: const ValueKey<String>('events_details_list'),
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        // Unclaimed Previous Cycle Rank Reward Banner
        if (status.previousUnclaimedRank != null &&
            status.previousCycleId != null) ...<Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF4A3717), Color(0xFF261D0D)],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.goldBright, width: 1.4),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    isArabic
                        ? 'أحرزت المركز #${status.previousUnclaimedRank} في الدورة السابقة!'
                        : 'You ranked #${status.previousUnclaimedRank} in the previous cycle!',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                KomPrimaryButton(
                  key: const Key('claim_previous_rank_reward_button'),
                  label: isArabic ? 'استلام الجائزة' : 'Claim',
                  onPressed: isMutating
                      ? null
                      : () async {
                          final bool ok = await ref
                              .read(eventsControllerProvider.notifier)
                              .claimRankReward(
                                eventKey: def.eventKey,
                                cycleId: status.previousCycleId!,
                                isArabic: isArabic,
                              );
                          if (ok) {
                            unawaited(
                              ref.read(hqControllerProvider.notifier).refreshCity(),
                            );
                            unawaited(
                              ref.read(bagControllerProvider.notifier).refreshBag(),
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        ],

        // Score & Qualification Header Row (matches Conquerors screenshot 2)
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                isArabic
                    ? 'النقاط الحالية: ${NumberFormatter.full(status.myScore)}'
                    : 'Current Points: ${NumberFormatter.full(status.myScore)}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            Text(
              isArabic
                  ? 'الوقت المتبقي: ${_formatHms(remaining)}'
                  : 'Remaining: ${_formatHms(remaining)}',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          isArabic
              ? 'قائمة الترتيب تتطلب تجميع ${NumberFormatter.full(status.minRankScore)} من النقاط التراكمية.'
              : 'Top 15 Ranking requires at least ${NumberFormatter.full(status.minRankScore)} cumulative points.',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: const Color(0xFFCBB68E)),
        ),
        const SizedBox(height: 14),

        // 5 Progressive 3D Chests + Score Progress Track
        Container(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          decoration: BoxDecoration(
            color: const Color(0xFF211B14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF4B3D26)),
          ),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (final EventChestSpec chest in def.chests)
                    _buildChestNode(
                      context,
                      def: def,
                      chest: chest,
                      status: status,
                      isMutating: isMutating,
                      isArabic: isArabic,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: const Color(0xFF100E0B),
                  color: AppColors.goldBright,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Scoring Method Illustrated Card (tapping opens Conquerors الشرح dialog)
        Text(
          isArabic
              ? 'أثناء وقت الحدث، تنفيذ العمل التالي يمنحك نقاطاً:'
              : 'Complete the following activity to earn event points:',
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: const Color(0xFFD5C4A1)),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          key: const Key('event_rules_card'),
          onTap: () => _showRuleExplanationDialog(
            context,
            def: def,
            myScore: status.myScore,
            isArabic: isArabic,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF201A13),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF56452B)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          isArabic ? def.ruleCardTitleAr : def.ruleCardTitleEn,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      Text(
                        isArabic ? 'اضغط للشرح' : 'Tap for Rules',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 96,
                  child: Image.asset(
                    def.bannerAssetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        Image.asset(
                      def.fallbackBannerAssetPath,
                      fit: BoxFit.cover,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          Container(color: const Color(0xFF2B2218)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChestNode(
    BuildContext context, {
    required EventDefinition def,
    required EventChestSpec chest,
    required ActiveEventStatus status,
    required bool isMutating,
    required bool isArabic,
  }) {
    final bool unlocked = status.myScore >= chest.requiredScore;
    final bool claimed = status.isChestClaimed(chest.index);
    final bool claimable = unlocked && !claimed;

    return Expanded(
      child: GestureDetector(
        key: Key('event_chest_${chest.index}'),
        onTap: () async {
          if (claimable && !isMutating) {
            final bool ok = await ref
                .read(eventsControllerProvider.notifier)
                .claimChest(
                  eventKey: def.eventKey,
                  chestIndex: chest.index,
                  isArabic: isArabic,
                );
            if (ok) {
              unawaited(
                ref.read(bagControllerProvider.notifier).refreshBag(),
              );
            }
            return;
          }
          // Otherwise switch to Point Rewards tab to inspect chest contents
          setState(() => _activeTab = 1);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 50,
                  height: 50,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF14110D),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: claimable
                          ? AppColors.goldBright
                          : (claimed
                              ? AppColors.statusSuccess.withValues(alpha: 0.65)
                              : chest.tierColor.withValues(alpha: 0.55)),
                      width: claimable ? 2.0 : 1.1,
                    ),
                    boxShadow: claimable
                        ? <BoxShadow>[
                            BoxShadow(
                              color: AppColors.goldBright.withValues(alpha: 0.45),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: Opacity(
                    opacity: claimed ? 0.50 : 1.0,
                    child: Image.asset(
                      chest.chestAssetPath,
                      fit: BoxFit.contain,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          Image.asset(
                        chest.fallbackAssetPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                if (claimed)
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: AppColors.statusSuccess,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.check,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              NumberFormatter.compact(chest.requiredScore),
              style: AppTypography.tabular(
                Theme.of(context).textTheme.labelSmall!.copyWith(
                      fontSize: 10.5,
                      color: claimable
                          ? AppColors.goldBright
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointRewardsTab(
    BuildContext context, {
    required EventDefinition def,
    required ActiveEventStatus status,
    required bool isMutating,
    required bool isArabic,
  }) {
    return ListView(
      key: const ValueKey<String>('events_point_rewards_list'),
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        for (final EventChestSpec chest in def.chests.reversed) ...<Widget>[
          _buildRewardSectionCard(
            context,
            title: isArabic
                ? 'النقاط ${NumberFormatter.full(chest.requiredScore)}'
                : 'Points ${NumberFormatter.full(chest.requiredScore)}',
            rewards: chest.rewards,
            trailing: status.isChestClaimed(chest.index)
                ? Text(
                    isArabic ? 'تم الاستلام' : 'Claimed',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.statusSuccess,
                          fontWeight: FontWeight.w800,
                        ),
                  )
                : (status.myScore >= chest.requiredScore
                    ? KomPrimaryButton(
                        key: Key('claim_chest_tab_${chest.index}'),
                        label: isArabic ? 'استلام' : 'Claim',
                        onPressed: isMutating
                            ? null
                            : () async {
                                final bool ok = await ref
                                    .read(eventsControllerProvider.notifier)
                                    .claimChest(
                                      eventKey: def.eventKey,
                                      chestIndex: chest.index,
                                      isArabic: isArabic,
                                    );
                                if (ok) {
                                  unawaited(
                                    ref
                                        .read(bagControllerProvider.notifier)
                                        .refreshBag(),
                                  );
                                }
                              },
                      )
                    : null),
            isArabic: isArabic,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildRankRewardsTab(
    BuildContext context, {
    required EventDefinition def,
    required ActiveEventStatus status,
    required bool isMutating,
    required bool isArabic,
  }) {
    return ListView(
      key: const ValueKey<String>('events_rank_rewards_list'),
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        for (final EventRankTierSpec tier in def.rankTiers) ...<Widget>[
          _buildRewardSectionCard(
            context,
            title: isArabic ? tier.rankLabelAr : tier.rankLabelEn,
            rewards: tier.rewards,
            isArabic: isArabic,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildRewardSectionCard(
    BuildContext context, {
    required String title,
    required List<EventRewardEntry> rewards,
    required bool isArabic,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1913),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF4A3D27)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF2B2318),
              borderRadius: BorderRadius.vertical(top: Radius.circular(9)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final EventRewardEntry r in rewards)
                  _EventRewardItemTile(reward: r, isArabic: isArabic),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showRuleExplanationDialog(
    BuildContext context, {
    required EventDefinition def,
    required int myScore,
    required bool isArabic,
  }) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF241E16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.goldBright, width: 1.4),
        ),
        title: Text(
          isArabic ? 'الشرح — ${def.titleAr}' : 'Rules — ${def.titleEn}',
          style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                color: AppColors.goldBright,
                fontWeight: FontWeight.w900,
              ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              isArabic ? def.ruleDescriptionAr : def.ruleDescriptionEn,
              style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.5,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              isArabic
                  ? 'نقاطك المكتسبة في هذه الدورة: ${NumberFormatter.full(myScore)}'
                  : 'Your points in this cycle: ${NumberFormatter.full(myScore)}',
              style: Theme.of(dialogContext).textTheme.labelLarge?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isArabic ? 'حسناً' : 'Got It'),
          ),
        ],
      ),
    );
  }

  void _showLeaderboardSheet(
    BuildContext context, {
    required EventDefinition def,
    required ActiveEventStatus status,
    required bool isArabic,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A150F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'ترتيب السيرفر — ${def.titleAr} (أفضل 15)'
                    : 'Server Top 15 — ${def.titleEn}',
                style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'الحد الأدنى لدخول القائمة: ${NumberFormatter.full(status.minRankScore)} نقطة'
                    : 'Minimum score to qualify: ${NumberFormatter.full(status.minRankScore)} pts',
                style: Theme.of(sheetContext)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (status.leaderboard.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    isArabic
                        ? 'لم يبلغ أي قائد الحد الأدنى للتأهل في هذه الدورة بعد.'
                        : 'No commanders have qualified in this cycle yet.',
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: status.leaderboard.length,
                    separatorBuilder: (BuildContext _, int _) =>
                        const Divider(color: Color(0xFF362C1E), height: 1),
                    itemBuilder: (BuildContext _, int idx) {
                      final EventLeaderboardEntry row = status.leaderboard[idx];
                      final String name = (row.allianceTag != null &&
                              row.allianceTag!.isNotEmpty)
                          ? '[${row.allianceTag}] ${row.displayName}'
                          : row.displayName;
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: row.rank <= 3
                              ? AppColors.goldBright
                              : const Color(0xFF2D251A),
                          child: Text(
                            '${row.rank}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: row.rank <= 3
                                  ? Colors.black
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: Text(
                          NumberFormatter.full(row.score),
                          style: AppTypography.tabular(
                            const TextStyle(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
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
    );
  }

  Widget _buildConquerorsEventsHub(
    BuildContext context, {
    required EventsState state,
    required DateTime nowUtc,
    required bool isArabic,
  }) {
    final DateTime nextMon = computeNextMonday16Utc(nowUtc);
    final bool conquestLive = !nowUtc.isBefore(nextMon) &&
        nowUtc.isBefore(nextMon.add(const Duration(hours: 6)));
    final Duration conquestRem = conquestLive
        ? nextMon.add(const Duration(hours: 6)).difference(nowUtc)
        : nextMon.difference(nowUtc);

    String formatDayHms(Duration d) {
      final int secs = d.inSeconds < 0 ? 0 : d.inSeconds;
      final int days = secs ~/ 86400;
      final String hms = _formatHms(Duration(seconds: secs % 86400));
      return days > 0 ? '${days}D $hms' : hms;
    }

    return Column(
      children: <Widget>[
        // Conquerors-style 3-tab gold bar
        Container(
          color: const Color(0xFF1A1510),
          child: Row(
            children: <Widget>[
              _buildHubTabBtn(
                index: 0,
                label: isArabic ? 'الأحداث الجارية' : 'Active Events',
                badgeCount: EventsCatalog.all.fold<int>(0, (int sum, EventDefinition e) => sum + (state.statusFor(e.eventKey)?.claimableCountFor(e) ?? 0)),
              ),
              _buildHubTabBtn(
                index: 1,
                label: isArabic ? 'حرب العاصمة' : 'Capital War',
                badgeCount: conquestLive ? 1 : 0,
              ),
              _buildHubTabBtn(
                index: 2,
                label: isArabic ? 'التقويم الأسبوعي' : 'Schedule',
                badgeCount: 0,
              ),
            ],
          ),
        ),
        Expanded(
          child: _hubTab == 1
              ? ConquestHubBody(
                  isArabic: isArabic,
                  onJumpToCoord: (MapCoord coord) {
                    unawaited(
                      ref
                          .read(worldMapControllerProvider.notifier)
                          .jumpToCoord(coord, selectTile: true),
                    );
                    if (context.canPop()) {
                      context.pop();
                    }
                    context.push('/world-map');
                  },
                )
              : _hubTab == 2
                  ? _buildWeeklyCalendarTab(
                      context,
                      isArabic: isArabic,
                      nextMondayUtc: nextMon,
                    )
                  : ListView(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        10,
                        10,
                        10,
                        20,
                      ),
                      children: <Widget>[
                        // 1. Featured Royal Capital Conquest Banner Card
                        _buildHubBannerCard(
                          context,
                          cardKey: const Key('event_banner_conquest_capital'),
                          title: isArabic
                              ? 'حرب السيطرة على العاصمة والمدن'
                              : 'Royal Capital & Cities Conquest',
                          subtitle: conquestLive
                              ? (isArabic
                                  ? 'الحرب جارية الآن • المتبقي: ${formatDayHms(conquestRem)}'
                                  : 'WAR LIVE • Ends in: ${formatDayHms(conquestRem)}')
                              : (isArabic
                                  ? 'سيبدأ الحدث قريباً: ${formatDayHms(conquestRem)}'
                                  : 'Starts in: ${formatDayHms(conquestRem)}'),
                          bannerPath: GameAssets.eventBannerConquestCapital,
                          fallbackPath: GameAssets.eventBannerKillPvp,
                          hasAlertDot: conquestLive,
                          highlightGold: true,
                          onTap: () => setState(() => _hubTab = 1),
                        ),
                        const SizedBox(height: 10),
                        // 2. All 4 Recurring Competitive Event Banner Cards
                        for (final EventDefinition ev in EventsCatalog.all) ...<Widget>[
                          Builder(
                            builder: (BuildContext _) {
                              final ActiveEventStatus? st =
                                  state.statusFor(ev.eventKey);
                              final Duration rem = st != null
                                  ? st.endsAtUtc.difference(nowUtc)
                                  : Duration(hours: ev.periodHours);
                              final int claimable =
                                  st?.claimableCountFor(ev) ?? 0;
                              return _buildHubBannerCard(
                                context,
                                cardKey: Key('event_banner_${ev.eventKey}'),
                                title: isArabic ? ev.titleAr : ev.titleEn,
                                subtitle: isArabic
                                    ? 'الوقت المتبقي للحدث: ${_formatHms(rem)}'
                                    : 'Time remaining: ${_formatHms(rem)}',
                                bannerPath: ev.bannerAssetPath,
                                fallbackPath: ev.fallbackBannerAssetPath,
                                hasAlertDot: claimable > 0,
                                scoreBadge: st != null && st.myScore > 0
                                    ? (isArabic
                                        ? 'نقاطك: ${NumberFormatter.compact(st.myScore)}'
                                        : 'Score: ${NumberFormatter.compact(st.myScore)}')
                                    : null,
                                onTap: () => setState(() {
                                  _selectedEventKey = ev.eventKey;
                                  _openedEventKey = ev.eventKey;
                                  _activeTab = 0;
                                }),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildHubTabBtn({
    required int index,
    required String label,
    required int badgeCount,
  }) {
    final bool active = _hubTab == index;
    return Expanded(
      child: InkWell(
        key: Key('events_hub_tab_$index'),
        onTap: () => setState(() => _hubTab = index),
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: 11,
            horizontal: 6,
          ),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFF4A381D), Color(0xFF281F12)],
                  )
                : null,
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.goldBright : Colors.white12,
                width: active ? 2.5 : 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color:
                        active ? AppColors.goldBright : AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
              if (badgeCount > 0) ...<Widget>[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD93025),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHubBannerCard(
    BuildContext context, {
    required Key cardKey,
    required String title,
    required String subtitle,
    required String bannerPath,
    required String fallbackPath,
    required bool hasAlertDot,
    required VoidCallback onTap,
    bool highlightGold = false,
    String? scoreBadge,
  }) {
    return GestureDetector(
      key: cardKey,
      onTap: onTap,
      child: Container(
        height: 138,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlightGold
                ? AppColors.goldBright
                : AppColors.goldBright.withValues(alpha: 0.45),
            width: highlightGold ? 1.6 : 1.0,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.52),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              bannerPath,
              fit: BoxFit.cover,
              errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                  Image.asset(
                fallbackPath,
                fit: BoxFit.cover,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    Container(color: const Color(0xFF211B13)),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.12),
                    Colors.black.withValues(alpha: 0.35),
                    const Color(0xE6100E0B),
                  ],
                ),
              ),
            ),
            if (hasAlertDot)
              PositionedDirectional(
                top: 10,
                end: 10,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
            if (scoreBadge != null)
              PositionedDirectional(
                top: 10,
                start: 10,
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.goldBright.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Text(
                    scoreBadge,
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              bottom: 10,
              start: 14,
              end: 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                color: highlightGold
                                    ? AppColors.goldBright
                                    : Colors.white,
                                fontWeight: FontWeight.w900,
                                shadows: const <Shadow>[
                                  Shadow(color: Colors.black, blurRadius: 8),
                                ],
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.tabular(
                            const TextStyle(
                              color: Color(0xFF7BE88C),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              shadows: <Shadow>[
                                Shadow(color: Colors.black, blurRadius: 6),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: AppColors.goldBright.withValues(alpha: 0.55),
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.chevronLeft,
                      color: AppColors.goldBright,
                      size: 16,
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

  Widget _buildWeeklyCalendarTab(
    BuildContext context, {
    required bool isArabic,
    required DateTime nextMondayUtc,
  }) {
    final List<({String title, String cadence, String desc, Color color})>
        entries = <({String title, String cadence, String desc, Color color})>[
      (
        title: isArabic
            ? 'حرب السيطرة على العاصمة والمدن الأربع'
            : 'Royal Capital & 4 Cities Conquest',
        cadence: isArabic
            ? 'كل يوم إثنين • 16:00 - 22:00 UTC'
            : 'Every Monday • 16:00 - 22:00 UTC',
        desc: isArabic
            ? 'صمود 60 دقيقة متواصلة للفوز الفوري بالعرش والألقاب وبفات التحالف.'
            : 'Hold continuously for 60 minutes to claim sovereignty and alliance buffs.',
        color: AppColors.goldBright,
      ),
      (
        title: isArabic ? 'سباق البناء' : 'Construction Race',
        cadence: isArabic ? 'متكرر يومياً كل 4 ساعات' : 'Repeats every 4 hours',
        desc: isArabic
            ? 'ترقية مباني المدينة • الصناديق حتى 36,000 نقطة (الترتيب من 12,000).'
            : 'Upgrade city buildings • Chests up to 36,000 pts (Rank from 12,000).',
        color: const Color(0xFF64B5F6),
      ),
      (
        title: isArabic ? 'دار الحكمة' : 'House of Wisdom',
        cadence: isArabic ? 'متكرر يومياً كل 6 ساعات' : 'Repeats every 6 hours',
        desc: isArabic
            ? 'إتمام البحوث في المعهد • الصناديق حتى 36,000 نقطة (الترتيب من 12,000).'
            : 'Complete institute research • Chests up to 36,000 pts (Rank from 12,000).',
        color: const Color(0xFFB388FF),
      ),
      (
        title: isArabic ? 'سباق التجنيد' : 'Troop Mobilization',
        cadence: isArabic ? 'متكرر يومياً كل 8 ساعات' : 'Repeats every 8 hours',
        desc: isArabic
            ? 'تجنيد القوات في الثكنات • الصناديق حتى 50,000 نقطة (الترتيب من 16,000).'
            : 'Recruit troops across barracks • Chests up to 50,000 pts (Rank from 16,000).',
        color: const Color(0xFF7BE88C),
      ),
      (
        title: isArabic ? 'التحدي القتالي (PvP)' : 'PvP Kill Event',
        cadence: isArabic ? 'متكرر يومياً كل 24 ساعة' : 'Repeats every 24 hours',
        desc: isArabic
            ? 'قتل قوات اللاعبين فقط • الصناديق حتى 100,000 نقطة (الترتيب من 35,000).'
            : 'Eliminate player troops only • Chests up to 100,000 pts (Rank from 35,000).',
        color: const Color(0xFFFF6B6B),
      ),
    ];

    return ListView.separated(
      padding: const EdgeInsetsDirectional.all(12),
      itemCount: entries.length,
      separatorBuilder: (BuildContext _, int _) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int i) {
        final item = entries[i];
        return Container(
          padding: const EdgeInsetsDirectional.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1612),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: item.color.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: item.color,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.cadence,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                item.desc,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EventRewardItemTile extends StatelessWidget {
  const _EventRewardItemTile({
    required this.reward,
    required this.isArabic,
  });

  final EventRewardEntry reward;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: isArabic ? reward.labelAr : reward.labelEn,
      child: SizedBox(
        width: 62,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFF14110D),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: reward.rarityColor.withValues(alpha: 0.9),
                  width: 1.5,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Image.asset(
                      reward.assetPath,
                      fit: BoxFit.contain,
                    ),
                  ),
                  PositionedDirectional(
                    bottom: 2,
                    end: 4,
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
                        reward.isBullion
                            ? '${reward.quantity}'
                            : '×${reward.quantity}',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              isArabic ? reward.labelAr : reward.labelEn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

}
