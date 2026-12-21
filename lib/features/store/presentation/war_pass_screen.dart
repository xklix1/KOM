import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 30-Tier Monthly War Pass Screen (Free Track + Elite War Pass Track + Missions).
class WarPassScreen extends ConsumerStatefulWidget {
  const WarPassScreen({super.key});

  @override
  ConsumerState<WarPassScreen> createState() => _WarPassScreenState();
}

class _WarPassScreenState extends ConsumerState<WarPassScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  bool _mutating = false;
  bool _isElite = false;
  int _points = 0;
  int _currentTier = 1;
  double _price = 10;
  double _topupBalance = 0;
  Set<int> _claimedFree = <int>{};
  Set<int> _claimedElite = <int>{};
  Set<String> _claimedMissions = <String>{};

  static const List<({String key, String titleAr, int pts, bool weekly})>
      _kMissions = <({String key, String titleAr, int pts, bool weekly})>[
    (key: 'daily_build', titleAr: 'ترقية مبنى واحد اليوم', pts: 100, weekly: false),
    (key: 'daily_research', titleAr: 'إكمال أو بدء بحث علمي', pts: 100, weekly: false),
    (key: 'daily_train', titleAr: 'تجنيد قوات جديدة في الثكنات', pts: 100, weekly: false),
    (key: 'daily_gather', titleAr: 'إرسال حملة جمع موارد على الخريطة', pts: 100, weekly: false),
    (key: 'daily_rebel_rally', titleAr: 'المشاركة في حشد على معسكر متمردين', pts: 100, weekly: false),
    (key: 'weekly_conqueror', titleAr: 'مهمة أسبوعية: إتمام 5 معارك أو حشود', pts: 250, weekly: true),
    (key: 'weekly_power', titleAr: 'مهمة أسبوعية: رفع قوة الإمبراطورية', pts: 250, weekly: true),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    unawaited(_load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final Object? res =
          await Supabase.instance.client.rpc<Object?>('get_war_pass_state');
      if (res is Map && mounted) {
        setState(() {
          _isElite = res['is_elite'] == true;
          _points = int.tryParse('${res['points'] ?? 0}') ?? 0;
          _currentTier = int.tryParse('${res['current_tier'] ?? 1}') ?? 1;
          _price = double.tryParse('${res['war_pass_price'] ?? 10}') ?? 10.0;
          _topupBalance =
              double.tryParse('${res['topup_balance'] ?? 0}') ?? 0.0;
          _claimedFree = res['claimed_free_tiers'] is List
              ? (res['claimed_free_tiers'] as List<Object?>)
                  .map((Object? e) => int.tryParse('$e') ?? 0)
                  .toSet()
              : <int>{};
          _claimedElite = res['claimed_elite_tiers'] is List
              ? (res['claimed_elite_tiers'] as List<Object?>)
                  .map((Object? e) => int.tryParse('$e') ?? 0)
                  .toSet()
              : <int>{};
          _claimedMissions = res['claimed_missions'] is List
              ? (res['claimed_missions'] as List<Object?>)
                  .map((Object? e) => '$e')
                  .toSet()
              : <String>{};
        });
      }
    } on Object {
      // Safe fallback.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _purchaseElite() async {
    if (_mutating) return;
    setState(() => _mutating = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'purchase_war_pass',
        params: <String, Object?>{'p_idempotency_key': UuidGenerator.v4()},
      );
      unawaited(ref.read(heroControllerProvider.notifier).initializeHeroes());
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'مبروك! تم تفعيل War Pass وفتح البطل الأسطوري «القائد الأعلى» فوراً!',
            ),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  Future<void> _claimTier(int tier, String track) async {
    if (_mutating) return;
    setState(() => _mutating = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'claim_war_pass_tier',
        params: <String, Object?>{'p_tier': tier, 'p_track': track},
      );
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      await _load();
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  Future<void> _claimMission(String key) async {
    if (_mutating) return;
    setState(() => _mutating = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'claim_war_pass_mission',
        params: <String, Object?>{'p_mission_key': key},
      );
      await _load();
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String today =
        DateTime.now().toUtc().toIso8601String().substring(0, 10);
    final int activeIdx = _tabController.index;

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Dedicated Blank AAA Dual-Tab Vault Template
              Image.asset(
                'assets/images/ui/dual_tab_vault_template.jpg',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101D)),
              ),

              // 2. Top Banner Title
              Positioned(
                left: 0.16 * w,
                right: 0.16 * w,
                top: 0.014 * h,
                height: 0.058 * h,
                child: const Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'التذكرة الملكية — War Pass',
                      style: TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Top-Right Back Arrow (inside painted square plate)
              Positioned(
                left: 0.860 * w,
                top: 0.015 * h,
                width: 0.120 * w,
                height: 0.062 * h,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(10),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFFE59A),
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Native 2 Painted Wide Tabs (Rewards / Missions)
              Positioned(
                left: 0.044 * w,
                right: 0.044 * w,
                top: 0.122 * h,
                height: 0.066 * h,
                child: Row(
                  children: <Widget>[
                    for (int i = 0; i < 2; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                _tabController.animateTo(i);
                                setState(() {});
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                decoration: activeIdx == i
                                    ? BoxDecoration(
                                        color: AppColors.goldBright.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.goldBright,
                                          width: 1.4,
                                        ),
                                      )
                                    : null,
                                child: Center(
                                  child: Text(
                                    i == 0
                                        ? 'المكافآت (30 تير)'
                                        : 'مهام War Pass',
                                    style: TextStyle(
                                      color: activeIdx == i
                                          ? const Color(0xFFFFF8E1)
                                          : Colors.white70,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                      shadows: const <Shadow>[
                                        Shadow(
                                          color: Colors.black87,
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 5. Main Scrollable Vault Content
              Positioned(
                left: 0.062 * w,
                right: 0.062 * w,
                top: 0.236 * h,
                bottom: 0.184 * h,
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.goldBright,
                        ),
                      )
                    : Column(
                        children: <Widget>[
                          // Compact Progress Strip inside vault
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC11192B),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.goldBright.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const Icon(
                                      LucideIcons.crown,
                                      color: AppColors.goldBright,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'المستوى الحالي: Tier $_currentTier / 30',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$_points / 3000',
                                      style: const TextStyle(
                                        color: AppColors.neonTechAccent,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (_points / 3000).clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: Colors.white12,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.goldBright,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: TabBarView(
                              controller: _tabController,
                              children: <Widget>[
                                // Tab 1: 30 Tiers
                                ListView.builder(
                                  padding: EdgeInsets.zero,
                                  itemCount: 30,
                                  itemBuilder: (BuildContext _, int idx) {
                                    final int tier = idx + 1;
                                    final bool unlocked = tier <= _currentTier;
                                    final bool freeDone =
                                        _claimedFree.contains(tier);
                                    final bool eliteDone =
                                        _claimedElite.contains(tier);
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC131B2E),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: unlocked
                                              ? AppColors.goldBright
                                                  .withValues(alpha: 0.7)
                                              : Colors.white12,
                                        ),
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          CircleAvatar(
                                            radius: 17,
                                            backgroundColor: unlocked
                                                ? AppColors.goldBright
                                                : Colors.white12,
                                            child: Text(
                                              '$tier',
                                              style: TextStyle(
                                                color: unlocked
                                                    ? Colors.black
                                                    : Colors.white54,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(
                                                  'مجاني: مسرّعات + ${50 * tier}K كاش',
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                Text(
                                                  tier == 1
                                                      ? 'War Pass: البطل الأسطوري الخارق + مواد عتاد + ذهب'
                                                      : 'War Pass: مواد عتاد + مسرّعات 1س + ${50 + tier * 15} ذهب',
                                                  style: const TextStyle(
                                                    color: AppColors.goldBright,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            children: <Widget>[
                                              SizedBox(
                                                height: 26,
                                                child: OutlinedButton(
                                                  onPressed: (!unlocked ||
                                                          freeDone ||
                                                          _mutating)
                                                      ? null
                                                      : () => _claimTier(
                                                            tier,
                                                            'free',
                                                          ),
                                                  style: OutlinedButton.styleFrom(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    freeDone ? 'تم' : 'مجاني',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              SizedBox(
                                                height: 26,
                                                child: ElevatedButton(
                                                  onPressed: (!unlocked ||
                                                          !_isElite ||
                                                          eliteDone ||
                                                          _mutating)
                                                      ? null
                                                      : () => _claimTier(
                                                            tier,
                                                            'elite',
                                                          ),
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        AppColors.goldBright,
                                                    foregroundColor:
                                                        Colors.black,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    eliteDone ? 'تم' : 'ملكي',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),

                                // Tab 2: Missions
                                ListView.builder(
                                  padding: EdgeInsets.zero,
                                  itemCount: _kMissions.length,
                                  itemBuilder: (BuildContext _, int idx) {
                                    final ({
                                      String key,
                                      String titleAr,
                                      int pts,
                                      bool weekly
                                    }) m = _kMissions[idx];
                                    final bool claimed = _claimedMissions
                                        .contains('${m.key}:$today');
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC131B2E),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.borderGoldDark
                                              .withValues(alpha: 0.6),
                                        ),
                                      ),
                                      child: ListTile(
                                        dense: true,
                                        leading: Icon(
                                          m.weekly
                                              ? LucideIcons.trophy
                                              : LucideIcons.checkCircle2,
                                          color: m.weekly
                                              ? AppColors.goldBright
                                              : AppColors.neonTechAccent,
                                        ),
                                        title: Text(
                                          m.titleAr,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '+${m.pts} نقطة War Pass',
                                          style: const TextStyle(
                                            color: AppColors.goldBright,
                                            fontSize: 11,
                                          ),
                                        ),
                                        trailing: ElevatedButton(
                                          onPressed: (claimed || _mutating)
                                              ? null
                                              : () => _claimMission(m.key),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                AppColors.statusSuccess,
                                            foregroundColor: Colors.black,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                          ),
                                          child: Text(
                                            claimed ? 'مكتمل' : 'استلام',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),

              // 6. Painted Bottom Console (Balance + Elite Activation)
              Positioned(
                left: 0.08 * w,
                right: 0.08 * w,
                top: 0.895 * h,
                height: 0.060 * h,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Center(
                        child: Text(
                          'رصيدك: ${_topupBalance.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Color(0xFFFFE7A0),
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: (!_isElite && !_mutating)
                              ? _purchaseElite
                              : null,
                          borderRadius: BorderRadius.circular(10),
                          child: Center(
                            child: Text(
                              !_isElite
                                  ? 'تفعيل الملكي (${_price.toStringAsFixed(0)})'
                                  : 'التذكرة الملكية مفعّلة',
                              style: TextStyle(
                                color: !_isElite
                                    ? const Color(0xFFFFE7A0)
                                    : AppColors.statusSuccess,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
