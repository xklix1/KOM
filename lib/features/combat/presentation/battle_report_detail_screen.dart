import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/unit_tier_avatar.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_portrait_avatar.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BattleReportDetailScreen extends ConsumerStatefulWidget {
  const BattleReportDetailScreen({
    required this.report,
    this.onToggleFavorite,
    this.onShareToChat,
    this.onDeleteReport,
    super.key,
  });

  final BattleReport report;
  final Future<bool?> Function(String reportId)? onToggleFavorite;
  final Future<bool> Function(String reportId, String channel)? onShareToChat;
  final Future<bool> Function(String reportId)? onDeleteReport;

  @override
  ConsumerState<BattleReportDetailScreen> createState() =>
      _BattleReportDetailScreenState();
}

class _BattleReportDetailScreenState
    extends ConsumerState<BattleReportDetailScreen> {
  int _selectedTabIndex = 0;
  late bool _localFavorite;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _localFavorite = widget.report.isFavorite;
  }

  BattleReport _resolveLiveReport(CombatState combatState) {
    for (final BattleReport item in combatState.reports) {
      if (item.id == widget.report.id) {
        return item;
      }
    }
    return widget.report.copyWith(isFavorite: _localFavorite);
  }

  BattleReportDetails _resolveDetails(BattleReport report) {
    if (report.richDetails != null) {
      return report.richDetails!;
    }
    return BattleReportDetails(
      kingdomCode: 'K1',
      viewerSide: report.reportType == 'defense' ? 'defender' : 'attacker',
      attackerCoord: const MapCoord(x: 100, y: 100),
      defenderCoord: report.target,
      attackerPowerBefore: report.attackerLosses * 14 + 1200,
      attackerPowerLost: report.attackerLosses * 12,
      defenderPowerBefore: report.defenderLosses * 14 + 1000,
      defenderPowerLost: report.defenderLosses * 12,
      attackerTotals: BattleSideTotals(
        dead: report.attackerLosses,
        kills: report.defenderLosses,
      ),
      defenderTotals: BattleSideTotals(
        dead: report.defenderLosses,
        kills: report.attackerLosses,
        trapsLost: report.trapsTriggered,
        wallLevel: report.wallLevelIntel ?? 1,
      ),
    );
  }

  Future<void> _handleFavorite(BattleReport report) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final Future<bool?> Function(String) action = widget.onToggleFavorite ??
          (String id) =>
              ref.read(combatControllerProvider.notifier).toggleReportFavorite(id);
      final bool? nextFav = await action(report.id);
      if (mounted && nextFav != null) {
        setState(() => _localFavorite = nextFav);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleShare(BattleReport report, bool isArabic) async {
    final String? channel = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: AppSpacing.pagePadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isArabic ? 'مشاركة التقرير في الدردشة' : 'Share Report to Chat',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  key: const Key('share_report_global_button'),
                  leading: const Icon(
                    LucideIcons.globe,
                    color: AppColors.neonTechAccent,
                  ),
                  title: Text(isArabic ? 'الدردشة العامة' : 'Global Chat'),
                  subtitle: Text(
                    isArabic
                        ? 'نشر ملخص المعركة في القناة العامة'
                        : 'Post battle summary in global channel',
                  ),
                  onTap: () => Navigator.of(ctx).pop('global'),
                ),
                ListTile(
                  key: const Key('share_report_alliance_button'),
                  leading: const Icon(
                    LucideIcons.users,
                    color: AppColors.goldBright,
                  ),
                  title: Text(isArabic ? 'دردشة التحالف' : 'Alliance Chat'),
                  subtitle: Text(
                    isArabic
                        ? 'مشاركة التقرير مع أعضاء تحالفك'
                        : 'Share report with your alliance',
                  ),
                  onTap: () => Navigator.of(ctx).pop('alliance'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (channel == null || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final Future<bool> Function(String, String) action =
          widget.onShareToChat ??
              (String id, String ch) => ref
                  .read(combatControllerProvider.notifier)
                  .shareReportToChat(reportId: id, channel: ch);
      final bool ok = await action(report.id, channel);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? (isArabic
                      ? 'تمت مشاركة التقرير بنجاح.'
                      : 'Report shared successfully.')
                  : (ref.read(combatControllerProvider).errorMessage ??
                      (isArabic ? 'تعذرت المشاركة.' : 'Share failed.')),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _handleDelete(BattleReport report, bool isArabic) async {
    bool confirmed = true;
    if (report.isFavorite) {
      confirmed = await showDialog<bool>(
            context: context,
            builder: (BuildContext ctx) {
              return AlertDialog(
                title: Text(
                  isArabic ? 'حذف تقرير مفضل؟' : 'Delete Favorite Report?',
                ),
                content: Text(
                  isArabic
                      ? 'هذا التقرير محفوظ في المفضلة. هل تريد حذفه نهائياً؟'
                      : 'This report is starred as favorite. Delete anyway?',
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(isArabic ? 'إلغاء' : 'Cancel'),
                  ),
                  TextButton(
                    key: const Key('confirm_delete_favorite_report_button'),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(
                      isArabic ? 'حذف' : 'Delete',
                      style: const TextStyle(color: AppColors.statusDanger),
                    ),
                  ),
                ],
              );
            },
          ) ??
          false;
    }

    if (!confirmed || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final Future<bool> Function(String) action = widget.onDeleteReport ??
          (String id) =>
              ref.read(combatControllerProvider.notifier).deleteReport(id);
      final bool ok = await action(report.id);
      if (ok && mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CombatState combatState = ref.watch(combatControllerProvider);
    final BattleReport liveReport = _resolveLiveReport(combatState);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BattleReportDetails details = _resolveDetails(liveReport);

    final bool isVictory = liveReport.outcome == 'victory';

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double w = constraints.maxWidth;
            final double h = constraints.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Rendered AAA Blank Battle Report Template
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/ui/battle_report_template.jpg',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const ColoredBox(color: Color(0xFF090F1A)),
                  ),
                ),

                // 2. Top Header: Compact Actions (Delete/Share/Favorite) + Title + Top-Right Back Button
                Positioned(
                  left: w * 0.02,
                  top: h * 0.008,
                  width: w * 0.80,
                  height: h * 0.062,
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        key: const Key('report_action_delete'),
                        visualDensity: VisualDensity.compact,
                        onPressed: _isBusy
                            ? null
                            : () => _handleDelete(liveReport, isArabic),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: AppColors.statusDanger,
                        ),
                      ),
                      IconButton(
                        key: const Key('report_action_share'),
                        visualDensity: VisualDensity.compact,
                        onPressed: _isBusy
                            ? null
                            : () => _handleShare(liveReport, isArabic),
                        icon: const Icon(
                          LucideIcons.share2,
                          size: 18,
                          color: AppColors.goldBright,
                        ),
                      ),
                      IconButton(
                        key: const Key('report_action_favorite'),
                        visualDensity: VisualDensity.compact,
                        onPressed: _isBusy
                            ? null
                            : () => _handleFavorite(liveReport),
                        icon: Icon(
                          liveReport.isFavorite
                              ? Icons.star_rounded
                              : LucideIcons.star,
                          size: 19,
                          color: liveReport.isFavorite
                              ? AppColors.goldBright
                              : AppColors.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic
                                ? (isVictory ? 'انتصار المعركة' : 'تقرير المعركة')
                                : (isVictory ? 'Battle Victory' : 'Battle Report'),
                            style: textTheme.titleMedium?.copyWith(
                              color: isVictory
                                  ? AppColors.goldBright
                                  : const Color(0xFFFCA5A5),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: w * 0.84,
                  top: h * 0.006,
                  width: w * 0.15,
                  height: h * 0.064,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(
                          LucideIcons.arrowRight,
                          color: Color(0xFFF6E7C3),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Dual Commander Clash Row (mounted inside the 2 painted commander plaques!)
                // Left Plaque: Defender
                Positioned(
                  left: w * 0.048,
                  top: h * 0.132,
                  width: w * 0.410,
                  height: h * 0.125,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: w * 0.155,
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.asset(
                                GameAssets.hudExecAvatar,
                                width: (w * 0.125).clamp(38.0, 56.0),
                                height: (w * 0.125).clamp(38.0, 56.0),
                                fit: BoxFit.cover,
                                errorBuilder:
                                    (BuildContext _, Object _, StackTrace? _) =>
                                        const Icon(
                                  LucideIcons.shield,
                                  color: AppColors.statusInfo,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    liveReport.defenderName.isEmpty
                                        ? (isArabic ? 'المدافع' : 'Defender')
                                        : liveReport.defenderName,
                                    style: const TextStyle(
                                      color: Color(0xFFF6E7C3),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    '${isArabic ? 'خسائر' : 'Lost'}: ${NumberFormatter.compact(liveReport.defenderLosses)}',
                                    style: const TextStyle(
                                      color: Color(0xFFFCA5A5),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Right Plaque: Attacker
                Positioned(
                  left: w * 0.542,
                  top: h * 0.132,
                  width: w * 0.410,
                  height: h * 0.125,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    liveReport.attackerName.isEmpty
                                        ? (isArabic ? 'المهاجم' : 'Attacker')
                                        : liveReport.attackerName,
                                    style: const TextStyle(
                                      color: Color(0xFFF6E7C3),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    '${isArabic ? 'خسائر' : 'Lost'}: ${NumberFormatter.compact(liveReport.attackerLosses)}',
                                    style: const TextStyle(
                                      color: Color(0xFF93C5FD),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: w * 0.155,
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.asset(
                                GameAssets.hudCommanderPortrait,
                                width: (w * 0.125).clamp(38.0, 56.0),
                                height: (w * 0.125).clamp(38.0, 56.0),
                                fit: BoxFit.cover,
                                errorBuilder:
                                    (BuildContext _, Object _, StackTrace? _) =>
                                        const Icon(
                                  LucideIcons.swords,
                                  color: AppColors.goldBright,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 4. Three-Cell Bar (Tab Summary | Power Delta | Tab Troop Details) inside painted 3 cells!
                if (liveReport.isBattleReport) ...<Widget>[
                  Positioned(
                    left: w * 0.056,
                    top: h * 0.326,
                    width: w * 0.285,
                    height: h * 0.054,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('report_tab_troops'),
                        onTap: () => setState(() => _selectedTabIndex = 1),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          decoration: _selectedTabIndex == 1
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.goldBright,
                                    width: 1.4,
                                  ),
                                  color: AppColors.goldPrimary.withValues(
                                    alpha: 0.22,
                                  ),
                                )
                              : null,
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isArabic ? 'تفاصيل القوات' : 'Troop Details',
                              style: textTheme.labelSmall?.copyWith(
                                color: _selectedTabIndex == 1
                                    ? const Color(0xFFFFF8E1)
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.356,
                    top: h * 0.326,
                    width: w * 0.288,
                    height: h * 0.054,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          liveReport.target.formatted,
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.neonTechAccent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.658,
                    top: h * 0.326,
                    width: w * 0.286,
                    height: h * 0.054,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('report_tab_summary'),
                        onTap: () => setState(() => _selectedTabIndex = 0),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          decoration: _selectedTabIndex == 0
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.goldBright,
                                    width: 1.4,
                                  ),
                                  color: AppColors.goldPrimary.withValues(
                                    alpha: 0.22,
                                  ),
                                )
                              : null,
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isArabic ? 'تقرير مختصر' : 'Summary',
                              style: textTheme.labelSmall?.copyWith(
                                color: _selectedTabIndex == 0
                                    ? const Color(0xFFFFF8E1)
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                // 5. Recessed Troop Breakdown Vault (mounted cleanly INSIDE painted lower frame!)
                Positioned(
                  left: w * 0.056,
                  top: h * 0.436,
                  width: w * 0.888,
                  height: h * 0.538,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: liveReport.isBattleReport
                        ? (_selectedTabIndex == 0
                            ? _BattleSummaryTab(
                                report: liveReport,
                                details: details,
                                isArabic: isArabic,
                              )
                            : _TroopDetailsTab(
                                report: liveReport,
                                details: details,
                                isArabic: isArabic,
                              ))
                        : _ReconOrGatherDetailBody(
                            report: liveReport,
                            details: details,
                            isArabic: isArabic,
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

class _BattleSummaryTab extends StatelessWidget {
  const _BattleSummaryTab({
    required this.report,
    required this.details,
    required this.isArabic,
  });

  final BattleReport report;
  final BattleReportDetails details;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final bool isVictory = report.outcome == 'victory';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String utcStamp =
        report.createdAtUtc.toIso8601String().substring(0, 16).replaceFirst('T', ' ');

    return ListView(
      padding: const EdgeInsetsDirectional.only(bottom: 18),
      children: <Widget>[
        // 1. Option A Tactical Victory / Defeat Header Banner
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isVictory
                  ? const <Color>[
                      Color(0xFF113537),
                      Color(0xFF0E1D2A),
                      Color(0xFF090F1A),
                    ]
                  : const <Color>[
                      Color(0xFF3E141C),
                      Color(0xFF1D1018),
                      Color(0xFF090F1A),
                    ],
            ),
            border: Border(
              bottom: BorderSide(
                color: isVictory
                    ? AppColors.statusSuccess.withValues(alpha: 0.65)
                    : AppColors.statusDanger.withValues(alpha: 0.65),
                width: 1.4,
              ),
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$utcStamp UTC',
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isVictory
                              ? const <Color>[
                                  Color(0xFF14533C),
                                  Color(0xFF0E342C),
                                ]
                              : const <Color>[
                                  Color(0xFF7F1D1D),
                                  Color(0xFF450A0A),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isVictory
                              ? AppColors.goldBright
                              : AppColors.statusDanger,
                          width: 1.4,
                        ),
                      ),
                      child: Text(
                        isVictory
                            ? (isArabic ? 'فوز' : 'VICTORY')
                            : (isArabic ? 'هزيمة' : 'DEFEAT'),
                        style: textTheme.headlineSmall?.copyWith(
                          color: isVictory
                              ? AppColors.goldBright
                              : const Color(0xFFFCA5A5),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _battleSubtitle(report, isArabic),
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.neonTechAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isVictory
                        ? AppColors.goldBright
                        : AppColors.statusDanger,
                    width: 1.8,
                  ),
                ),
                child: ClipOval(
                  child: Image.asset(
                    GameAssets.hudExecAvatar,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        Icon(
                      isVictory ? LucideIcons.trophy : LucideIcons.shieldAlert,
                      color: AppColors.goldBright,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // 2. Commander VS Crest
        _CommanderVsBanner(
          report: report,
          details: details,
          isArabic: isArabic,
        ),

        const SizedBox(height: 10),

        // 2.5 Option A Tactical Side-by-Side Troop Loss Bars (Survived / Wounded / Killed)
        _TacticalTroopLossBarsCard(
          attackerName: report.attackerName,
          defenderName: report.defenderName,
          attacker: details.attackerTotals,
          defender: details.defenderTotals,
          isArabic: isArabic,
        ),

        const SizedBox(height: 10),

        // 3. Mirrored 7-Row Battle Summary Table
        _MirroredSummaryTable(
          details: details,
          isArabic: isArabic,
        ),

        const SizedBox(height: 10),

        // 4. Spoils of War (4 Resources)
        _SpoilsSectionCard(
          loot: report.lootBundle,
          isArabic: isArabic,
        ),

        if (details.rebelRewards != null) ...<Widget>[
          const SizedBox(height: 10),
          _RebelRewardsSectionCard(
            rewards: details.rebelRewards!,
            isArabic: isArabic,
          ),
        ],

        const SizedBox(height: 10),

        // 5. Commander Buffs / Debuffs Comparison Table (with Initiative, Speed & Dodge)
        _CommanderBuffsComparisonCard(
          attackerName: report.attackerName,
          defenderName: report.defenderName,
          attBuffs: details.attackerBuffs,
          defBuffs: details.defenderBuffs,
          highlights: details.combatHighlights,
          isArabic: isArabic,
        ),
      ],
    );
  }
}

class _TroopDetailsTab extends StatelessWidget {
  const _TroopDetailsTab({
    required this.report,
    required this.details,
    required this.isArabic,
  });

  final BattleReport report;
  final BattleReportDetails details;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<BattleClassBreakdown> attClasses = details.attackerClasses.isEmpty
        ? _zeroClassBreakdowns()
        : details.attackerClasses;
    final List<BattleClassBreakdown> defClasses = details.defenderClasses.isEmpty
        ? _zeroClassBreakdowns()
        : details.defenderClasses;

    return ListView(
      padding: const EdgeInsetsDirectional.only(bottom: 18, top: 8),
      children: <Widget>[
        _CommanderVsBanner(
          report: report,
          details: details,
          isArabic: isArabic,
        ),
        const SizedBox(height: 8),
        _MirroredSummaryTable(
          details: details,
          isArabic: isArabic,
        ),
        const SizedBox(height: 10),

        // Option A: Tactical Split Comparison with Color-Coded Casualty Legend
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
          child: Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1420),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: AppColors.goldPrimary.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                _LegendDot(
                  color: const Color(0xFF22C55E),
                  label: isArabic ? 'الناجون' : 'Survived',
                  textTheme: textTheme,
                ),
                _LegendDot(
                  color: const Color(0xFFF59E0B),
                  label: isArabic ? 'الجرحى' : 'Wounded',
                  textTheme: textTheme,
                ),
                _LegendDot(
                  color: const Color(0xFFEF4444),
                  label: isArabic ? 'القتلى' : 'Killed',
                  textTheme: textTheme,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Split Attacker / Defender Composition & 4-Class Tactical Cards
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF0D121D),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: AppColors.goldPrimary.withValues(alpha: 0.55),
                width: 1.1,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: AppRadii.cardRadius,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: _TroopCompositionColumn(
                        headerTitle: isArabic ? 'المهاجم' : 'Attacker',
                        headerColor: const Color(0xFF7F1D1D),
                        bodyColor: const Color(0xFF1A0F14),
                        totals: details.attackerTotals,
                        classes: attClasses,
                        squads: details.attackerSquads,
                        playerName: report.attackerName,
                        wallLevel: 0,
                        trapsLost: 0,
                        isArabic: isArabic,
                        textTheme: textTheme,
                      ),
                    ),
                    const VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: AppColors.borderGoldDark,
                    ),
                    Expanded(
                      child: _TroopCompositionColumn(
                        headerTitle: isArabic ? 'المدافع' : 'Defender',
                        headerColor: const Color(0xFF1E3A5F),
                        bodyColor: const Color(0xFF0D1626),
                        totals: details.defenderTotals,
                        classes: defClasses,
                        squads: details.defenderSquads,
                        playerName: report.defenderName,
                        wallLevel: details.defenderTotals.wallLevel,
                        trapsLost: details.defenderTotals.trapsLost,
                        isArabic: isArabic,
                        textTheme: textTheme,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<BattleClassBreakdown> _zeroClassBreakdowns() {
    return UnitType.values
        .map((UnitType t) => BattleClassBreakdown(unitType: t))
        .toList();
  }
}

class _TroopCompositionColumn extends StatelessWidget {
  const _TroopCompositionColumn({
    required this.headerTitle,
    required this.headerColor,
    required this.bodyColor,
    required this.totals,
    required this.classes,
    required this.squads,
    required this.playerName,
    required this.wallLevel,
    required this.trapsLost,
    required this.isArabic,
    required this.textTheme,
  });

  final String headerTitle;
  final Color headerColor;
  final Color bodyColor;
  final BattleSideTotals totals;
  final List<BattleClassBreakdown> classes;
  final List<BattleSquadDetail> squads;
  final String playerName;
  final int wallLevel;
  final int trapsLost;
  final bool isArabic;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final int sentSum =
        classes.fold<int>(0, (int s, BattleClassBreakdown c) => s + c.sent);

    return Container(
      color: bodyColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            color: headerColor,
            padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
            child: Text(
              headerTitle,
              textAlign: TextAlign.center,
              style: textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isArabic ? 'تفاصيل جنود الفيلق' : 'Force Composition',
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                // Multi-segment Class Bar
                ClipRRect(
                  borderRadius: AppRadii.pillRadius,
                  child: SizedBox(
                    height: 7,
                    child: Row(
                      children: <Widget>[
                        if (sentSum <= 0)
                          const Expanded(
                            child: ColoredBox(color: Color(0xFF2D3547)),
                          )
                        else
                          for (final BattleClassBreakdown c in classes)
                            if (c.sent > 0)
                              Expanded(
                                flex: c.sent,
                                child: ColoredBox(
                                  color: c.unitType.accentColor,
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                for (final BattleClassBreakdown c in classes) ...<Widget>[
                  _ClassSurvivalRow(
                    breakdown: c,
                    isArabic: isArabic,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 8),
                ],
                const Divider(height: 12, color: AppColors.borderGoldDark),
                Text(
                  playerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isArabic
                      ? 'قتلى: ${NumberFormatter.compact(totals.kills)} · خسائر: ${NumberFormatter.compact(totals.totalLosses)}'
                      : 'Kills: ${NumberFormatter.compact(totals.kills)} · Loss: ${NumberFormatter.compact(totals.totalLosses)}',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ),
                if (wallLevel > 0 || trapsLost > 0) ...<Widget>[
                  const SizedBox(height: 6),
                  _MiniDefenseRow(
                    icon: LucideIcons.brickWall,
                    label: isArabic ? 'السور Lv.$wallLevel' : 'Wall Lv.$wallLevel',
                    accent: AppColors.goldPrimary,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 4),
                  _MiniDefenseRow(
                    icon: LucideIcons.shieldAlert,
                    label: isArabic
                        ? 'فخاخ مستهلكة: ${NumberFormatter.full(trapsLost)}'
                        : 'Traps lost: ${NumberFormatter.full(trapsLost)}',
                    accent: AppColors.statusWarning,
                    textTheme: textTheme,
                  ),
                ],
                if (squads.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  for (final BattleSquadDetail sq in squads)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 6),
                      child: _SquadMiniCard(
                        squad: sq,
                        isArabic: isArabic,
                        textTheme: textTheme,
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
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.textTheme,
  });

  final Color color;
  final String label;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.55),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}

class _ClassSurvivalRow extends StatelessWidget {
  const _ClassSurvivalRow({
    required this.breakdown,
    required this.isArabic,
    required this.textTheme,
  });

  final BattleClassBreakdown breakdown;
  final bool isArabic;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final int pct = (breakdown.survivalRatio * 100).round().clamp(0, 100);
    final int sent = breakdown.sent;
    final int survived = breakdown.survived;
    final int wounded = breakdown.wounded;
    final int killed = breakdown.dead;

    return Container(
      padding: const EdgeInsetsDirectional.all(7),
      decoration: BoxDecoration(
        color: const Color(0xFF101726).withValues(alpha: 0.85),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: breakdown.unitType.accentColor.withValues(alpha: 0.35),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              UnitTierAvatar(
                unitType: breakdown.unitType,
                tier: 10,
                size: 28,
                showTierBadge: false,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      breakdown.unitType.label(isArabic: isArabic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                    Text(
                      NumberFormatter.compact(sent),
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 9.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 5,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.16),
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.5),
                    width: 0.7,
                  ),
                ),
                child: Text(
                  '$pct%',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: const Color(0xFF4ADE80),
                      fontWeight: FontWeight.w800,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // 3-Segment Tactical Bar: Survived (Green) | Wounded (Amber) | Killed (Red)
          ClipRRect(
            borderRadius: AppRadii.pillRadius,
            child: SizedBox(
              height: 6,
              child: Row(
                children: <Widget>[
                  if (sent <= 0)
                    const Expanded(
                      child: ColoredBox(color: Color(0xFF252D3D)),
                    )
                  else ...<Widget>[
                    if (survived > 0)
                      Expanded(
                        flex: survived,
                        child: const ColoredBox(color: Color(0xFF22C55E)),
                      ),
                    if (wounded > 0)
                      Expanded(
                        flex: wounded,
                        child: const ColoredBox(color: Color(0xFFF59E0B)),
                      ),
                    if (killed > 0)
                      Expanded(
                        flex: killed,
                        child: const ColoredBox(color: Color(0xFFEF4444)),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  NumberFormatter.compact(survived),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: const Color(0xFF4ADE80),
                      fontWeight: FontWeight.w700,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  NumberFormatter.compact(wounded),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: const Color(0xFFFBBF24),
                      fontWeight: FontWeight.w700,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  NumberFormatter.compact(killed),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: const Color(0xFFF87171),
                      fontWeight: FontWeight.w700,
                      fontSize: 9.5,
                    ),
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

class _SquadMiniCard extends StatelessWidget {
  const _SquadMiniCard({
    required this.squad,
    required this.isArabic,
    required this.textTheme,
  });

  final BattleSquadDetail squad;
  final bool isArabic;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final UnitTierSpec spec =
        CombatCatalog.tierSpec(squad.unitType, squad.tier);
    return Container(
      padding: const EdgeInsetsDirectional.all(6),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark.withValues(alpha: 0.85),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: squad.unitType.accentColor.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              UnitTierAvatar(
                unitType: squad.unitType,
                tier: squad.tier,
                size: 28,
                showTierBadge: true,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      spec.localizedName(isArabic: isArabic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      isArabic
                          ? 'المستوى T${squad.tier} · ${squad.unitType.label(isArabic: true)}'
                          : 'T${squad.tier} · ${squad.unitType.label(isArabic: false)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (squad.heroName != null && squad.heroName!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 3),
            Row(
              children: <Widget>[
                if (squad.heroKey != null && squad.heroKey!.isNotEmpty)
                  HeroPortraitAvatar(
                    heroKey: squad.heroKey!,
                    size: 18,
                    borderWidth: 1.0,
                  )
                else
                  const Icon(
                    LucideIcons.award,
                    size: 11,
                    color: AppColors.neonTechAccent,
                  ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${squad.heroName!} (Lv.${squad.heroLevel ?? 1})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.neonTechAccent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (squad.heroStars != null && squad.heroStars! > 0) ...<Widget>[
                  const SizedBox(width: 4),
                  const Icon(
                    LucideIcons.star,
                    size: 10,
                    color: AppColors.goldBright,
                  ),
                  Text(
                    '${squad.heroStars}',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.goldBright,
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: <Widget>[
              Text(
                '${isArabic ? 'ناجٍ' : 'Surv'}: ${NumberFormatter.compact(squad.survived)}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.statusSuccess,
                    fontSize: 9.5,
                  ),
                ),
              ),
              Text(
                '${isArabic ? 'جرحى' : 'Wnd'}: ${NumberFormatter.compact(squad.wounded)}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.statusWarning,
                    fontSize: 9.5,
                  ),
                ),
              ),
              Text(
                '${isArabic ? 'قتلى' : 'Dead'}: ${NumberFormatter.compact(squad.dead)}',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: AppColors.statusDanger,
                    fontSize: 9.5,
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

class _MiniDefenseRow extends StatelessWidget {
  const _MiniDefenseRow({
    required this.icon,
    required this.label,
    required this.accent,
    required this.textTheme,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 13, color: accent),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textPrimary,
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _CommanderVsBanner extends StatelessWidget {
  const _CommanderVsBanner({
    required this.report,
    required this.details,
    required this.isArabic,
  });

  final BattleReport report;
  final BattleReportDetails details;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _CommanderTile(
              name: report.attackerName,
              coord:
                  '${details.kingdomCode}:(${details.attackerCoord.x},${details.attackerCoord.y})',
              badgeColor: AppColors.statusDanger,
              roleIcon: LucideIcons.swords,
              textTheme: textTheme,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.goldBevelGradient,
                border: Border.all(color: AppColors.goldBright, width: 1.4),
              ),
              child: const Center(
                child: Text(
                  'VS',
                  style: TextStyle(
                    color: Color(0xFF1A1206),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _CommanderTile(
              name: report.defenderName,
              coord:
                  '${details.kingdomCode}:(${details.defenderCoord.x},${details.defenderCoord.y})',
              badgeColor: AppColors.statusInfo,
              roleIcon: LucideIcons.shield,
              textTheme: textTheme,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommanderTile extends StatelessWidget {
  const _CommanderTile({
    required this.name,
    required this.coord,
    required this.badgeColor,
    required this.roleIcon,
    required this.textTheme,
  });

  final String name;
  final String coord;
  final Color badgeColor;
  final IconData roleIcon;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: AppRadii.cardRadius,
                border: Border.all(color: AppColors.goldPrimary, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  GameAssets.hudExecAvatar,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.userRound,
                    color: AppColors.goldBright,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: -4,
              end: -4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.0),
                ),
                child: Icon(roleIcon, size: 11, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          coord,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.coordinates.copyWith(
            color: AppColors.textSecondary,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}

class _MirroredSummaryTable extends StatelessWidget {
  const _MirroredSummaryTable({
    required this.details,
    required this.isArabic,
  });

  final BattleReportDetails details;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BattleSideTotals att = details.attackerTotals;
    final BattleSideTotals def = details.defenderTotals;

    final List<({String label, String left, String right, Color leftC, Color rightC})>
        rows = <({
          String label,
          String left,
          String right,
          Color leftC,
          Color rightC,
        })>[
      (
        label: isArabic ? 'قوة القتال المفقودة' : 'Power Lost',
        left: NumberFormatter.full(details.attackerPowerLost),
        right: NumberFormatter.full(details.defenderPowerLost),
        leftC: AppColors.statusDanger,
        rightC: AppColors.statusDanger,
      ),
      (
        label: isArabic ? 'قتلى الأعداء' : 'Enemy Kills',
        left: NumberFormatter.full(att.kills),
        right: NumberFormatter.full(def.kills),
        leftC: AppColors.goldBright,
        rightC: AppColors.goldBright,
      ),
      (
        label: isArabic ? 'مجمل قوة الجيش' : 'Total Army Power',
        left: NumberFormatter.full(details.attackerPowerBefore),
        right: NumberFormatter.full(details.defenderPowerBefore),
        leftC: AppColors.textPrimary,
        rightC: AppColors.textPrimary,
      ),
      (
        label: isArabic ? 'خسائر جيوشي' : 'Troops Lost',
        left: NumberFormatter.full(att.dead),
        right: NumberFormatter.full(def.dead),
        leftC: AppColors.statusDanger,
        rightC: AppColors.statusDanger,
      ),
      (
        label: isArabic ? 'الجرحى في جيوشي' : 'Wounded',
        left: NumberFormatter.full(att.wounded),
        right: NumberFormatter.full(def.wounded),
        leftC: AppColors.statusWarning,
        rightC: AppColors.statusWarning,
      ),
      (
        label: isArabic ? 'الجنود الناجون' : 'Survivors',
        left: NumberFormatter.full(att.survived),
        right: NumberFormatter.full(def.survived),
        leftC: AppColors.statusSuccess,
        rightC: AppColors.statusSuccess,
      ),
      (
        label: isArabic ? 'خسائر الأفخاخ' : 'Traps Lost',
        left: NumberFormatter.full(att.trapsLost),
        right: NumberFormatter.full(def.trapsLost),
        leftC: AppColors.textSecondary,
        rightC: AppColors.statusWarning,
      ),
    ];

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151822),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          children: <Widget>[
            for (int i = 0; i < rows.length; i++)
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                color: i.isEven
                    ? const Color(0xFF1A1E2A)
                    : const Color(0xFF131620),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        rows[i].left,
                        textAlign: TextAlign.center,
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: rows[i].leftC,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        rows[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: const Color(0xFFE7DEC9),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        rows[i].right,
                        textAlign: TextAlign.center,
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: rows[i].rightC,
                            fontWeight: FontWeight.w700,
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
    );
  }
}

class _RebelRewardsSectionCard extends StatelessWidget {
  const _RebelRewardsSectionCard({
    required this.rewards,
    required this.isArabic,
  });

  final Map<String, Object?> rewards;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<String> pills = <String>[];
    final int xp = (rewards['commander_xp'] as num?)?.toInt() ?? 0;
    if (xp > 0) {
      pills.add(isArabic ? '+$xp خبرة القائد' : '+$xp Cmd XP');
    }
    final int heroXp = (rewards['hero_xp'] as num?)?.toInt() ?? 0;
    if (heroXp > 0) {
      pills.add(isArabic ? '+$heroXp خبرة الأبطال' : '+$heroXp Hero XP');
    }
    final int sp = (rewards['speedup_5m'] as num?)?.toInt() ?? 0;
    if (sp > 0) {
      pills.add(isArabic ? '${sp}x مسرّع 5د' : '${sp}x 5m Speedup');
    }
    final int books = (rewards['hero_xp_book_small'] as num?)?.toInt() ?? 0;
    if (books > 0) {
      pills.add(isArabic ? '${books}x كتاب خبرة بطل' : '${books}x Hero XP Book');
    }
    final int shards = (rewards['hero_shard_generic'] as num?)?.toInt() ?? 0;
    if (shards > 0) {
      pills.add(isArabic ? '${shards}x شظية بطل' : '${shards}x Hero Shard');
    }
    final String? crystal = rewards['crystal_key'] as String?;
    if (crystal != null && crystal.isNotEmpty) {
      pills.add(
        isArabic
            ? 'كريستال عتاد ($crystal)'
            : 'Gear Crystal ($crystal)',
      );
    }

    if (pills.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151822),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: AppColors.goldPrimary.withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              color: const Color(0xFF282014),
              child: Text(
                isArabic ? 'مكافآت المتمردين والحقيبة' : 'Rebel Bag & XP Drops',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(10),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: pills
                    .map(
                      (String label) => Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hudPanelDark,
                          borderRadius: AppRadii.chipRadius,
                          border: Border.all(
                            color: AppColors.goldPrimary.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          label,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpoilsSectionCard extends StatelessWidget {
  const _SpoilsSectionCard({
    required this.loot,
    required this.isArabic,
  });

  final ResourceBundle loot;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151822),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              color: const Color(0xFF282014),
              child: Text(
                isArabic ? 'الغنائم' : 'Spoils',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(10),
              child: Wrap(
                spacing: 16,
                runSpacing: 8,
                children: GameResourceType.values.map((GameResourceType type) {
                  final int amt = loot.amountOf(type);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(type.icon, size: 15, color: type.accentColor),
                      const SizedBox(width: 5),
                      Text(
                        '${type.label(isArabic: isArabic)}: ${NumberFormatter.compact(amt)}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: amt > 0
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _CommanderComparisonRow = ({
  String label,
  String attText,
  String defText,
  int compare,
  bool numericAtt,
  bool numericDef,
  bool isNegativeAtt,
  bool isNegativeDef,
});

class _CommanderBuffsComparisonCard extends StatelessWidget {
  const _CommanderBuffsComparisonCard({
    required this.attackerName,
    required this.defenderName,
    required this.attBuffs,
    required this.defBuffs,
    required this.highlights,
    required this.isArabic,
  });

  final String attackerName;
  final String defenderName;
  final BattleBuffProfile attBuffs;
  final BattleBuffProfile defBuffs;
  final BattleCombatHighlights highlights;
  final bool isArabic;

  static String _formatSignedPct(int bps) {
    final double pct = bps / 100.0;
    final String mag = pct == pct.roundToDouble()
        ? pct.abs().toInt().toString()
        : pct.abs().toStringAsFixed(1);
    return bps < 0 ? '-$mag%' : '+$mag%';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool attackerFirst = highlights.firstStrikeSide != 'defender';

    _CommanderComparisonRow bpsRow(String label, int attBps, int defBps) {
      return (
        label: label,
        attText: _formatSignedPct(attBps),
        defText: _formatSignedPct(defBps),
        compare: attBps.compareTo(defBps),
        numericAtt: true,
        numericDef: true,
        isNegativeAtt: attBps < 0,
        isNegativeDef: defBps < 0,
      );
    }

    final int attSpeedDec = (highlights.avgAttackerSpeed * 10).round();
    final int defSpeedDec = (highlights.avgDefenderSpeed * 10).round();
    final int attDodgeDec = (highlights.attDodgePct * 10).round();
    final int defDodgeDec = (highlights.avgDodgePct * 10).round();

    final List<_CommanderComparisonRow> rows = <_CommanderComparisonRow>[
      (
        label: isArabic ? 'المبادأة' : 'Initiative',
        attText: attackerFirst
            ? (isArabic ? 'ضرب أولاً ⚡' : 'First ⚡')
            : (isArabic ? 'ثانياً' : 'Second'),
        defText: !attackerFirst
            ? (isArabic ? 'ضرب أولاً ⚡' : 'First ⚡')
            : (isArabic ? 'ثانياً' : 'Second'),
        compare: attackerFirst ? 1 : -1,
        numericAtt: false,
        numericDef: false,
        isNegativeAtt: false,
        isNegativeDef: false,
      ),
      (
        label: isArabic ? 'السرعة الفعلية في القتال' : 'Combat Speed',
        attText: highlights.avgAttackerSpeed.toStringAsFixed(1),
        defText: highlights.avgDefenderSpeed.toStringAsFixed(1),
        compare: attSpeedDec.compareTo(defSpeedDec),
        numericAtt: true,
        numericDef: true,
        isNegativeAtt: false,
        isNegativeDef: false,
      ),
      (
        label: isArabic ? 'التفادي الفعلي للضرر' : 'Effective Dodge',
        attText: '${highlights.attDodgePct.toStringAsFixed(1)}%',
        defText: '${highlights.avgDodgePct.toStringAsFixed(1)}%',
        compare: attDodgeDec.compareTo(defDodgeDec),
        numericAtt: true,
        numericDef: true,
        isNegativeAtt: false,
        isNegativeDef: false,
      ),
      bpsRow(
        isArabic ? 'قوة هجوم الجيوش' : 'All Troop Attack',
        attBuffs.allAttackBps,
        defBuffs.allAttackBps,
      ),
      bpsRow(
        isArabic ? 'قوة دفاع الجيوش' : 'All Troop Defense',
        attBuffs.allDefenseBps,
        defBuffs.allDefenseBps,
      ),
      bpsRow(
        isArabic ? 'حيوية الجيوش' : 'All Troop Vitality',
        attBuffs.allVitalityBps,
        defBuffs.allVitalityBps,
      ),
      bpsRow(
        isArabic ? 'سرعة المسير والضربة' : 'March & Strike Speed',
        attBuffs.allSpeedBps,
        defBuffs.allSpeedBps,
      ),
      bpsRow(
        isArabic ? 'بونص التفادي' : 'Evasion Bonus',
        attBuffs.allEvasionBps,
        defBuffs.allEvasionBps,
      ),
      bpsRow(
        isArabic ? 'هجوم المشاة' : 'Infantry Attack',
        attBuffs.infantryAttackBps,
        defBuffs.infantryAttackBps,
      ),
      bpsRow(
        isArabic ? 'دفاع المشاة' : 'Infantry Defense',
        attBuffs.infantryDefenseBps,
        defBuffs.infantryDefenseBps,
      ),
      bpsRow(
        isArabic ? 'حيوية المشاة' : 'Infantry Vitality',
        attBuffs.infantryVitalityBps,
        defBuffs.infantryVitalityBps,
      ),
      if (attBuffs.infantrySpeedBps != 0 || defBuffs.infantrySpeedBps != 0)
        bpsRow(
          isArabic ? 'سرعة المشاة' : 'Infantry Speed',
          attBuffs.infantrySpeedBps,
          defBuffs.infantrySpeedBps,
        ),
      if (attBuffs.infantryEvasionBps != 0 || defBuffs.infantryEvasionBps != 0)
        bpsRow(
          isArabic ? 'تفادي المشاة' : 'Infantry Evasion',
          attBuffs.infantryEvasionBps,
          defBuffs.infantryEvasionBps,
        ),
      bpsRow(
        isArabic ? 'هجوم القناصة' : 'Snipers Attack',
        attBuffs.snipersAttackBps,
        defBuffs.snipersAttackBps,
      ),
      bpsRow(
        isArabic ? 'دفاع القناصة' : 'Snipers Defense',
        attBuffs.snipersDefenseBps,
        defBuffs.snipersDefenseBps,
      ),
      bpsRow(
        isArabic ? 'حيوية القناصة' : 'Snipers Vitality',
        attBuffs.snipersVitalityBps,
        defBuffs.snipersVitalityBps,
      ),
      if (attBuffs.snipersSpeedBps != 0 || defBuffs.snipersSpeedBps != 0)
        bpsRow(
          isArabic ? 'سرعة القناصة' : 'Snipers Speed',
          attBuffs.snipersSpeedBps,
          defBuffs.snipersSpeedBps,
        ),
      if (attBuffs.snipersEvasionBps != 0 || defBuffs.snipersEvasionBps != 0)
        bpsRow(
          isArabic ? 'تفادي القناصة' : 'Snipers Evasion',
          attBuffs.snipersEvasionBps,
          defBuffs.snipersEvasionBps,
        ),
      bpsRow(
        isArabic ? 'هجوم آلات الحرب' : 'War Machines Attack',
        attBuffs.warMachinesAttackBps,
        defBuffs.warMachinesAttackBps,
      ),
      bpsRow(
        isArabic ? 'دفاع آلات الحرب' : 'War Machines Defense',
        attBuffs.warMachinesDefenseBps,
        defBuffs.warMachinesDefenseBps,
      ),
      bpsRow(
        isArabic ? 'حيوية آلات الحرب' : 'War Machines Vitality',
        attBuffs.warMachinesVitalityBps,
        defBuffs.warMachinesVitalityBps,
      ),
      if (attBuffs.warMachinesSpeedBps != 0 ||
          defBuffs.warMachinesSpeedBps != 0)
        bpsRow(
          isArabic ? 'سرعة آلات الحرب' : 'War Machines Speed',
          attBuffs.warMachinesSpeedBps,
          defBuffs.warMachinesSpeedBps,
        ),
      if (attBuffs.warMachinesEvasionBps != 0 ||
          defBuffs.warMachinesEvasionBps != 0)
        bpsRow(
          isArabic ? 'تفادي آلات الحرب' : 'War Machines Evasion',
          attBuffs.warMachinesEvasionBps,
          defBuffs.warMachinesEvasionBps,
        ),
      bpsRow(
        isArabic ? 'هجوم فرق الشحن' : 'Cargo Attack',
        attBuffs.cargoAttackBps,
        defBuffs.cargoAttackBps,
      ),
      bpsRow(
        isArabic ? 'دفاع فرق الشحن' : 'Cargo Defense',
        attBuffs.cargoDefenseBps,
        defBuffs.cargoDefenseBps,
      ),
      bpsRow(
        isArabic ? 'حيوية فرق الشحن' : 'Cargo Vitality',
        attBuffs.cargoVitalityBps,
        defBuffs.cargoVitalityBps,
      ),
      if (attBuffs.cargoSpeedBps != 0 || defBuffs.cargoSpeedBps != 0)
        bpsRow(
          isArabic ? 'سرعة فرق الشحن' : 'Cargo Speed',
          attBuffs.cargoSpeedBps,
          defBuffs.cargoSpeedBps,
        ),
      if (attBuffs.cargoEvasionBps != 0 || defBuffs.cargoEvasionBps != 0)
        bpsRow(
          isArabic ? 'تفادي فرق الشحن' : 'Cargo Evasion',
          attBuffs.cargoEvasionBps,
          defBuffs.cargoEvasionBps,
        ),
      if (attBuffs.siegeAttackBps != 0 || defBuffs.siegeAttackBps != 0)
        bpsRow(
          isArabic ? 'هجوم الحصار (الشحن)' : 'Siege Attack (Cargo)',
          attBuffs.siegeAttackBps,
          defBuffs.siegeAttackBps,
        ),
    ];

    Widget buildCommanderHeader({
      required String name,
      required Color color,
      required bool hasFirstStrike,
    }) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (hasFirstStrike) ...<Widget>[
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 6,
                vertical: 1.5,
              ),
              decoration: BoxDecoration(
                color: AppColors.goldBright.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.goldBright.withValues(alpha: 0.55),
                  width: 0.8,
                ),
              ),
              child: Text(
                isArabic ? 'بدأ أولاً ⚡' : 'First ⚡',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                  fontSize: 9.5,
                ),
              ),
            ),
          ],
        ],
      );
    }

    Widget buildCellText({
      required String value,
      required bool isWinner,
      required bool isNegative,
      required bool forceLtr,
    }) {
      final Color textColor = isWinner
          ? AppColors.statusSuccess
          : (isNegative ? AppColors.statusDanger : AppColors.textPrimary);
      final Widget labelWidget = Text(
        value,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.tabular(
          textTheme.labelSmall!.copyWith(
            color: textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      if (!forceLtr) {
        return labelWidget;
      }
      return Directionality(
        textDirection: TextDirection.ltr,
        child: labelWidget,
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151822),
          borderRadius: AppRadii.cardRadius,
          border: Border.all(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              color: const Color(0xFF282014),
              child: Text(
                isArabic ? 'مقارنة القادة' : 'Commander Comparison',
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.goldBright,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: buildCommanderHeader(
                      name: attackerName,
                      color: AppColors.goldBright,
                      hasFirstStrike: attackerFirst,
                    ),
                  ),
                  const Expanded(flex: 2, child: SizedBox.shrink()),
                  Expanded(
                    child: buildCommanderHeader(
                      name: defenderName,
                      color: AppColors.neonTechAccent,
                      hasFirstStrike: !attackerFirst,
                    ),
                  ),
                ],
              ),
            ),
            for (int i = 0; i < rows.length; i++)
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                color: i.isEven
                    ? const Color(0xFF1A1E2A)
                    : const Color(0xFF131620),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: buildCellText(
                        value: rows[i].attText,
                        isWinner: rows[i].compare > 0,
                        isNegative: rows[i].isNegativeAtt,
                        forceLtr: rows[i].numericAtt,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        rows[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: const Color(0xFFE7DEC9),
                        ),
                      ),
                    ),
                    Expanded(
                      child: buildCellText(
                        value: rows[i].defText,
                        isWinner: rows[i].compare < 0,
                        isNegative: rows[i].isNegativeDef,
                        forceLtr: rows[i].numericDef,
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
}

class _ReconOrGatherDetailBody extends StatelessWidget {
  const _ReconOrGatherDetailBody({
    required this.report,
    required this.details,
    required this.isArabic,
  });

  final BattleReport report;
  final BattleReportDetails details;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final bool isSpy = report.reportType == 'spy';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: AppSpacing.pagePadding,
      children: <Widget>[
        Container(
          padding: AppSpacing.cardPadding,
          decoration: BoxDecoration(
            color: AppColors.hudPanelDark,
            borderRadius: AppRadii.cardLargeRadius,
            border: Border.all(
              color: isSpy ? AppColors.statusInfo : AppColors.statusSuccess,
              width: 1.4,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    isSpy ? LucideIcons.eye : LucideIcons.pickaxe,
                    color:
                        isSpy ? AppColors.statusInfo : AppColors.statusSuccess,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      report.title,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${details.kingdomCode}:${report.target.formatted} · ${report.defenderName}',
                style: AppTypography.coordinates.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (isSpy) ...<Widget>[
          _ReconRow(
            label: isArabic ? 'كاش مكشوف' : 'Exposed Cash',
            value: NumberFormatter.full(report.unvaultedCashIntel ?? 0),
            color: GameResourceType.cash.accentColor,
            textTheme: textTheme,
          ),
          _ReconRow(
            label: isArabic ? 'غذاء مكشوف' : 'Exposed Food',
            value: NumberFormatter.full(report.exposedFoodIntel ?? 0),
            color: GameResourceType.food.accentColor,
            textTheme: textTheme,
          ),
          _ReconRow(
            label: isArabic ? 'حديد مكشوف' : 'Exposed Iron',
            value: NumberFormatter.full(report.exposedIronIntel ?? 0),
            color: GameResourceType.iron.accentColor,
            textTheme: textTheme,
          ),
          _ReconRow(
            label: isArabic ? 'بترول مكشوف' : 'Exposed Oil',
            value: NumberFormatter.full(report.exposedOilIntel ?? 0),
            color: GameResourceType.oil.accentColor,
            textTheme: textTheme,
          ),
          _ReconRow(
            label: isArabic ? 'الرصيد المحمي بالخزنة' : 'Vault Cash',
            value: NumberFormatter.full(report.vaultCashIntel ?? 0),
            color: AppColors.goldBright,
            textTheme: textTheme,
          ),
          _ReconRow(
            label: isArabic ? 'مستوى السور الأمني' : 'Security Wall Level',
            value: 'Lv.${report.wallLevelIntel ?? 1}',
            color: AppColors.neonTechAccent,
            textTheme: textTheme,
          ),
        ] else
          _SpoilsSectionCard(loot: report.lootBundle, isArabic: isArabic),
      ],
    );
  }
}

class _ReconRow extends StatelessWidget {
  const _ReconRow({
    required this.label,
    required this.value,
    required this.color,
    required this.textTheme,
  });

  final String label;
  final String value;
  final Color color;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 8),
      padding: AppSpacing.compactPadding,
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.borderGoldDark.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: textTheme.bodyMedium),
          ),
          Text(
            value,
            style: AppTypography.tabular(
              textTheme.titleSmall!.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

String _battleSubtitle(BattleReport report, bool isArabic) {
  final bool won = report.outcome == 'victory';
  if (report.reportType == 'defense') {
    if (isArabic) {
      return won ? 'دفاع ناجح عن المدينة' : 'اختراق دفاعات المدينة';
    }
    return won ? 'Successful City Defense' : 'City Defense Breached';
  }
  if (report.reportType == 'rally') {
    if (isArabic) {
      return won ? 'انتصار الحشد المشترك' : 'فشل الحشد المشترك';
    }
    return won ? 'Alliance Rally Victory' : 'Alliance Rally Defeat';
  }
  if (isArabic) {
    return won ? 'الفوز بالهجوم على المدينة' : 'هزيمة الهجوم على المدينة';
  }
  return won ? 'City Attack Victory' : 'City Attack Defeat';
}


/// Option A Tactical Combat Dossier side-by-side troop survival/casualty bars.
class _TacticalTroopLossBarsCard extends StatelessWidget {
  const _TacticalTroopLossBarsCard({
    required this.attackerName,
    required this.defenderName,
    required this.attacker,
    required this.defender,
    required this.isArabic,
  });

  final String attackerName;
  final String defenderName;
  final BattleSideTotals attacker;
  final BattleSideTotals defender;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
      child: Container(
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF131D2E), Color(0xFF0B111C)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.neonTechAccent.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              isArabic ? 'ملخص خسائر القوات' : 'Attack & Defense Summary',
              textAlign: TextAlign.center,
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.goldBright,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _SideCasualtyBarsColumn(
                    title: attackerName,
                    totals: attacker,
                    accent: AppColors.statusDanger,
                    isArabic: isArabic,
                  ),
                ),
                Container(
                  width: 1,
                  height: 106,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: Colors.white12,
                ),
                Expanded(
                  child: _SideCasualtyBarsColumn(
                    title: defenderName,
                    totals: defender,
                    accent: AppColors.neonTechAccent,
                    isArabic: isArabic,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SideCasualtyBarsColumn extends StatelessWidget {
  const _SideCasualtyBarsColumn({
    required this.title,
    required this.totals,
    required this.accent,
    required this.isArabic,
  });

  final String title;
  final BattleSideTotals totals;
  final Color accent;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int total =
        (totals.survived + totals.wounded + totals.dead).clamp(1, 1 << 30);

    Widget buildBar(String label, int value, Color color) {
      final double ratio = (value / total).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  NumberFormatter.full(value),
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 5,
                color: Colors.white.withValues(alpha: 0.08),
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: value > 0 ? ratio.clamp(0.06, 1.0) : 0.0,
                  child: Container(color: color),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium?.copyWith(
            color: accent,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        buildBar(
          isArabic ? 'الناجون' : 'Survived',
          totals.survived,
          AppColors.statusSuccess,
        ),
        buildBar(
          isArabic ? 'الجرحى' : 'Wounded',
          totals.wounded,
          AppColors.goldBright,
        ),
        buildBar(
          isArabic ? 'القتلى' : 'Killed',
          totals.dead,
          AppColors.statusDanger,
        ),
      ],
    );
  }
}
