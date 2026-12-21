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
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF151226),
        title: const Text(
          'التذكرة الملكية — War Pass',
          style: TextStyle(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w900,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.goldBright,
          labelColor: AppColors.goldBright,
          unselectedLabelColor: Colors.white60,
          tabs: const <Tab>[
            Tab(text: 'المكافآت (30 تير)'),
            Tab(text: 'مهام War Pass'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: <Widget>[
                // Header Status Card
                Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF331846), Color(0xFF14182B)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.goldBright, width: 1.4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.crown,
                            color: AppColors.goldBright,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'المستوى الحالي: Tier $_currentTier / 30',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'النقاط: $_points / 3000 | رصيدك: ${_topupBalance.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: AppColors.neonTechAccent,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!_isElite)
                            ElevatedButton(
                              onPressed: _mutating ? null : _purchaseElite,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.goldBright,
                                foregroundColor: Colors.black,
                              ),
                              child: Text(
                                'تفعيل (${_price.toStringAsFixed(0)})',
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.statusSuccess
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.statusSuccess,
                                ),
                              ),
                              child: const Text(
                                'مفعّل',
                                style: TextStyle(
                                  color: AppColors.statusSuccess,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (_points / 3000).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: Colors.white12,
                          valueColor: const AlwaysStoppedAnimation<Color>(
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
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: 30,
                        itemBuilder: (BuildContext _, int idx) {
                          final int tier = idx + 1;
                          final bool unlocked = tier <= _currentTier;
                          final bool freeDone = _claimedFree.contains(tier);
                          final bool eliteDone = _claimedElite.contains(tier);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131B2E),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: unlocked
                                    ? AppColors.goldBright.withValues(alpha: 0.7)
                                    : Colors.white12,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: unlocked
                                      ? AppColors.goldBright
                                      : Colors.white12,
                                  child: Text(
                                    '$tier',
                                    style: TextStyle(
                                      color:
                                          unlocked ? Colors.black : Colors.white54,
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
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        tier == 1
                                            ? 'War Pass: البطل الأسطوري الخارق + مواد عتاد + ذهب'
                                            : 'War Pass: مواد عتاد + مسرّعات 1س + ${50 + tier * 15} ذهب',
                                        style: const TextStyle(
                                          color: AppColors.goldBright,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  children: <Widget>[
                                    SizedBox(
                                      height: 28,
                                      child: OutlinedButton(
                                        onPressed: (!unlocked ||
                                                freeDone ||
                                                _mutating)
                                            ? null
                                            : () => _claimTier(tier, 'free'),
                                        child: Text(
                                          freeDone ? 'تم' : 'مجاني',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    SizedBox(
                                      height: 28,
                                      child: ElevatedButton(
                                        onPressed: (!unlocked ||
                                                !_isElite ||
                                                eliteDone ||
                                                _mutating)
                                            ? null
                                            : () => _claimTier(tier, 'elite'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.goldBright,
                                          foregroundColor: Colors.black,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        child: Text(
                                          eliteDone ? 'تم' : 'ملكي',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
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
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _kMissions.length,
                        itemBuilder: (BuildContext _, int idx) {
                          final ({
                            String key,
                            String titleAr,
                            int pts,
                            bool weekly
                          }) m = _kMissions[idx];
                          final bool claimed =
                              _claimedMissions.contains('${m.key}:$today');
                          return Card(
                            color: const Color(0xFF131B2E),
                            child: ListTile(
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
                                  fontSize: 13,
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
                                  backgroundColor: AppColors.statusSuccess,
                                  foregroundColor: Colors.black,
                                ),
                                child: Text(
                                  claimed ? 'مكتمل' : 'استلام',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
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
    );
  }
}
