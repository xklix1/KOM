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
import 'package:kom/features/airport/application/airport_controller.dart';
import 'package:kom/features/airport/domain/airport_models.dart';
import 'package:kom/features/airport/presentation/widgets/airport_facilities_tab.dart';
import 'package:kom/features/airport/presentation/widgets/airport_fleet_tab.dart';
import 'package:kom/features/airport/presentation/widgets/airport_managers_tab.dart';
import 'package:kom/features/airport/presentation/widgets/airport_passive_tab.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AirportHubScreen extends ConsumerStatefulWidget {
  const AirportHubScreen({super.key});

  @override
  ConsumerState<AirportHubScreen> createState() => _AirportHubScreenState();
}

class _AirportHubScreenState extends ConsumerState<AirportHubScreen> {
  final TextEditingController _nameController = TextEditingController(
    text: 'مطار الإمبراطورية الدولي',
  );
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
          ref.read(airportControllerProvider.notifier).initializeAirport(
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
      final AirportState aState = ref.read(airportControllerProvider);
      if (aState.airport?.licenseActive == true &&
          ((_selectedTab == 0 &&
                  aState.fleet.any((PlayerAircraft a) => a.isInFlight)) ||
              _selectedTab == 2)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AirportState state = ref.watch(airportControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerAirportState? airport = state.airport;

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          airport != null && airport.licenseActive
              ? airport.airportName
              : (isArabic ? 'مطار الطيران الدولي' : 'International Airport Hub'),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: isArabic ? 'مزامنة الطيران' : 'Sync Flights',
            onPressed: state.isSubmitting
                ? null
                : () => ref.read(airportControllerProvider.notifier).syncNow(),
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
                child: state.isLoading && airport == null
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
                        child: airport == null || !airport.licenseActive
                            ? _buildLicenseCard(
                                context,
                                state: state,
                                isArabic: isArabic,
                              )
                            : _buildActiveHub(
                                context,
                                state: state,
                                airport: airport,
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
    required AirportState state,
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
                LucideIcons.plane,
                size: 26,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'تفعيل رخصة المطار الدولي + هدية البداية'
                      : 'Activate International Airport + Starter Gift',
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
                ? 'أطلق اسمك على المطار الدولي واحصل فوراً على طائرة Cessna Sky Courier مجانية للرحلات الدولية + برج الترانزيت (سقف 8 ساعات) + 4 مرافق حتى المستوى 4.'
                : 'Name your international airport and receive a FREE Cessna Sky Courier + Transit Control Tower (8h cap) + 4 upgradeable airport facilities.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('airport_name_field'),
            controller: _nameController,
            maxLength: 40,
            decoration: InputDecoration(
              labelText: isArabic ? 'اسم المطار الدولي' : 'Airport Name',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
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
            key: const Key('activate_airport_hub_button'),
            label: state.isSubmitting
                ? (isArabic ? 'جارٍ الافتتاح...' : 'Activating...')
                : (isArabic
                    ? 'تفعيل المطار واستلام Cessna المجانية'
                    : 'Activate Airport & Claim Free Cessna'),
            icon: LucideIcons.circleCheck,
            isExpanded: true,
            onPressed: !state.isSubmitting && cash >= cost
                ? () => unawaited(
                      ref
                          .read(airportControllerProvider.notifier)
                          .activateAirport(_nameController.text),
                    )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildActiveHub(
    BuildContext context, {
    required AirportState state,
    required PlayerAirportState airport,
    required DateTime serverNowUtc,
    required bool isArabic,
  }) {
    final int inFlight =
        state.fleet.where((PlayerAircraft a) => a.isInFlight).length;
    final AirportManagerConfig? mgr =
        state.managerByKey(airport.activeManagerKey);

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
                icon: LucideIcons.plane,
                label: isArabic
                    ? 'الأسطول ${state.fleet.length}/12 | بالجو $inFlight/5'
                    : 'Fleet ${state.fleet.length}/12 | Flying $inFlight/5',
                color: AppColors.goldBright,
              ),
              _MetricPill(
                icon: LucideIcons.award,
                label: '${NumberFormatter.compact(airport.aviationXp)} XP',
                color: AppColors.neonTechAccent,
              ),
              _MetricPill(
                icon: LucideIcons.userCheck,
                label: mgr == null
                    ? (isArabic ? 'بدون مدير' : 'No Manager')
                    : mgr.localizedName(isArabic: isArabic),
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
                key: const Key('airport_tab_0'),
                icon: LucideIcons.planeTakeoff,
                label: isArabic
                    ? 'الأسطول والرحلات (${state.fleet.length})'
                    : 'Fleet & Flights (${state.fleet.length})',
                selected: _selectedTab == 0,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('airport_tab_1'),
                icon: LucideIcons.building2,
                label: isArabic ? 'مرافق المطار (4)' : 'Facilities (4)',
                selected: _selectedTab == 1,
                onTap: () => setState(() => _selectedTab = 1),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('airport_tab_2'),
                icon: LucideIcons.radar,
                label: isArabic ? 'الترانزيت والسوق الحرة' : 'Transit & Duty Free',
                selected: _selectedTab == 2,
                onTap: () => setState(() => _selectedTab = 2),
              ),
              const SizedBox(width: AppSpacing.xs),
              _TabChip(
                key: const Key('airport_tab_3'),
                icon: LucideIcons.crown,
                label: isArabic ? 'مديرو الطيران (3)' : 'Managers (3)',
                selected: _selectedTab == 3,
                onTap: () => setState(() => _selectedTab = 3),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_selectedTab == 0)
          AirportFleetTab(
            state: state,
            airport: airport,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          )
        else if (_selectedTab == 1)
          AirportFacilitiesTab(
            state: state,
            airport: airport,
            isArabic: isArabic,
          )
        else if (_selectedTab == 2)
          AirportPassiveTab(
            state: state,
            airport: airport,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
          )
        else
          AirportManagersTab(
            state: state,
            airport: airport,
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
