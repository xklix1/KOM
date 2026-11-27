import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/sovereign_projects.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SovereignProjectsTab extends StatelessWidget {
  const SovereignProjectsTab({
    required this.state,
    required this.alliance,
    required this.userId,
    required this.playerHqLevel,
    required this.playerCash,
    required this.playerDarkMatter,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onContribute,
    required this.onClaim,
    super.key,
  });

  final AllianceState state;
  final AllianceInfo alliance;
  final String userId;
  final int playerHqLevel;
  final int playerCash;
  final int playerDarkMatter;
  final DateTime serverNowUtc;
  final bool isArabic;
  final Future<void> Function(
    String projectKey,
    int cashAmount,
    int darkMatterAmount,
  ) onContribute;
  final Future<void> Function(String projectKey) onClaim;

  @override
  Widget build(BuildContext context) {
    final List<SovereignProjectConfig> sortedConfigs =
        List<SovereignProjectConfig>.from(state.projectConfigs)
          ..sort(
            (SovereignProjectConfig a, SovereignProjectConfig b) =>
                a.sortOrder.compareTo(b.sortOrder),
          );

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sortedConfigs.length,
      separatorBuilder: (BuildContext _, int _) =>
          const SizedBox(height: AppSpacing.md),
      itemBuilder: (BuildContext context, int index) {
        final SovereignProjectConfig config = sortedConfigs[index];
        final AllianceSovereignProject? project =
            state.projects[config.projectKey];
        final List<SovereignProjectContribution> contribs =
            state.contributions[config.projectKey] ??
                const <SovereignProjectContribution>[];

        final SovereignDividendQuote quote =
            SovereignProjectCalculator.evaluate(
          config: config,
          project: project,
          projectContributions: contribs,
          userId: userId,
          allianceMemberCount: alliance.memberCount,
          playerHqLevel: playerHqLevel,
          serverNowUtc: serverNowUtc,
          globalConfig: state.globalConfig,
        );

        SovereignProjectContribution? myContrib;
        for (final SovereignProjectContribution c in contribs) {
          if (c.userId == userId) {
            myContrib = c;
            break;
          }
        }

        return _SovereignProjectCard(
          config: config,
          project: project,
          quote: quote,
          myContribution: myContrib,
          allianceMemberCount: alliance.memberCount,
          playerHqLevel: playerHqLevel,
          playerCash: playerCash,
          playerDarkMatter: playerDarkMatter,
          isSubmitting: state.isSubmitting &&
              state.submittingProjectKey == config.projectKey,
          anyBusy: state.isSubmitting,
          isArabic: isArabic,
          onContribute: onContribute,
          onClaim: onClaim,
        );
      },
    );
  }
}

class _SovereignProjectCard extends StatelessWidget {
  const _SovereignProjectCard({
    required this.config,
    required this.project,
    required this.quote,
    required this.myContribution,
    required this.allianceMemberCount,
    required this.playerHqLevel,
    required this.playerCash,
    required this.playerDarkMatter,
    required this.isSubmitting,
    required this.anyBusy,
    required this.isArabic,
    required this.onContribute,
    required this.onClaim,
  });

  final SovereignProjectConfig config;
  final AllianceSovereignProject? project;
  final SovereignDividendQuote quote;
  final SovereignProjectContribution? myContribution;
  final int allianceMemberCount;
  final int playerHqLevel;
  final int playerCash;
  final int playerDarkMatter;
  final bool isSubmitting;
  final bool anyBusy;
  final bool isArabic;
  final Future<void> Function(
    String projectKey,
    int cashAmount,
    int darkMatterAmount,
  ) onContribute;
  final Future<void> Function(String projectKey) onClaim;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isActive = project?.isActive ?? false;
    final bool unlocked =
        quote.meetsMemberRequirement && quote.meetsHqRequirement;

    final Color accentColor = isActive
        ? AppColors.statusSuccess
        : (unlocked ? AppColors.goldBright : AppColors.textSecondary);

    final int fundedCash = project?.fundedCash ?? 0;
    final int fundedDm = project?.fundedDarkMatter ?? 0;

    return KomPanelCard(
      key: Key('sovereign_card_${config.projectKey}'),
      borderColor: accentColor.withValues(alpha: 0.72),
      startAccentColor: accentColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: AppRadii.cardRadius,
                  border:
                      Border.all(color: accentColor.withValues(alpha: 0.65)),
                ),
                child: Icon(
                  _iconForProject(config.projectKey),
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic ? config.nameAr : config.nameEn,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isArabic ? config.subtitleAr : config.subtitleEn,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _StatusTag(
                label: isActive
                    ? (isArabic ? 'نشط' : 'Active')
                    : (!unlocked
                        ? (isArabic ? 'مقفل' : 'Locked')
                        : (isArabic ? 'قيد التمويل' : 'Funding')),
                color: accentColor,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              _RequirementPill(
                icon: LucideIcons.users,
                label: isArabic
                    ? 'الأعضاء: $allianceMemberCount / ${config.minMembers}'
                    : 'Members: $allianceMemberCount / ${config.minMembers}',
                satisfied: quote.meetsMemberRequirement,
              ),
              _RequirementPill(
                icon: LucideIcons.building2,
                label: isArabic
                    ? 'الشركة الأم: Lv.$playerHqLevel / ${config.minHqLevel}'
                    : 'Parent HQ: Lv.$playerHqLevel / ${config.minHqLevel}',
                satisfied: quote.meetsHqRequirement,
              ),
              if (quote.shareRatio > 0)
                _RequirementPill(
                  icon: LucideIcons.pieChart,
                  label: isArabic
                      ? 'حصتك: ${quote.sharePercent.toStringAsFixed(1)}%'
                      : 'Your Share: ${quote.sharePercent.toStringAsFixed(1)}%',
                  satisfied: true,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isArabic
                      ? 'تمويل الكاش: ${NumberFormatter.compact(fundedCash)} / ${NumberFormatter.compact(config.targetCash)}'
                      : 'Cash Funding: ${NumberFormatter.compact(fundedCash)} / ${NumberFormatter.compact(config.targetCash)}',
                  style: AppTypography.tabular(
                    textTheme.labelMedium!.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                ),
              ),
              Text(
                '${(quote.fundingProgress * 100).round()}%',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: AppRadii.pillRadius,
            child: LinearProgressIndicator(
              value: config.targetCash <= 0
                  ? 1.0
                  : (fundedCash / config.targetCash).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.bgNightSky,
              color: isActive ? AppColors.statusSuccess : AppColors.goldBright,
            ),
          ),
          if (config.targetDarkMatter > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'المادة المظلمة: ${NumberFormatter.full(fundedDm)} / ${NumberFormatter.full(config.targetDarkMatter)}'
                  : 'Dark Matter: ${NumberFormatter.full(fundedDm)} / ${NumberFormatter.full(config.targetDarkMatter)}',
              style: AppTypography.tabular(
                textTheme.labelMedium!.copyWith(
                  color: AppColors.neonTechAccent,
                ),
              ),
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: AppRadii.pillRadius,
              child: LinearProgressIndicator(
                value: (fundedDm / config.targetDarkMatter).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.bgNightSky,
                color: AppColors.neonTechAccent,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: AppSpacing.compactPadding,
            decoration: BoxDecoration(
              color: AppColors.bgNightSky.withValues(alpha: 0.72),
              borderRadius: AppRadii.chipRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.65),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isArabic
                      ? 'العائد الإجمالي للتحالف: ${NumberFormatter.compact(config.cashYieldPerHour)} كاش/س | ${config.bullionYieldPerDay} سبيكة/يوم'
                      : 'Alliance Yield: ${NumberFormatter.compact(config.cashYieldPerHour)} Cash/h | ${config.bullionYieldPerDay} Bullion/d',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                if (isActive && quote.shareRatio > 0) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    key: Key('sovereign_accrued_${config.projectKey}'),
                    isArabic
                        ? 'أرباحك المتراكمة: ${NumberFormatter.full(quote.accruedCash)} كاش | ${quote.accruedBullion} سبيكة (الحد ${quote.capHours} س)'
                        : 'Accrued Dividends: ${NumberFormatter.full(quote.accruedCash)} Cash | ${quote.accruedBullion} Bullion (Cap ${quote.capHours}h)',
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.statusSuccess,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ] else if (myContribution != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    isArabic
                        ? 'إجمالي مساهمتك: ${NumberFormatter.compact(myContribution!.contributedCash)} كاش'
                        : 'Your Contribution: ${NumberFormatter.compact(myContribution!.contributedCash)} Cash',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (!isActive)
            KomPrimaryButton(
              key: Key('sovereign_contribute_${config.projectKey}'),
              label: isSubmitting
                  ? (isArabic ? 'جارٍ المساهمة...' : 'Contributing...')
                  : (!quote.meetsMemberRequirement
                      ? (isArabic
                          ? 'يتطلب ${config.minMembers} أعضاء على الأقل'
                          : 'Requires ${config.minMembers}+ Members')
                      : (!quote.meetsHqRequirement
                          ? (isArabic
                              ? 'يتطلب الشركة الأم Lv.${config.minHqLevel}'
                              : 'Requires HQ Lv.${config.minHqLevel}')
                          : (isArabic ? 'تمويل المشروع' : 'Fund Project'))),
              icon: unlocked ? LucideIcons.landmark : LucideIcons.lock,
              isExpanded: true,
              onPressed: (!unlocked || anyBusy)
                  ? null
                  : () => _showContributeDialog(context),
            )
          else
            KomPrimaryButton(
              key: Key('sovereign_claim_${config.projectKey}'),
              label: isSubmitting
                  ? (isArabic ? 'جارٍ التحصيل...' : 'Claiming...')
                  : (quote.canClaim
                      ? (isArabic
                          ? 'تحصيل الأرباح السيادية'
                          : 'Claim Dividends')
                      : (quote.shareRatio <= 0
                          ? (isArabic
                              ? 'متاح للمساهمين فقط'
                              : 'Contributors Only')
                          : (isArabic
                              ? 'لا توجد أرباح جاهزة بعد'
                              : 'Accruing Dividends...'))),
              icon: LucideIcons.coins,
              isExpanded: true,
              onPressed: (!quote.canClaim || anyBusy)
                  ? null
                  : () => onClaim(config.projectKey),
            ),
        ],
      ),
    );
  }

  Future<void> _showContributeDialog(BuildContext context) async {
    final TextEditingController cashCtrl = TextEditingController(
      text: quote.remainingCashNeeded > 0
          ? quote.remainingCashNeeded.clamp(1, playerCash > 0 ? playerCash : 1).toString()
          : '0',
    );
    final TextEditingController dmCtrl = TextEditingController(
      text: quote.remainingDarkMatterNeeded > 0
          ? quote.remainingDarkMatterNeeded
              .clamp(0, playerDarkMatter)
              .toString()
          : '0',
    );

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          title: Text(
            isArabic ? config.nameAr : config.nameEn,
            style: Theme.of(dialogContext).textTheme.titleMedium,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'المتبقي للإطلاق: ${NumberFormatter.compact(quote.remainingCashNeeded)} كاش${config.targetDarkMatter > 0 ? ' | ${quote.remainingDarkMatterNeeded} مادة مظلمة' : ''}'
                    : 'Remaining Target: ${NumberFormatter.compact(quote.remainingCashNeeded)} Cash${config.targetDarkMatter > 0 ? ' | ${quote.remainingDarkMatterNeeded} DM' : ''}',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (quote.remainingCashNeeded > 0)
                TextField(
                  key: Key('sovereign_cash_input_${config.projectKey}'),
                  controller: cashCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: isArabic ? 'مبلغ الكاش' : 'Cash Amount',
                    helperText: isArabic
                        ? 'رصيدك: ${NumberFormatter.full(playerCash)}'
                        : 'Balance: ${NumberFormatter.full(playerCash)}',
                  ),
                ),
              if (quote.remainingDarkMatterNeeded > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: Key('sovereign_dm_input_${config.projectKey}'),
                  controller: dmCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText:
                        isArabic ? 'المادة المظلمة' : 'Dark Matter Amount',
                    helperText: isArabic
                        ? 'رصيدك: ${NumberFormatter.full(playerDarkMatter)}'
                        : 'Balance: ${NumberFormatter.full(playerDarkMatter)}',
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            KomPrimaryButton(
              key: Key('sovereign_confirm_contribute_${config.projectKey}'),
              label: isArabic ? 'تأكيد التمويل' : 'Confirm Funding',
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      final int cash = int.tryParse(cashCtrl.text.trim()) ?? 0;
      final int dm = int.tryParse(dmCtrl.text.trim()) ?? 0;
      if (cash > 0 || dm > 0) {
        await onContribute(config.projectKey, cash, dm);
      }
    }
    cashCtrl.dispose();
    dmCtrl.dispose();
  }

  static IconData _iconForProject(String projectKey) {
    switch (projectKey) {
      case 'gigafactory':
        return LucideIcons.cpu;
      case 'zohr_field':
        return LucideIcons.flame;
      case 'asteroid_mining':
        return LucideIcons.orbit;
      case 'submarine_cables':
        return LucideIcons.globe;
      case 'medical_city':
        return LucideIcons.heartPulse;
      default:
        return LucideIcons.crown;
    }
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _RequirementPill extends StatelessWidget {
  const _RequirementPill({
    required this.icon,
    required this.label,
    required this.satisfied,
  });

  final IconData icon;
  final String label;
  final bool satisfied;

  @override
  Widget build(BuildContext context) {
    final Color color =
        satisfied ? AppColors.statusSuccess : AppColors.statusWarning;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
