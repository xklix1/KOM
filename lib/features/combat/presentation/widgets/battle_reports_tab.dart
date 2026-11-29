import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/battle_report_detail_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BattleReportsTab extends StatefulWidget {
  const BattleReportsTab({
    required this.reports,
    required this.isArabic,
    required this.onMarkRead,
    this.onToggleFavorite,
    this.onShareToChat,
    this.onDeleteReport,
    this.onBulkDeleteReports,
    this.isMutating = false,
    super.key,
  });

  final List<BattleReport> reports;
  final bool isArabic;
  final ValueChanged<String> onMarkRead;
  final Future<bool?> Function(String reportId)? onToggleFavorite;
  final Future<bool> Function(String reportId, String channel)? onShareToChat;
  final Future<bool> Function(String reportId)? onDeleteReport;
  final Future<int?> Function(String filter)? onBulkDeleteReports;
  final bool isMutating;

  @override
  State<BattleReportsTab> createState() => _BattleReportsTabState();
}

class _BattleReportsTabState extends State<BattleReportsTab> {
  String _selectedFilter = 'all';

  List<BattleReport> _filteredReports() {
    switch (_selectedFilter) {
      case 'battles':
        return widget.reports
            .where((BattleReport r) => r.isBattleReport)
            .toList();
      case 'recon':
        return widget.reports
            .where(
              (BattleReport r) =>
                  r.reportType == 'spy' || r.reportType == 'gather',
            )
            .toList();
      case 'favorites':
        return widget.reports
            .where((BattleReport r) => r.isFavorite)
            .toList();
      case 'all':
      default:
        return widget.reports;
    }
  }

  List<BattleReport> _deletableReports(List<BattleReport> visible) {
    if (_selectedFilter == 'favorites') {
      return visible;
    }
    return visible.where((BattleReport r) => !r.isFavorite).toList();
  }

  String _filterLabel(String filterId, bool isArabic) {
    switch (filterId) {
      case 'battles':
        return isArabic ? 'المعارك' : 'Battles';
      case 'recon':
        return isArabic ? 'استطلاع وجمع' : 'Recon & Gather';
      case 'favorites':
        return isArabic ? 'المفضلة' : 'Favorites';
      case 'all':
      default:
        return isArabic ? 'الكل' : 'All';
    }
  }

  Future<void> _confirmBulkDelete(
    BuildContext context,
    List<BattleReport> visible,
  ) async {
    final Future<int?> Function(String filter)? callback =
        widget.onBulkDeleteReports;
    if (callback == null) {
      return;
    }
    final bool isArabic = widget.isArabic;
    final List<BattleReport> deletable = _deletableReports(visible);
    if (deletable.isEmpty) {
      return;
    }
    final int favProtectedCount = visible.length - deletable.length;
    final String filterName = _filterLabel(_selectedFilter, isArabic);

    final String message;
    if (_selectedFilter == 'favorites') {
      message = isArabic
          ? 'سيتم حذف جميع التقارير في تبويب «$filterName» (${deletable.length} تقرير). هل أنت متأكد؟'
          : 'All ${deletable.length} reports in "$filterName" will be deleted. Continue?';
    } else if (favProtectedCount > 0) {
      message = isArabic
          ? 'سيتم حذف ${deletable.length} تقرير من تبويب «$filterName»، مع الاحتفاظ بـ $favProtectedCount تقرير في المفضلة.'
          : 'Delete ${deletable.length} reports from "$filterName"? ($favProtectedCount favorited reports will be kept safe.)';
    } else {
      message = isArabic
          ? 'سيتم حذف جميع التقارير في تبويب «$filterName» (${deletable.length} تقرير). هل تريد المتابعة؟'
          : 'Delete all ${deletable.length} reports in "$filterName"?';
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('reports_bulk_delete_dialog'),
          title: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.trash2,
                color: AppColors.statusDanger,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'حذف التقارير' : 'Delete Reports',
                ),
              ),
            ],
          ),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              key: const Key('reports_bulk_delete_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            KomDangerButton(
              key: const Key('reports_bulk_delete_confirm'),
              label: isArabic
                  ? 'حذف (${deletable.length})'
                  : 'Delete (${deletable.length})',
              icon: LucideIcons.trash2,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      unawaited(callback(_selectedFilter));
    }
  }

  void _openDetail(BuildContext context, BattleReport report) {
    if (!report.isRead) {
      widget.onMarkRead(report.id);
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => BattleReportDetailScreen(
          report: report,
          onToggleFavorite: widget.onToggleFavorite,
          onShareToChat: widget.onShareToChat,
          onDeleteReport: widget.onDeleteReport,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<BattleReport> visible = _filteredReports();
    final List<BattleReport> deletable = _deletableReports(visible);

    final List<({String id, String label})> filters =
        <({String id, String label})>[
      (id: 'all', label: _filterLabel('all', isArabic)),
      (id: 'battles', label: _filterLabel('battles', isArabic)),
      (id: 'recon', label: _filterLabel('recon', isArabic)),
      (id: 'favorites', label: _filterLabel('favorites', isArabic)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (int i = 0; i < filters.length; i++)
                  InkWell(
                    key: Key('reports_filter_${filters[i].id}'),
                    borderRadius: AppRadii.pillRadius,
                    onTap: () => setState(() => _selectedFilter = filters[i].id),
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedFilter == filters[i].id
                            ? AppColors.goldBright
                            : AppColors.hudPanelDark,
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: _selectedFilter == filters[i].id
                              ? AppColors.goldBright
                              : AppColors.borderGoldDark,
                        ),
                      ),
                      child: Text(
                        filters[i].label,
                        style: textTheme.labelSmall?.copyWith(
                          color: _selectedFilter == filters[i].id
                              ? AppColors.bgNightSky
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (widget.onBulkDeleteReports != null)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('reports_bulk_delete_button'),
                  borderRadius: AppRadii.pillRadius,
                  onTap: widget.isMutating || deletable.isEmpty
                      ? null
                      : () => unawaited(_confirmBulkDelete(context, visible)),
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: deletable.isEmpty || widget.isMutating
                          ? AppColors.hudPanelDark.withValues(alpha: 0.5)
                          : AppColors.statusDanger.withValues(alpha: 0.16),
                      borderRadius: AppRadii.pillRadius,
                      border: Border.all(
                        color: deletable.isEmpty || widget.isMutating
                            ? AppColors.borderGoldDark.withValues(alpha: 0.35)
                            : AppColors.statusDanger.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: deletable.isEmpty || widget.isMutating
                              ? AppColors.textSecondary.withValues(alpha: 0.5)
                              : AppColors.statusDanger,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isArabic
                              ? 'حذف الكل${deletable.isNotEmpty ? ' (${deletable.length})' : ''}'
                              : 'Delete All${deletable.isNotEmpty ? ' (${deletable.length})' : ''}',
                          style: textTheme.labelSmall?.copyWith(
                            color: deletable.isEmpty || widget.isMutating
                                ? AppColors.textSecondary.withValues(alpha: 0.5)
                                : AppColors.statusDanger,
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
        const SizedBox(height: AppSpacing.xs),
        if (visible.isEmpty)
          KomPanelCard(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpacing.lg,
              ),
              child: Column(
                children: <Widget>[
                  const Icon(
                    LucideIcons.mail,
                    size: 28,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    isArabic
                        ? 'لا توجد تقارير في هذا التصنيف حالياً.'
                        : 'No reports in this category yet.',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          )
        else
          for (final BattleReport report in visible)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
              child: InkWell(
                key: Key('report_card_${report.id}'),
                borderRadius: AppRadii.cardLargeRadius,
                onTap: () => _openDetail(context, report),
                child: KomPanelCard(
                  elevated: !report.isRead,
                  startAccentColor: _outcomeColor(report.outcome),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _outcomeColor(report.outcome)
                                  .withValues(alpha: 0.16),
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: _outcomeColor(report.outcome)
                                    .withValues(alpha: 0.7),
                              ),
                            ),
                            child: Text(
                              _outcomeLabel(report.outcome, isArabic),
                              style: textTheme.labelSmall?.copyWith(
                                color: _outcomeColor(report.outcome),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              report.title,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (report.isFavorite) ...<Widget>[
                            const Icon(
                              LucideIcons.star,
                              size: 15,
                              color: AppColors.goldBright,
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (!report.isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.neonTechAccent,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${report.attackerName} -> ${report.defenderName} ${report.target.formatted}',
                        style: AppTypography.tabular(textTheme.bodySmall!),
                      ),
                      if (report.reportType == 'spy' &&
                          report.antiSpyBlocked) ...<Widget>[
                        const SizedBox(height: 4),
                        Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.shieldAlert,
                              size: 14,
                              color: AppColors.statusWarning,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isArabic
                                    ? 'تم صد الاستطلاع — المدينة محمية بمضاد تجسس نشط.'
                                    : 'Recon blocked — target city has Anti-Spy active.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.statusWarning,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (report.reportType == 'spy' &&
                          report.unvaultedCashIntel != null) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          isArabic
                              ? 'المكشوف: ${NumberFormatter.compact(report.unvaultedCashIntel!)} كاش | ${NumberFormatter.compact(report.exposedFoodIntel ?? 0)} غذاء | ${NumberFormatter.compact(report.exposedIronIntel ?? 0)} حديد | ${NumberFormatter.compact(report.exposedOilIntel ?? 0)} بترول | الخزنة: ${NumberFormatter.compact(report.vaultCashIntel ?? 0)} | سور Lv.${report.wallLevelIntel ?? 1}'
                              : 'Exposed: ${NumberFormatter.compact(report.unvaultedCashIntel!)} Cash | ${NumberFormatter.compact(report.exposedFoodIntel ?? 0)} Food | ${NumberFormatter.compact(report.exposedIronIntel ?? 0)} Iron | ${NumberFormatter.compact(report.exposedOilIntel ?? 0)} Oil | Vault: ${NumberFormatter.compact(report.vaultCashIntel ?? 0)} | Wall Lv.${report.wallLevelIntel ?? 1}',
                          style: AppTypography.tabular(
                            textTheme.bodySmall!.copyWith(
                              color: AppColors.neonTechAccent,
                            ),
                          ),
                        ),
                        if (report.spyTroops.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            isArabic
                                ? 'القوات الحامية (${NumberFormatter.full(report.spyTotalTroops)} | قوة ${NumberFormatter.compact(report.spyTotalPower)}): ${report.spyTroops.map((SpyTroopIntelEntry e) => '${e.unitType.label(isArabic: true)} T${e.tier} (${NumberFormatter.compact(e.count)})').join(' · ')}'
                                : 'Garrison (${NumberFormatter.full(report.spyTotalTroops)} | Power ${NumberFormatter.compact(report.spyTotalPower)}): ${report.spyTroops.map((SpyTroopIntelEntry e) => '${e.unitType.label(isArabic: false)} T${e.tier} (${NumberFormatter.compact(e.count)})').join(' · ')}',
                            style: AppTypography.tabular(
                              textTheme.bodySmall!.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ] else ...<Widget>[
                        const SizedBox(height: 4),
                        Builder(
                          builder: (BuildContext context) {
                            final List<({GameResourceType type, int amount})>
                                lootItems = report.lootBundle.nonZeroEntries;
                            final String lootText = lootItems.isEmpty
                                ? '${NumberFormatter.full(report.lootCash)} ${isArabic ? 'كاش' : 'Cash'}'
                                : lootItems
                                    .map(
                                      (({GameResourceType type, int amount}) e) =>
                                          '${NumberFormatter.compact(e.amount)} ${e.type.label(isArabic: isArabic)}',
                                    )
                                    .join(' + ');
                            return Text(
                              isArabic
                                  ? 'الغنائم: $lootText | خسائر المهاجم: ${report.attackerLosses} | المدافع: ${report.defenderLosses} | فخاخ: ${report.trapsTriggered}'
                                  : 'Loot: $lootText | Attacker Loss: ${report.attackerLosses} | Defender: ${report.defenderLosses} | Traps: ${report.trapsTriggered}',
                              style: AppTypography.tabular(textTheme.bodySmall!),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  static Color _outcomeColor(String outcome) {
    switch (outcome) {
      case 'victory':
      case 'gathered':
        return AppColors.statusSuccess;
      case 'intel':
        return AppColors.statusInfo;
      case 'defeat':
      default:
        return AppColors.statusDanger;
    }
  }

  static String _outcomeLabel(String outcome, bool isArabic) {
    switch (outcome) {
      case 'victory':
        return isArabic ? 'انتصار' : 'Victory';
      case 'defeat':
        return isArabic ? 'هزيمة' : 'Defeat';
      case 'intel':
        return isArabic ? 'استطلاع' : 'Intel';
      case 'gathered':
        return isArabic ? 'استخراج' : 'Gathered';
      default:
        return outcome;
    }
  }
}
