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
import 'package:kom/features/farm/application/farm_controller.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:kom/features/farm/presentation/widgets/farm_contracts_tab.dart';
import 'package:kom/features/farm/presentation/widgets/farm_livestock_tab.dart';
import 'package:kom/features/farm/presentation/widgets/farm_plots_tab.dart';
import 'package:kom/features/farm/presentation/widgets/farm_upgrades_tab.dart';
import 'package:kom/features/farm/presentation/widgets/farm_workshop_tab.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FarmHubScreen extends ConsumerStatefulWidget {
  const FarmHubScreen({super.key});

  @override
  ConsumerState<FarmHubScreen> createState() => _FarmHubScreenState();
}

class _FarmHubScreenState extends ConsumerState<FarmHubScreen> {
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
          ref.read(farmControllerProvider.notifier).initializeFarm(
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
      final FarmState farmState = ref.read(farmControllerProvider);
      if (farmState.farm?.licenseActive == true &&
          _selectedTab == 0 &&
          farmState.plots.any((FarmPlot p) => !p.isEmpty)) {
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
    final FarmState state = ref.watch(farmControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerFarmState? farm = state.farm;

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          isArabic
              ? 'المزرعة الاستثمارية ومعمل الإنتاج'
              : 'Agro Farm Tycoon Hub',
        ),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'تحديث ومزامنة' : 'Refresh & Sync',
            onPressed: state.isSubmitting
                ? null
                : () => ref.read(farmControllerProvider.notifier).syncNow(),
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
                child: state.isLoading && farm == null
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
                        child: farm == null || !farm.licenseActive
                            ? _buildLicenseCard(
                                context,
                                state: state,
                                isArabic: isArabic,
                              )
                            : _buildActiveHub(
                                context,
                                state: state,
                                farm: farm,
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
    required FarmState state,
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
                LucideIcons.sprout,
                size: 26,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'تفعيل رخصة استصلاح الأراضي'
                      : 'Activate Land Reclamation License',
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
                ? 'ابدأ إمبراطوريتك الزراعية فوراً! يشمل التفعيل: 4 أحواض زراعية + صومعة بسعة 500 وحدة + 6 محاصيل استثمارية + معمل إنتاج فوري + 50 عقد توريد B2B دائم.'
                : 'Launch your agro-industrial empire! Includes: 4 initial crop plots, 500-unit Silo, 6 high-yield crops, instant processing workshop, and 50 persistent B2B contracts.',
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
            key: const Key('activate_farm_license_button'),
            label: state.isSubmitting
                ? (isArabic ? 'جارٍ التفعيل...' : 'Activating...')
                : (isArabic
                    ? 'تفعيل المزرعة الاستثمارية الآن'
                    : 'Activate Farm License Now'),
            icon: LucideIcons.circleCheck,
            isExpanded: true,
            onPressed: !state.isSubmitting && cash >= cost
                ? () => unawaited(
                      ref
                          .read(farmControllerProvider.notifier)
                          .activateLicense(),
                    )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildActiveHub(
    BuildContext context, {
    required FarmState state,
    required PlayerFarmState farm,
    required DateTime serverNowUtc,
    required bool isArabic,
  }) {
    final int siloUsed = FarmCalculator.siloUsed(state.inventory);
    final int siloCap = farm.siloCapacity;
    final int playerCash = state.profile?.cash ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Sticky Summary Metrics Bar
        KomPanelCard(
          elevated: true,
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.goldPrimary,
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              _MetricPill(
                icon: LucideIcons.coins,
                label: isArabic
                    ? 'كاش ${NumberFormatter.compact(playerCash)}'
                    : 'Cash ${NumberFormatter.compact(playerCash)}',
                color: AppColors.goldBright,
              ),
              _MetricPill(
                icon: LucideIcons.warehouse,
                label: isArabic
                    ? 'الصومعة $siloUsed/$siloCap'
                    : 'Silo $siloUsed/$siloCap',
                color: siloUsed >= siloCap
                    ? AppColors.statusDanger
                    : AppColors.neonTechAccent,
              ),
              _MetricPill(
                icon: LucideIcons.sparkles,
                label: isArabic
                    ? 'سماد ${farm.compostCount}/${state.globalConfig.compostMaxPit}'
                    : 'Compost ${farm.compostCount}/${state.globalConfig.compostMaxPit}',
                color: AppColors.statusSuccess,
              ),
              _MetricPill(
                icon: LucideIcons.award,
                label: isArabic
                    ? 'السمعة ${NumberFormatter.compact(farm.reputation)}'
                    : 'Rep ${NumberFormatter.compact(farm.reputation)}',
                color: AppColors.goldBright,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 5 Scrollable Navigation Tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _TabChip(
                key: const Key('farm_tab_0'),
                icon: LucideIcons.sprout,
                label: isArabic ? 'الأراضي (${farm.unlockedPlotCount})' : 'Plots (${farm.unlockedPlotCount})',
                selected: _selectedTab == 0,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('farm_tab_1'),
                icon: LucideIcons.milk,
                label: isArabic ? 'الحظيرة والسماد' : 'Livestock & Compost',
                selected: _selectedTab == 1,
                onTap: () => setState(() => _selectedTab = 1),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('farm_tab_2'),
                icon: LucideIcons.factory,
                label: isArabic ? 'معمل الإنتاج (6)' : 'Workshop (6)',
                selected: _selectedTab == 2,
                onTap: () => setState(() => _selectedTab = 2),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('farm_tab_3'),
                icon: LucideIcons.truck,
                label: isArabic
                    ? 'عقود B2B (${state.contracts.length})'
                    : 'B2B (${state.contracts.length})',
                selected: _selectedTab == 3,
                onTap: () => setState(() => _selectedTab = 3),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('farm_tab_4'),
                icon: LucideIcons.arrowUpRight,
                label: isArabic ? 'التوسعات والعمال' : 'Upgrades & Workers',
                selected: _selectedTab == 4,
                onTap: () => setState(() => _selectedTab = 4),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (_selectedTab == 0)
          FarmPlotsTab(
            state: state,
            farm: farm,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          )
        else if (_selectedTab == 1)
          FarmLivestockTab(
            state: state,
            farm: farm,
            isArabic: isArabic,
          )
        else if (_selectedTab == 2)
          FarmWorkshopTab(
            state: state,
            isArabic: isArabic,
          )
        else if (_selectedTab == 3)
          FarmContractsTab(
            state: state,
            farm: farm,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          )
        else
          FarmUpgradesTab(
            state: state,
            farm: farm,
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
