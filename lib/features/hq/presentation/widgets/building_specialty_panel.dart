import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/hq/application/building_specialty_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/building_specialty.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BuildingSpecialtyPanel extends ConsumerStatefulWidget {
  const BuildingSpecialtyPanel({
    required this.building,
    required this.serverNowUtc,
    required this.isArabic,
    super.key,
  });

  final PlayerBuilding building;
  final DateTime serverNowUtc;
  final bool isArabic;

  @override
  ConsumerState<BuildingSpecialtyPanel> createState() =>
      _BuildingSpecialtyPanelState();
}

class _BuildingSpecialtyPanelState
    extends ConsumerState<BuildingSpecialtyPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final BuildingSpecialtyState s =
          ref.read(buildingSpecialtyControllerProvider);
      if (s.specialty == null && !s.isLoading) {
        ref
            .read(buildingSpecialtyControllerProvider.notifier)
            .syncIfNeeded(userId: widget.building.userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final BuildingSpecialtyState state =
        ref.watch(buildingSpecialtyControllerProvider);
    final BuildingSpecialtyController controller =
        ref.read(buildingSpecialtyControllerProvider.notifier);
    final HqState hqState = ref.watch(hqControllerProvider);
    final String key = widget.building.buildingKey;
    final BuildingInteriorTheme? theme = BuildingSpecialtyCatalog.themeFor(key);
    final Color accent = theme?.accentColor ?? AppColors.goldPrimary;
    final PlayerBuildingSpecialties spec =
        state.specialty ?? PlayerBuildingSpecialties.empty(widget.building.userId);
    final bool isArabic = widget.isArabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.statusMessage != null) ...<Widget>[
          _banner(
            context,
            text: state.statusMessage!,
            color: AppColors.statusSuccess,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (state.errorMessage != null) ...<Widget>[
          _banner(
            context,
            text: state.errorMessage!,
            color: AppColors.statusDanger,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (key == 'parent_hq')
          _buildParentHqPanel(context, state, controller, spec, accent)
        else if (key == 'research_center')
          _buildResearchCenterPanel(context, state, controller, hqState)
        else if (key == 'storage')
          _buildStorageVaultPanel(context, state, controller, spec, hqState)
        else if (key == 'corporate_bank')
          _buildCorporateBankPanel(context, state, controller, spec, hqState)
        else if (key == 'alliance_hq')
          _buildPortalOnlyPanel(
            context,
            titleAr: 'غرفة عمليات التحالف',
            titleEn: 'Alliance Operations Room',
            descAr:
                'نسّق الحشود المشتركة، تبرع لخزينة التحالف، وطوّر المشاريع السيادية مع حلفائك.',
            descEn:
                'Coordinate rallies, contribute to alliance treasury, and unlock sovereign coalition projects.',
            buttonKey: const Key('open_alliance_from_building_button'),
            buttonLabel: isArabic
                ? (theme?.routeLabelAr ?? 'فتح مقر التحالف')
                : (theme?.routeLabelEn ?? 'Open Alliance'),
            routePath: '/alliance',
            icon: LucideIcons.shield,
            accent: accent,
          )
        else if (key == 'gear_workshop')
          _buildPortalOnlyPanel(
            context,
            titleAr: 'ورشة صياغة العتاد التنفيذي',
            titleEn: 'Executive Gear Forge',
            descAr:
                'جهّز وطوّر قطع العتاد الستة للقائد: الساعة، البدلة، الهاتف، السيارة، المكتب، والخاتم.',
            descEn:
                'Upgrade and equip all 6 executive gear slots inside the Commander Chamber.',
            buttonKey: const Key('open_gear_from_building_button'),
            buttonLabel: isArabic
                ? (theme?.routeLabelAr ?? 'فتح غرفة العتاد')
                : (theme?.routeLabelEn ?? 'Open Gear Forge'),
            routePath: '/profile-gear',
            icon: LucideIcons.wrench,
            accent: accent,
          )
        else if (BuildingSpecialtyCatalog.isSurgeBuilding(key))
          _buildSurgePanel(context, state, controller, spec, theme, accent)
        else if (BuildingSpecialtyCatalog.isContractBuilding(key))
          _buildContractPanel(context, state, controller, spec, theme, accent),
        if (theme?.routePath != null &&
            key != 'alliance_hq' &&
            key != 'gear_workshop') ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          KomSecondaryButton(
            key: Key('specialty_portal_$key'),
            label: isArabic
                ? (theme!.routeLabelAr ?? '')
                : (theme!.routeLabelEn ?? ''),
            icon: theme.icon,
            isExpanded: true,
            onPressed: () {
              final GoRouter? router = GoRouter.maybeOf(context);
              Navigator.of(context).pop();
              router?.push(theme.routePath!);
            },
          ),
        ],
      ],
    );
  }

  Widget _buildParentHqPanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    PlayerBuildingSpecialties spec,
    Color accent,
  ) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int taxReward =
        BuildingSpecialtyCatalog.hqDailyTaxReward(widget.building.level);
    final bool claimedToday =
        state.cairoDate.isNotEmpty && spec.hasClaimedDailyTax(state.cairoDate);
    final bool activeDecree = spec.hasActiveDecreeAt(widget.serverNowUtc);
    final Duration decreeRem = activeDecree && spec.decreeEndsAt != null
        ? spec.decreeEndsAt!.difference(widget.serverNowUtc)
        : Duration.zero;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          borderColor: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isArabic ? 'الضريبة الإمبراطورية اليومية' : 'Daily Empire Tax',
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'العائد اليومي حسب مستوى الشركة الأم: +${NumberFormatter.full(taxReward)}'
                    : 'Daily Cairo tax based on HQ level: +${NumberFormatter.full(taxReward)}',
                style: AppTypography.tabular(
                  textTheme.bodySmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('claim_hq_daily_tax_button'),
                label: claimedToday
                    ? (isArabic ? 'تم التحصيل اليوم' : 'Claimed Today')
                    : (isArabic
                        ? 'تحصيل +${NumberFormatter.compact(taxReward)}'
                        : 'Claim +${NumberFormatter.compact(taxReward)}'),
                icon: LucideIcons.coins,
                isExpanded: true,
                onPressed: state.isSubmitting || claimedToday
                    ? null
                    : controller.claimHqDailyTax,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic ? 'قاعة المراسيم الملكية (6 ساعات)' : 'Imperial Decrees (6h)',
          style: textTheme.titleSmall,
        ),
        if (activeDecree) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            isArabic
                ? 'مرسوم نشط (${spec.activeDecreeKey}): ${formatCountdown(decreeRem, isArabic: true)}'
                : 'Active Decree (${spec.activeDecreeKey}): ${formatCountdown(decreeRem, isArabic: false)}',
            style: AppTypography.tabular(
              textTheme.labelMedium!.copyWith(
                color: AppColors.statusSuccess,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        for (final d in BuildingSpecialtyCatalog.decrees) ...<Widget>[
          KomPanelCard(
            child: Row(
              children: <Widget>[
                Icon(d.icon, size: 18, color: accent),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? d.titleAr : d.titleEn,
                        style: textTheme.labelLarge,
                      ),
                      Text(
                        isArabic ? d.buffAr : d.buffEn,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                KomSecondaryButton(
                  key: Key('activate_decree_${d.key}'),
                  label: '15K',
                  onPressed: state.isSubmitting
                      ? null
                      : () => controller.activateHqDecree(d.key),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }

  Widget _buildResearchCenterPanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    HqState hqState,
  ) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int bullion = hqState.profile?.bullion ?? 0;
    final bool anyUpgrading = state.research.any(
      (PlayerResearchTrack t) => t.isUpgradingAt(widget.serverNowUtc),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: BuildingSpecialtyCatalog.researchTracks.map((cfg) {
        final PlayerResearchTrack track = state.trackByKey(cfg.trackKey);
        final bool isBusy = track.isUpgradingAt(widget.serverNowUtc);
        final Duration rem = isBusy && track.upgradingEndsAt != null
            ? track.upgradingEndsAt!.difference(widget.serverNowUtc)
            : Duration.zero;
        final int cost = cfg.costForNextLevel(track.level);
        final int speedupCost = BullionSpeedupCalculator.costForDuration(rem);

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            borderColor: isBusy ? AppColors.neonTechAccent : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(cfg.icon, size: 18, color: cfg.accentColor),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${cfg.localizedName(isArabic: isArabic)} (Lv ${track.level}/10)',
                        style: textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  cfg.localizedDesc(isArabic: isArabic),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                if (isBusy) ...<Widget>[
                  Text(
                    isArabic
                        ? 'قيد البحث: ${formatCountdown(rem, isArabic: true)}'
                        : 'Researching: ${formatCountdown(rem, isArabic: false)}',
                    style: AppTypography.tabular(
                      textTheme.labelMedium!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  KomAccentButton(
                    key: Key('speedup_research_${cfg.trackKey}'),
                    label: isArabic
                        ? 'إنهاء فوري ($speedupCost سبيكة)'
                        : 'Finish Now ($speedupCost Bullion)',
                    icon: LucideIcons.zap,
                    isExpanded: true,
                    onPressed: state.isSubmitting
                        ? null
                        : () async {
                            final bool ok =
                                await showBullionSpeedupConfirmDialog(
                              context,
                              isArabic: isArabic,
                              actionTitle: cfg.localizedName(isArabic: isArabic),
                              bullionCost: speedupCost,
                              bullionBalance: bullion,
                            );
                            if (ok && mounted) {
                              await controller.speedupResearch(cfg.trackKey);
                            }
                          },
                  ),
                ] else
                  KomPrimaryButton(
                    key: Key('start_research_${cfg.trackKey}'),
                    label: track.isMaxLevel
                        ? (isArabic ? 'مكتمل' : 'Maxed')
                        : (isArabic
                            ? 'تطوير البحث (${NumberFormatter.compact(cost)})'
                            : 'Research (${NumberFormatter.compact(cost)})'),
                    icon: LucideIcons.arrowUp,
                    isExpanded: true,
                    onPressed: state.isSubmitting ||
                            track.isMaxLevel ||
                            anyUpgrading
                        ? null
                        : () => controller.startResearch(cfg.trackKey),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStorageVaultPanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    PlayerBuildingSpecialties spec,
    HqState hqState,
  ) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int cap =
        BuildingSpecialtyCatalog.storageVaultCapacity(widget.building.level);
    final ResourceBundle safeCaps =
        ResourceEconomyCatalog.safeCapsForStorageLevel(widget.building.level);
    final int playerCash = hqState.profile?.cash ?? 0;
    final int depositAmt = 10000.clamp(0, playerCash);
    final int withdrawAmt = 10000.clamp(0, spec.vaultCash);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          key: const Key('storage_safe_caps_card'),
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic
                    ? 'الحماية التلقائية للموارد (غير قابلة للنهب)'
                    : 'Automatic Protected Resource Caps (Safe)',
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: GameResourceType.values.map((GameResourceType type) {
                  return Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: type.accentColor.withValues(alpha: 0.12),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: type.accentColor.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(type.icon, size: 14, color: type.accentColor),
                        const SizedBox(width: 4),
                        Text(
                          '${type.label(isArabic: isArabic)}: ${NumberFormatter.compact(safeCaps.amountOf(type))}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          elevated: true,
          borderColor: AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'الخزنة المحصّنة للنقد' : 'Protected Cash Vault',
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                isArabic
                    ? 'المحفوظ بالخزنة: ${NumberFormatter.full(spec.vaultCash)} / ${NumberFormatter.full(cap)}'
                    : 'Vaulted Cash: ${NumberFormatter.full(spec.vaultCash)} / ${NumberFormatter.full(cap)}',
                style: AppTypography.tabular(
                  textTheme.bodyMedium!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              LinearProgressIndicator(
                value: (spec.vaultCash / cap).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: AppColors.bgNightSky,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.goldPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      key: const Key('vault_deposit_button'),
                      label: isArabic
                          ? 'إيداع ${NumberFormatter.compact(depositAmt)}'
                          : 'Deposit ${NumberFormatter.compact(depositAmt)}',
                      icon: LucideIcons.arrowDownToLine,
                      onPressed: state.isSubmitting ||
                              depositAmt <= 0 ||
                              spec.vaultCash >= cap
                          ? null
                          : () => controller.manageVault(
                                action: 'deposit',
                                amount: depositAmt,
                              ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomSecondaryButton(
                      key: const Key('vault_withdraw_button'),
                      label: isArabic
                          ? 'سحب ${NumberFormatter.compact(withdrawAmt)}'
                          : 'Withdraw ${NumberFormatter.compact(withdrawAmt)}',
                      icon: LucideIcons.arrowUpFromLine,
                      onPressed: state.isSubmitting || withdrawAmt <= 0
                          ? null
                          : () => controller.manageVault(
                                action: 'withdraw',
                                amount: withdrawAmt,
                              ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCorporateBankPanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    PlayerBuildingSpecialties spec,
    HqState hqState,
  ) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (spec.hasActiveBankDeposit()) {
      final bool ready = spec.isBankDepositReadyAt(widget.serverNowUtc);
      final Duration rem = spec.bankDepositMaturesAt != null && !ready
          ? spec.bankDepositMaturesAt!.difference(widget.serverNowUtc)
          : Duration.zero;
      final int payout =
          (spec.bankDepositCash * (100 + spec.bankDepositRatePct) / 100.0)
              .round();

      return KomPanelCard(
        elevated: true,
        borderColor: ready ? AppColors.statusSuccess : AppColors.goldBright,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              isArabic
                  ? 'وديعة استثمارية نشطة (+${spec.bankDepositRatePct}%)'
                  : 'Active Treasury Deposit (+${spec.bankDepositRatePct}%)',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              isArabic
                  ? 'المبلغ: ${NumberFormatter.full(spec.bankDepositCash)} -> الاستحقاق: ${NumberFormatter.full(payout)}'
                  : 'Principal: ${NumberFormatter.full(spec.bankDepositCash)} -> Payout: ${NumberFormatter.full(payout)}',
              style: AppTypography.tabular(
                textTheme.bodySmall!.copyWith(color: AppColors.goldBright),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (ready)
              KomPrimaryButton(
                key: const Key('claim_bank_deposit_button'),
                label: isArabic
                    ? 'تحصيل ${NumberFormatter.full(payout)}'
                    : 'Claim ${NumberFormatter.full(payout)}',
                icon: LucideIcons.coins,
                isExpanded: true,
                onPressed: state.isSubmitting
                    ? null
                    : controller.claimBankDeposit,
              )
            else
              Text(
                isArabic
                    ? 'متبقي للاستحقاق: ${formatCountdown(rem, isArabic: true)}'
                    : 'Matures in: ${formatCountdown(rem, isArabic: false)}',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.neonTechAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final int cash = hqState.profile?.cash ?? 0;
    final int investAmt = cash >= 25000 ? 25000 : cash;
    final List<({int hours, int rate})> plans = <({int hours, int rate})>[
      (hours: 6, rate: 8),
      (hours: 12, rate: 14),
      (hours: 24, rate: 22),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: plans.map((p) {
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic
                            ? 'وديعة ${p.hours} ساعات (+${p.rate}%)'
                            : '${p.hours}h Term Bond (+${p.rate}%)',
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        isArabic
                            ? 'استثمار ${NumberFormatter.compact(investAmt)} -> عائد ${NumberFormatter.compact((investAmt * (100 + p.rate) / 100.0).round())}'
                            : 'Invest ${NumberFormatter.compact(investAmt)} -> Payout ${NumberFormatter.compact((investAmt * (100 + p.rate) / 100.0).round())}',
                        style: AppTypography.tabular(
                          textTheme.bodySmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                KomPrimaryButton(
                  key: Key('start_bank_deposit_${p.hours}'),
                  label: isArabic ? 'إيداع' : 'Invest',
                  onPressed: state.isSubmitting || investAmt < 1000
                      ? null
                      : () => controller.startBankDeposit(
                            termHours: p.hours,
                            amount: investAmt,
                          ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSurgePanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    PlayerBuildingSpecialties spec,
    BuildingInteriorTheme? theme,
    Color accent,
  ) {
    final bool isArabic = widget.isArabic;
    final String bKey = widget.building.buildingKey;
    final bool active = spec.isSurgeActiveAt(bKey, widget.serverNowUtc);
    final DateTime? endsAt = spec.surgeEndsAt(bKey);
    final Duration rem = active && endsAt != null
        ? endsAt.difference(widget.serverNowUtc)
        : Duration.zero;
    final int cost = BuildingSpecialtyCatalog.surgeCostCash(bKey);

    return KomPanelCard(
      elevated: true,
      borderColor: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            isArabic
                ? (theme?.tabTitleAr ?? '')
                : (theme?.tabTitleEn ?? ''),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            isArabic ? (theme?.taglineAr ?? '') : (theme?.taglineEn ?? ''),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (active)
            Text(
              isArabic
                  ? 'الحملة نشطة حالياً: ${formatCountdown(rem, isArabic: true)}'
                  : 'Campaign Active: ${formatCountdown(rem, isArabic: false)}',
              style: AppTypography.tabular(
                Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: AppColors.statusSuccess,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            )
          else
            KomPrimaryButton(
              key: Key('trigger_surge_$bKey'),
              label: isArabic
                  ? 'تفعيل لمدة 4 ساعات (${NumberFormatter.compact(cost)})'
                  : 'Activate 4h Boost (${NumberFormatter.compact(cost)})',
              icon: LucideIcons.zap,
              isExpanded: true,
              onPressed: state.isSubmitting
                  ? null
                  : () => controller.triggerSurge(bKey),
            ),
        ],
      ),
    );
  }

  Widget _buildContractPanel(
    BuildContext context,
    BuildingSpecialtyState state,
    BuildingSpecialtyController controller,
    PlayerBuildingSpecialties spec,
    BuildingInteriorTheme? theme,
    Color accent,
  ) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String bKey = widget.building.buildingKey;
    final ActiveSpecialtyContract? contract = spec.contractFor(bKey);

    if (contract != null) {
      final bool ready = contract.isReadyAt(widget.serverNowUtc);
      final Duration rem = ready
          ? Duration.zero
          : contract.endsAt.difference(widget.serverNowUtc);

      return KomPanelCard(
        elevated: true,
        borderColor: ready ? AppColors.statusSuccess : accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              isArabic
                  ? 'عقد جارٍ: ${contract.contractKey}'
                  : 'Active Contract: ${contract.contractKey}',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              isArabic
                  ? 'العائد المتوقع: +${NumberFormatter.full(contract.rewardCash)}'
                  : 'Payout: +${NumberFormatter.full(contract.rewardCash)}',
              style: AppTypography.tabular(
                textTheme.bodySmall!.copyWith(color: AppColors.goldBright),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (ready)
              KomPrimaryButton(
                key: Key('claim_contract_$bKey'),
                label: isArabic
                    ? 'استلام ${NumberFormatter.compact(contract.rewardCash)}'
                    : 'Claim ${NumberFormatter.compact(contract.rewardCash)}',
                icon: LucideIcons.check,
                isExpanded: true,
                onPressed: state.isSubmitting
                    ? null
                    : () => controller.claimContract(bKey),
              )
            else
              Text(
                isArabic
                    ? 'الوقت المتبقي: ${formatCountdown(rem, isArabic: true)}'
                    : 'Remaining: ${formatCountdown(rem, isArabic: false)}',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.neonTechAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: BuildingSpecialtyCatalog.contractTiers.map((opt) {
        final int cost =
            BuildingSpecialtyCatalog.contractStartupCost(bKey, opt.contractKey);
        final int reward =
            BuildingSpecialtyCatalog.contractRewardCash(bKey, opt.contractKey);

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: KomPanelCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic ? opt.titleAr : opt.titleEn,
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        isArabic
                            ? 'تكلفة: ${NumberFormatter.compact(cost)} -> عائد: +${NumberFormatter.compact(reward)}'
                            : 'Cost: ${NumberFormatter.compact(cost)} -> Reward: +${NumberFormatter.compact(reward)}',
                        style: AppTypography.tabular(
                          textTheme.bodySmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                KomPrimaryButton(
                  key: Key('start_contract_${bKey}_${opt.contractKey}'),
                  label: isArabic ? 'بدء' : 'Start',
                  onPressed: state.isSubmitting
                      ? null
                      : () => controller.startContract(
                            buildingKey: bKey,
                            contractKey: opt.contractKey,
                          ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPortalOnlyPanel(
    BuildContext context, {
    required String titleAr,
    required String titleEn,
    required String descAr,
    required String descEn,
    required Key buttonKey,
    required String buttonLabel,
    required String routePath,
    required IconData icon,
    required Color accent,
  }) {
    final bool isArabic = widget.isArabic;
    return KomPanelCard(
      elevated: true,
      borderColor: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            isArabic ? titleAr : titleEn,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            isArabic ? descAr : descEn,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            key: buttonKey,
            label: buttonLabel,
            icon: icon,
            isExpanded: true,
            onPressed: () {
              final GoRouter? router = GoRouter.maybeOf(context);
              Navigator.of(context).pop();
              router?.push(routePath);
            },
          ),
        ],
      ),
    );
  }

  Widget _banner(
    BuildContext context, {
    required String text,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
