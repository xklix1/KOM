import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ConquestSiteInfo {
  const ConquestSiteInfo({
    required this.siteKey,
    required this.tileX,
    required this.tileY,
    required this.tileType,
    required this.nameAr,
    required this.nameEn,
    required this.buffAr,
    required this.buffEn,
    required this.status,
    required this.holdRequiredSecs,
    required this.currentHoldSecs,
    this.warStartsAt,
    this.warEndsAt,
    this.occupyingAllianceTag,
    this.occupyingAllianceName,
    this.occupyingLeaderName,
    this.rulerAllianceTag,
    this.rulerAllianceName,
    this.rulerName,
  });

  final String siteKey;
  final int tileX;
  final int tileY;
  final String tileType;
  final String nameAr;
  final String nameEn;
  final String buffAr;
  final String buffEn;
  final String status;
  final int holdRequiredSecs;
  final int currentHoldSecs;
  final DateTime? warStartsAt;
  final DateTime? warEndsAt;
  final String? occupyingAllianceTag;
  final String? occupyingAllianceName;
  final String? occupyingLeaderName;
  final String? rulerAllianceTag;
  final String? rulerAllianceName;
  final String? rulerName;

  bool get isCapital => siteKey == 'royal_capital';
  bool get isWar => status == 'war';
  MapCoord get coord => MapCoord(x: tileX, y: tileY);

  factory ConquestSiteInfo.fromJson(Map<Object?, Object?> raw) {
    String readStr(String k, [String def = '']) {
      final Object? v = raw[k];
      if (v == null) return def;
      final String s = v.toString().trim();
      return s.isEmpty ? def : s;
    }

    String? readOpt(String k) {
      final String s = readStr(k);
      return s.isEmpty ? null : s;
    }

    int readInt(String k, int def) {
      final Object? v = raw[k];
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? def;
    }

    DateTime? readDate(String k) {
      final String? s = readOpt(k);
      return s == null ? null : DateTime.tryParse(s)?.toUtc();
    }

    return ConquestSiteInfo(
      siteKey: readStr('site_key'),
      tileX: readInt('tile_x', 100),
      tileY: readInt('tile_y', 100),
      tileType: readStr('tile_type', 'regional_city'),
      nameAr: readStr('name_ar', 'مدينة استراتيجية'),
      nameEn: readStr('name_en', 'Strategic City'),
      buffAr: readStr('buff_ar'),
      buffEn: readStr('buff_en'),
      status: readStr('status', 'peace'),
      holdRequiredSecs: readInt('hold_required_secs', 3600),
      currentHoldSecs: readInt('current_hold_secs', 0),
      warStartsAt: readDate('war_starts_at'),
      warEndsAt: readDate('war_ends_at'),
      occupyingAllianceTag: readOpt('occupying_alliance_tag'),
      occupyingAllianceName: readOpt('occupying_alliance_name'),
      occupyingLeaderName: readOpt('occupying_leader_name'),
      rulerAllianceTag: readOpt('ruler_alliance_tag'),
      rulerAllianceName: readOpt('ruler_alliance_name'),
      rulerName: readOpt('ruler_name'),
    );
  }
}

/// Computes the exact upcoming Monday 16:00 UTC window cleanly in Dart so the
/// countdown is ALWAYS live and accurate (never `--:--:--`).
DateTime computeNextMonday16Utc(DateTime fromUtc) {
  final DateTime utc = fromUtc.toUtc();
  final DateTime mondayStart = DateTime.utc(
    utc.year,
    utc.month,
    utc.day - (utc.weekday - DateTime.monday),
    16,
  );
  if (!utc.isBefore(mondayStart.add(const Duration(hours: 6)))) {
    return mondayStart.add(const Duration(days: 7));
  }
  return mondayStart;
}

/// Reusable luxury full-bleed banner Conquest Hub body, embedded directly in
/// the Events Center tab AND inside [ConquestEventSheet].
class ConquestHubBody extends ConsumerStatefulWidget {
  const ConquestHubBody({
    required this.isArabic,
    this.onJumpToCoord,
    this.closeSheetOnAction = false,
    super.key,
  });

  final bool isArabic;
  final ValueChanged<MapCoord>? onJumpToCoord;
  final bool closeSheetOnAction;

  @override
  ConsumerState<ConquestHubBody> createState() => _ConquestHubBodyState();
}

class _ConquestHubBodyState extends ConsumerState<ConquestHubBody> {
  List<ConquestSiteInfo> _sites = _defaultSites;
  bool _isLoading = true;
  bool _isTogglingAdmin = false;
  bool _isAdmin = false;
  Timer? _tickTimer;

  static const List<ConquestSiteInfo> _defaultSites = <ConquestSiteInfo>[
    ConquestSiteInfo(
      siteKey: 'royal_capital',
      tileX: 300,
      tileY: 300,
      tileType: 'global_exchange',
      nameAr: 'العاصمة الملكية',
      nameEn: 'Royal Capital',
      buffAr: 'حكم السيرفر + تعيين الألقاب الملكية +15% هجوم ودفاع للتحالف',
      buffEn: 'Server Sovereignty + Royal Titles +15% Attack & Defense',
      status: 'peace',
      holdRequiredSecs: 3600,
      currentHoldSecs: 0,
    ),
    ConquestSiteInfo(
      siteKey: 'city_north_econ',
      tileX: 150,
      tileY: 150,
      tileType: 'regional_city',
      nameAr: 'مدينة الشمال الاقتصادية',
      nameEn: 'Northern Economic City',
      buffAr: '+15% إنتاج الموارد وسرعة الجمع للتحالف',
      buffEn: '+15% Alliance Resource Output & Gather Speed',
      status: 'peace',
      holdRequiredSecs: 3600,
      currentHoldSecs: 0,
    ),
    ConquestSiteInfo(
      siteKey: 'city_east_mil',
      tileX: 450,
      tileY: 150,
      tileType: 'regional_city',
      nameAr: 'مدينة الشرق العسكرية',
      nameEn: 'Eastern Military City',
      buffAr: '+10% هجوم جميع قوات التحالف',
      buffEn: '+10% Alliance All Troops Attack',
      status: 'peace',
      holdRequiredSecs: 3600,
      currentHoldSecs: 0,
    ),
    ConquestSiteInfo(
      siteKey: 'city_west_def',
      tileX: 150,
      tileY: 450,
      tileType: 'regional_city',
      nameAr: 'مدينة الغرب الدفاعية',
      nameEn: 'Western Fortress City',
      buffAr: '+10% دفاع وحيوية قوات التحالف',
      buffEn: '+10% Alliance Defense & Vitality',
      status: 'peace',
      holdRequiredSecs: 3600,
      currentHoldSecs: 0,
    ),
    ConquestSiteInfo(
      siteKey: 'city_south_log',
      tileX: 450,
      tileY: 450,
      tileType: 'regional_city',
      nameAr: 'مدينة الجنوب اللوجستية',
      nameEn: 'Southern Logistics City',
      buffAr: '+15% سرعة مسير وتدريب قوات التحالف',
      buffEn: '+15% Alliance March & Training Speed',
      status: 'peace',
      holdRequiredSecs: 3600,
      currentHoldSecs: 0,
    ),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_loadOverview());
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOverview() async {
    try {
      final Object? resp = await Supabase.instance.client.rpc<Object?>(
        'get_conquest_overview',
      );
      if (resp is Map<Object?, Object?> && mounted) {
        final bool isAdm = resp['is_admin'] == true;
        final Object? rawSites = resp['sites'];
        if (rawSites is List<Object?> && rawSites.isNotEmpty) {
          final List<ConquestSiteInfo> parsed = <ConquestSiteInfo>[];
          for (final Object? entry in rawSites) {
            if (entry is Map<Object?, Object?>) {
              parsed.add(ConquestSiteInfo.fromJson(entry));
            }
          }
          if (parsed.isNotEmpty) {
            setState(() {
              _sites = parsed;
              _isAdmin = isAdm;
            });
          }
        }
      }
    } on Object {
      // Fallback to default schedule with live Monday 16:00 UTC countdown.
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _adminToggleWar(bool openWar) async {
    if (_isTogglingAdmin) return;
    setState(() => _isTogglingAdmin = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'admin_toggle_conquest_war',
        params: <String, Object?>{'p_open_war': openWar},
      );
      await _loadOverview();
    } on Object catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.toString()),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isTogglingAdmin = false);
      }
    }
  }

  String _formatCountdown(DateTime target, DateTime nowUtc) {
    final int secs = target.difference(nowUtc).inSeconds;
    if (secs <= 0) return '00:00:00';
    final int days = secs ~/ 86400;
    final int h = (secs % 86400) ~/ 3600;
    final int m = (secs % 3600) ~/ 60;
    final int s = secs % 60;
    final String hms = '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
    return days > 0 ? '${days}D $hms' : hms;
  }

  String _formatMmSs(int totalSecs) {
    final int clamped = totalSecs < 0 ? 0 : totalSecs;
    final int m = clamped ~/ 60;
    final int s = clamped % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool anyWarActive = _sites.any((ConquestSiteInfo s) => s.isWar);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Schedule bar + optional Admin War Toggle
        Container(
          margin: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF282015), Color(0xFF17130E)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.goldBright.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: <Widget>[
              Image.asset(
                GameAssets.btnRoyalCapital,
                width: 26,
                height: 26,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const Icon(
                  LucideIcons.crown,
                  color: AppColors.goldBright,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isArabic
                      ? 'كل يوم إثنين 16:00 - 22:00 UTC • صمود 60 دقيقة للفوز'
                      : 'Every Monday 16:00-22:00 UTC • 60m Continuous Hold Wins',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              if (_isAdmin)
                ElevatedButton(
                  onPressed: _isTogglingAdmin
                      ? null
                      : () => unawaited(_adminToggleWar(!anyWarActive)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: anyWarActive
                        ? const Color(0xFF1F4E79)
                        : const Color(0xFFB83232),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  child: Text(
                    anyWarActive
                        ? (isArabic ? 'إنهاء الحرب' : 'End War')
                        : (isArabic ? 'فتح الحرب' : 'Start War'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_isLoading)
          const LinearProgressIndicator(
            minHeight: 2,
            color: AppColors.goldBright,
            backgroundColor: Colors.white12,
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 16),
            itemCount: _sites.length,
            separatorBuilder: (BuildContext _, int _) =>
                const SizedBox(height: 12),
            itemBuilder: (BuildContext context, int index) {
              return _buildCinematicSiteCard(
                context,
                site: _sites[index],
                nowUtc: nowUtc,
                isArabic: isArabic,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCinematicSiteCard(
    BuildContext context, {
    required ConquestSiteInfo site,
    required DateTime nowUtc,
    required bool isArabic,
  }) {
    final DateTime fallbackMon = computeNextMonday16Utc(nowUtc);
    final DateTime effStarts = site.warStartsAt ?? fallbackMon;
    final DateTime effEnds =
        site.warEndsAt ?? effStarts.add(const Duration(hours: 6));

    final String countdown = site.isWar
        ? (isArabic
            ? 'نهاية الحرب: ${_formatCountdown(effEnds, nowUtc)}'
            : 'War Ends: ${_formatCountdown(effEnds, nowUtc)}')
        : (isArabic
            ? 'سيبدأ الحدث قريباً: ${_formatCountdown(effStarts, nowUtc)}'
            : 'Starts in: ${_formatCountdown(effStarts, nowUtc)}');

    final double holdProgress = site.holdRequiredSecs > 0
        ? (site.currentHoldSecs / site.holdRequiredSecs).clamp(0.0, 1.0)
        : 0.0;

    final String bannerPath = GameAssets.conquestBannerForSite(site.siteKey);
    final String fallbackBanner = site.isCapital
        ? GameAssets.eventBannerKillPvp
        : GameAssets.eventBannerConstruction;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: site.isCapital
              ? AppColors.goldBright
              : (site.isWar
                  ? const Color(0xFFFF5252)
                  : AppColors.goldBright.withValues(alpha: 0.42)),
          width: site.isCapital ? 1.6 : 1.1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Full-bleed Conquerors-style Cinematic Banner Header
          SizedBox(
            height: site.isCapital ? 148 : 118,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  bannerPath,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Image.asset(
                    fallbackBanner,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        Container(color: const Color(0xFF1F1A14)),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.black.withValues(alpha: 0.25),
                        const Color(0xFF12100D).withValues(alpha: 0.92),
                      ],
                    ),
                  ),
                ),
                // Top-start status pill
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: site.isWar
                          ? const Color(0xD88B1E1E)
                          : const Color(0xD815334F),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: site.isWar
                            ? const Color(0xFFFF6B6B)
                            : const Color(0xFF64B5F6),
                      ),
                    ),
                    child: Text(
                      site.isWar
                          ? (isArabic ? 'حرب مفتوحة الآن' : 'WAR LIVE NOW')
                          : (isArabic ? 'درع سلام' : 'PEACE SHIELD'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                // Top-end coords badge
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.goldBright.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      'K1 (${site.tileX}, ${site.tileY})',
                      style: AppTypography.tabular(
                        const TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                // Bottom title + green countdown (matching Conquerors screenshot)
                PositionedDirectional(
                  bottom: 10,
                  start: 12,
                  end: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? site.nameAr : site.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: site.isCapital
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
                        countdown,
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
              ],
            ),
          ),

          // Lower luxury info strip + actions
          Container(
            color: const Color(0xFF171410),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isArabic ? site.buffAr : site.buffEn,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFE6C87E),
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (site.rulerName != null &&
                    site.rulerName!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    isArabic
                        ? 'الحاكم الحالي: ${site.rulerAllianceTag != null ? '[${site.rulerAllianceTag}] ' : ''}${site.rulerName}'
                        : 'Current Ruler: ${site.rulerAllianceTag != null ? '[${site.rulerAllianceTag}] ' : ''}${site.rulerName}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                  ),
                ],
                if (site.isWar && site.occupyingLeaderName != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'المسيطر حالياً: [${site.occupyingAllianceTag ?? ''}] ${site.occupyingLeaderName}'
                              : 'Occupying: [${site.occupyingAllianceTag ?? ''}] ${site.occupyingLeaderName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFFFFC107),
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                      Text(
                        '${_formatMmSs(site.currentHoldSecs)} / ${_formatMmSs(site.holdRequiredSecs)}',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelSmall!.copyWith(
                                color: const Color(0xFFFFC107),
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: holdProgress,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      color: const Color(0xFFFFC107),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          if (widget.closeSheetOnAction) {
                            Navigator.of(context).pop();
                          }
                          widget.onJumpToCoord?.call(site.coord);
                        },
                        icon: const Icon(LucideIcons.mapPin, size: 15),
                        label: Text(
                          isArabic ? 'عرض على الخريطة' : 'Locate on Map',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.goldBright,
                          side: BorderSide(
                            color: AppColors.goldBright.withValues(alpha: 0.65),
                          ),
                          padding: const EdgeInsetsDirectional.symmetric(
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                    if (site.isWar) ...<Widget>[
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (widget.closeSheetOnAction) {
                              Navigator.of(context).pop();
                            }
                            unawaited(
                              MarchDispatchSheet.show(
                                context,
                                targetCoord: site.coord,
                                targetLabel:
                                    isArabic ? site.nameAr : site.nameEn,
                                marchType: MarchType.attack,
                              ),
                            );
                          },
                          icon: const Icon(LucideIcons.swords, size: 15),
                          label: Text(
                            isArabic ? 'هجوم' : 'Attack',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFB83232),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsetsDirectional.symmetric(
                              vertical: 8,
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
        ],
      ),
    );
  }
}

/// Modal wrapper opened when tapping the Royal Capital status banner on the World Map.
class ConquestEventSheet extends StatelessWidget {
  const ConquestEventSheet({
    required this.isArabic,
    this.onJumpToCoord,
    super.key,
  });

  final bool isArabic;
  final ValueChanged<MapCoord>? onJumpToCoord;

  static Future<void> show(
    BuildContext context, {
    required bool isArabic,
    ValueChanged<MapCoord>? onJumpToCoord,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) => ConquestEventSheet(
        isArabic: isArabic,
        onJumpToCoord: onJumpToCoord,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('conquest_event_sheet'),
      height: MediaQuery.sizeOf(context).height * 0.92,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Dedicated Blank AAA Capital Conquest Template
                Image.asset(
                  'assets/images/ui/capital_conquest_template.jpg',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const ColoredBox(color: Color(0xFF0A101D)),
                ),

                // 2. Top Imperial Title
                Positioned(
                  left: w * 0.14,
                  right: w * 0.16,
                  top: h * 0.016,
                  height: h * 0.062,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isArabic
                            ? 'حرب السيطرة على العاصمة والمدن'
                            : 'Royal Capital & Cities Conquest',
                        style: const TextStyle(
                          color: Color(0xFFFFE7A0),
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          shadows: <Shadow>[
                            Shadow(
                              color: Colors.black87,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Top-Right Close / Back Button inside painted square plate
                Positioned(
                  left: w * 0.858,
                  top: h * 0.018,
                  width: w * 0.120,
                  height: h * 0.062,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(10),
                      child: const Center(
                        child: Icon(
                          LucideIcons.x,
                          color: Color(0xFFFFE59A),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Conquest Hub Body mounted cleanly inside the imperial template
                Positioned(
                  left: w * 0.056,
                  right: w * 0.056,
                  top: h * 0.125,
                  bottom: h * 0.035,
                  child: ConquestHubBody(
                    isArabic: isArabic,
                    onJumpToCoord: onJumpToCoord,
                    closeSheetOnAction: true,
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
