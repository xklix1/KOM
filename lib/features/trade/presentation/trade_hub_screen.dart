import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/trade/application/trade_controller.dart';
import 'package:kom/features/trade/domain/trade_models.dart';
import 'package:kom/features/trade/presentation/widgets/trade_export_tab.dart';
import 'package:kom/features/trade/presentation/widgets/trade_factories_tab.dart';
import 'package:kom/features/trade/presentation/widgets/trade_fleet_tab.dart';
import 'package:kom/features/trade/presentation/widgets/trade_import_tab.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TradeHubScreen extends ConsumerStatefulWidget {
  const TradeHubScreen({super.key});

  @override
  ConsumerState<TradeHubScreen> createState() => _TradeHubScreenState();
}

class _TradeHubScreenState extends ConsumerState<TradeHubScreen> {
  Timer? _ticker;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && profile.id.isNotEmpty) {
        unawaited(
          ref.read(tradeControllerProvider.notifier).initializeTrade(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final TradeState tState = ref.read(tradeControllerProvider);
      if (tState.company?.licenseActive == true &&
          _selectedTab == 3 &&
          tState.shipments.isNotEmpty) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TradeState state = ref.watch(tradeControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerTradeCompany? company = state.company;

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          isArabic
              ? 'سلاسل الإمداد والاستيراد والتصدير'
              : 'Supply Chains & Global Trade Hub',
        ),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'مزامنة الإنتاج' : 'Sync Output',
            onPressed: state.isSubmitting
                ? null
                : () => ref.read(tradeControllerProvider.notifier).syncNow(),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              if (state.isOffline) const KomOfflineBanner(),
              if (state.errorMessage != null || state.feedbackMessage != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    0,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: (state.errorMessage != null
                              ? AppColors.statusDanger
                              : AppColors.statusSuccess)
                          .withValues(alpha: 0.16),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(
                        color: state.errorMessage != null
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                    ),
                    child: Text(
                      state.errorMessage ?? state.feedbackMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: state.isLoading && company == null
                    ? const Padding(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          children: <Widget>[
                            KomSkeletonCard(),
                            SizedBox(height: AppSpacing.md),
                            KomSkeletonCard(),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        padding: AppSpacing.pagePadding,
                        child: company == null || !company.licenseActive
                            ? _buildLicenseCard(
                                context,
                                state: state,
                                isArabic: isArabic,
                              )
                            : _buildActiveHub(
                                context,
                                state: state,
                                company: company,
                                serverNowUtc: serverNowUtc,
                                isArabic: isArabic,
                              ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLicenseCard(
    BuildContext context, {
    required TradeState state,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int cost = state.globalConfig.licenseCostCash;
    final int cash = state.profile?.cash ?? 0;

    return KomPanelCard(
      elevated: true,
      borderColor: AppColors.goldPrimary,
      startAccentColor: AppColors.goldBright,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.globe,
                size: 26,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'تفعيل رخصة التجارة العالمية وسلاسل الإمداد'
                      : 'Activate Global Trade & Supply License',
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.goldBright,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isArabic
                ? 'أدر القطاعات الصناعية الـ 5 تحت قانون عنق الزجاجة، وحوّل فائض المصانع مجاناً (0% رسوم) إلى حاويات تصدير، وتاجر في 8 سلع دولية مع 7 مشترين عالميين عبر مستودع بسعة تصل إلى 50 حاوية.'
                : 'Manage 5 industrial sectors with Bottleneck Efficiency rules, pack factory outputs into export containers with 0% fee, and trade 8 global commodities across 7 international buyers.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            isArabic
                ? 'رسوم الرخصة: ${NumberFormatter.full(cost)} كاش (رصيدك: ${NumberFormatter.compact(cash)})'
                : 'License Fee: ${NumberFormatter.full(cost)} Cash (Balance: ${NumberFormatter.compact(cash)})',
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(
                color: cash >= cost
                    ? AppColors.statusSuccess
                    : AppColors.statusDanger,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomPrimaryButton(
            key: const Key('activate_trade_hub_button'),
            label: state.isSubmitting
                ? (isArabic ? 'جارٍ التفعيل...' : 'Activating...')
                : (isArabic
                    ? 'تفعيل شركة التجارة وسلاسل الإمداد'
                    : 'Activate Trade Hub Now'),
            icon: LucideIcons.circleCheck,
            isExpanded: true,
            onPressed: !state.isSubmitting && cash >= cost
                ? () => unawaited(
                      ref
                          .read(tradeControllerProvider.notifier)
                          .activateTradeHub(),
                    )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildActiveHub(
    BuildContext context, {
    required TradeState state,
    required PlayerTradeCompany company,
    required DateTime serverNowUtc,
    required bool isArabic,
  }) {
    final int whUsed = TradeCalculator.warehouseUsed(state.warehouse);
    final int dailyUsed =
        TradeCalculator.effectiveDailyContainersUsed(company, serverNowUtc);
    final int activeImports = state.shipments
        .where((TradeShipment s) => !s.claimed && s.isImport)
        .length;
    final int activeExports = state.shipments
        .where((TradeShipment s) => !s.claimed && s.isExport)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              _MetricPill(
                icon: LucideIcons.warehouse,
                label: isArabic
                    ? 'المستودع $whUsed/${company.warehouseCapacity}'
                    : 'Warehouse $whUsed/${company.warehouseCapacity}',
                color: AppColors.goldBright,
              ),
              _MetricPill(
                icon: LucideIcons.calendarClock,
                label: isArabic
                    ? 'السقف اليومي $dailyUsed/${company.warehouseCapacity}'
                    : 'Cairo Cap $dailyUsed/${company.warehouseCapacity}',
                color: AppColors.neonTechAccent,
              ),
              _MetricPill(
                icon: LucideIcons.ship,
                label: isArabic
                    ? 'استيراد $activeImports/2 | تصدير $activeExports/2'
                    : 'In $activeImports/2 | Out $activeExports/2',
                color: AppColors.statusSuccess,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _TabChip(
                key: const Key('trade_tab_0'),
                icon: LucideIcons.factory,
                label: isArabic ? 'المصانع وعنق الزجاجة' : 'Factories (5)',
                selected: _selectedTab == 0,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('trade_tab_1'),
                icon: LucideIcons.ship,
                label: isArabic ? 'الاستيراد العالمي' : 'Global Import',
                selected: _selectedTab == 1,
                onTap: () => setState(() => _selectedTab = 1),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('trade_tab_2'),
                icon: LucideIcons.send,
                label: isArabic ? 'المشترون والتصدير' : 'Global Export (7)',
                selected: _selectedTab == 2,
                onTap: () => setState(() => _selectedTab = 2),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('trade_tab_3'),
                icon: LucideIcons.anchor,
                label: isArabic
                    ? 'الأسطول والتوسعة (${state.shipments.length})'
                    : 'Fleet & Warehouse (${state.shipments.length})',
                selected: _selectedTab == 3,
                onTap: () => setState(() => _selectedTab = 3),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_selectedTab == 0)
          TradeFactoriesTab(
            state: state,
            company: company,
            isArabic: isArabic,
          )
        else if (_selectedTab == 1)
          TradeImportTab(
            state: state,
            company: company,
            isArabic: isArabic,
          )
        else if (_selectedTab == 2)
          TradeExportTab(
            state: state,
            company: company,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          )
        else
          TradeFleetTab(
            state: state,
            company: company,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.goldPrimary.withValues(alpha: 0.2)
                : AppColors.hudPanelDark,
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: selected ? AppColors.goldBright : AppColors.borderGoldDark,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.goldBright : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color:
                          selected ? AppColors.goldBright : AppColors.textPrimary,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
