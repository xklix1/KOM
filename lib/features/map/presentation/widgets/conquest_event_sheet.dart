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

/// Weekly Royal Capital & 4 Regional Cities Conquest Event Hub.
class ConquestEventSheet extends ConsumerStatefulWidget {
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
  ConsumerState<ConquestEventSheet> createState() => _ConquestEventSheetState();
}

class _ConquestEventSheetState extends ConsumerState<ConquestEventSheet> {
  List<ConquestSiteInfo> _sites = _defaultSites;
  bool _isLoading = true;
  bool _isTogglingAdmin = false;
  bool _isAdmin = false;
  Timer? _tickTimer;

  static const List<ConquestSiteInfo> _defaultSites = <ConquestSiteInfo>[
    ConquestSiteInfo(
      siteKey: 'royal_capital',
      tileX: 100,
      tileY: 100,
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
      tileX: 50,
      tileY: 50,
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
      tileX: 150,
      tileY: 50,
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
      tileX: 50,
      tileY: 150,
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
      tileX: 150,
      tileY: 150,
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
      // Fallback to default schedule cleanly in offline / test mode.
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

  String _formatCountdown(DateTime? target, DateTime nowUtc) {
    if (target == null) return '--:--:--';
    final int secs = target.difference(nowUtc).inSeconds;
    if (secs <= 0) return '00:00:00';
    final int days = secs ~/ 86400;
    final int h = (secs % 86400) ~/ 3600;
    final int m = (secs % 3600) ~/ 60;
    final int s = secs % 60;
    final String hms = '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
    return days > 0 ? '${days}d $hms' : hms;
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
    final bool isAdmin = _isAdmin;
    final bool anyWarActive = _sites.any((ConquestSiteInfo s) => s.isWar);

    return SafeArea(
      top: false,
      child: Container(
        key: const Key('conquest_event_sheet'),
        height: MediaQuery.sizeOf(context).height * 0.84,
        margin: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 10),
        padding: const EdgeInsetsDirectional.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF1A1F2C),
              Color(0xFF0E121B),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.goldBright.withValues(alpha: 0.72),
            width: 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Header
            Row(
              children: <Widget>[
                Image.asset(
                  GameAssets.btnRoyalCapital,
                  width: 32,
                  height: 32,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.crown,
                    color: AppColors.goldBright,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic
                            ? 'حرب السيطرة على العاصمة والمدن'
                            : 'Royal Capital & Cities Conquest',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                      Text(
                        isArabic
                            ? 'كل يوم إثنين 16:00 - 22:00 UTC • صمود 60 دقيقة للفوز'
                            : 'Every Monday 16:00-22:00 UTC • 60m Hold Wins',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                if (isAdmin)
                  TextButton(
                    onPressed: _isTogglingAdmin
                        ? null
                        : () => unawaited(_adminToggleWar(!anyWarActive)),
                    style: TextButton.styleFrom(
                      foregroundColor: anyWarActive
                          ? const Color(0xFF90CAF9)
                          : const Color(0xFFFF7A7A),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    LucideIcons.x,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (_isLoading)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.goldBright,
                backgroundColor: Colors.white12,
              ),

            Expanded(
              child: ListView.separated(
                itemCount: _sites.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  return _buildSiteCard(
                    context,
                    site: _sites[index],
                    nowUtc: nowUtc,
                    isArabic: isArabic,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSiteCard(
    BuildContext context, {
    required ConquestSiteInfo site,
    required DateTime nowUtc,
    required bool isArabic,
  }) {
    final Color borderCol = site.isCapital
        ? AppColors.goldBright
        : (site.isWar
            ? const Color(0xFFE05252)
            : const Color(0xFF42A5F5).withValues(alpha: 0.55));
    final String timerLabel = site.isWar
        ? (isArabic
            ? 'نهاية الحرب: ${_formatCountdown(site.warEndsAt, nowUtc)}'
            : 'War Ends: ${_formatCountdown(site.warEndsAt, nowUtc)}')
        : (isArabic
            ? 'الحرب القادمة: ${_formatCountdown(site.warStartsAt, nowUtc)}'
            : 'Next War: ${_formatCountdown(site.warStartsAt, nowUtc)}');
    final double holdProgress = site.holdRequiredSecs > 0
        ? (site.currentHoldSecs / site.holdRequiredSecs).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: site.isCapital
            ? const Color(0xFF221E18)
            : const Color(0xFF151A25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderCol.withValues(alpha: site.isCapital ? 0.85 : 0.55),
          width: site.isCapital ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                site.isCapital ? LucideIcons.crown : LucideIcons.castle,
                color: site.isCapital
                    ? AppColors.goldBright
                    : const Color(0xFF70C4FF),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isArabic ? site.nameAr : site.nameEn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: site.isWar
                      ? const Color(0xFF5A1A1A)
                      : const Color(0xFF17334D),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: site.isWar
                        ? const Color(0xFFFF6B6B)
                        : const Color(0xFF5EC2FF),
                  ),
                ),
                child: Text(
                  site.isWar
                      ? (isArabic ? 'حرب مفتوحة' : 'WAR LIVE')
                      : (isArabic ? 'درع سلام' : 'PEACE'),
                  style: TextStyle(
                    color: site.isWar
                        ? const Color(0xFFFFA5A5)
                        : const Color(0xFF90CAF9),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isArabic ? site.buffAr : site.buffEn,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF7BE88C),
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'K1 (${site.tileX}, ${site.tileY})',
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ),
              Text(
                timerLabel,
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          if (site.rulerName != null && site.rulerName!.isNotEmpty) ...<Widget>[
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
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
                    Navigator.of(context).pop();
                    widget.onJumpToCoord?.call(site.coord);
                  },
                  icon: const Icon(LucideIcons.mapPin, size: 15),
                  label: Text(
                    isArabic ? 'عرض على الخريطة' : 'Locate',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.goldBright,
                    side: BorderSide(
                      color: AppColors.goldBright.withValues(alpha: 0.6),
                    ),
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
                  ),
                ),
              ),
              if (site.isWar) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      unawaited(
                        MarchDispatchSheet.show(
                          context,
                          targetCoord: site.coord,
                          targetLabel: isArabic ? site.nameAr : site.nameEn,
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
                      padding:
                          const EdgeInsetsDirectional.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
