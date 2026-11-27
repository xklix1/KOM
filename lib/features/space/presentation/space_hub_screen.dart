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
import 'package:kom/features/space/application/space_controller.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:kom/features/space/presentation/widgets/space_exchange_tab.dart';
import 'package:kom/features/space/presentation/widgets/space_facilities_tab.dart';
import 'package:kom/features/space/presentation/widgets/space_managers_tab.dart';
import 'package:kom/features/space/presentation/widgets/space_missions_tab.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SpaceHubScreen extends ConsumerStatefulWidget {
  const SpaceHubScreen({super.key});

  @override
  ConsumerState<SpaceHubScreen> createState() => _SpaceHubScreenState();
}

class _SpaceHubScreenState extends ConsumerState<SpaceHubScreen> {
  final TextEditingController _nameController = TextEditingController(
    text: 'مركز الفضاء الإمبراطوري',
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
          ref.read(spaceControllerProvider.notifier).initializeSpace(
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
      final SpaceState sState = ref.read(spaceControllerProvider);
      if (sState.station?.licenseActive == true &&
          ((_selectedTab == 0 &&
                  sState.fleet.any((PlayerSpacecraft c) => c.isInMission)) ||
              _selectedTab == 3)) {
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
    final SpaceState state = ref.watch(spaceControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerSpaceStation? station = state.station;
    final SpaceController controller = ref.read(spaceControllerProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      appBar: AppBar(
        title: Text(
          station != null && station.licenseActive
              ? station.stationName
              : (isArabic
                  ? 'مركز استكشاف الفضاء والبورصة الكونية'
                  : 'Space Exploration & Cosmic Exchange'),
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('space_sync_button'),
            tooltip: isArabic ? 'مزامنة الفضاء' : 'Sync Space Hub',
            onPressed: state.isSubmitting ? null : () => controller.syncNow(),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: state.isLoading && station == null
              ? const Padding(
                  padding: EdgeInsetsDirectional.all(AppSpacing.md),
                  child: Column(
                    children: <Widget>[
                      KomSkeletonCard(),
                      SizedBox(height: AppSpacing.md),
                      KomSkeletonCard(),
                    ],
                  ),
                )
              : Column(
                  children: <Widget>[
                    if (state.errorMessage != null)
                      KomOfflineBanner(
                        message: state.errorMessage!,
                      ),
                    if (state.statusMessage != null)
                      _StatusPill(
                        message: state.statusMessage!,
                        onDismiss: controller.clearMessages,
                      ),
                    if (state.profile != null)
                      _EconomyHeader(
                        profile: state.profile!,
                        station: station,
                        isArabic: isArabic,
                      ),
                    Expanded(
                      child: station == null || !station.licenseActive
                          ? _buildLicensePrompt(
                              context,
                              state: state,
                              controller: controller,
                              textTheme: textTheme,
                              isArabic: isArabic,
                            )
                          : Column(
                              children: <Widget>[
                                _buildTabBar(context, isArabic: isArabic),
                                Expanded(
                                  child: IndexedStack(
                                    index: _selectedTab,
                                    children: <Widget>[
                                      SpaceMissionsTab(
                                        state: state,
                                        controller: controller,
                                        serverNowUtc: serverNowUtc,
                                      ),
                                      SpaceExchangeTab(
                                        state: state,
                                        controller: controller,
                                        serverNowUtc: serverNowUtc,
                                      ),
                                      SpaceFacilitiesTab(
                                        state: state,
                                        controller: controller,
                                      ),
                                      SpaceManagersTab(
                                        state: state,
                                        controller: controller,
                                        serverNowUtc: serverNowUtc,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildLicensePrompt(
    BuildContext context, {
    required SpaceState state,
    required SpaceController controller,
    required TextTheme textTheme,
    required bool isArabic,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        child: KomPanelCard(
          elevated: true,
          borderColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Icon(
                LucideIcons.orbit,
                color: AppColors.neonTechAccent,
                size: 40,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'تأسيس مركز استكشاف الفضاء'
                    : 'Activate Space Exploration Hub',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'أطلق بعثات القمر والمريخ وحزام الكويكبات والمشتري لاستخراج المعادن الكونية والمادة المظلمة! ستحصل مجاناً على مركبة أوريون-1 عند التفعيل.'
                    : 'Launch missions to Moon, Mars, Asteroid Belt & Jupiter to mine cosmic ores and Dark Matter! Includes a free Orion-1 Scout.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _nameController,
                maxLength: 48,
                decoration: InputDecoration(
                  labelText: isArabic ? 'اسم المحطة الفضائية' : 'Station Name',
                  prefixIcon: const Icon(LucideIcons.rocket),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('activate_space_hub_button'),
                label: isArabic
                    ? 'تفعيل الرخصة (${NumberFormatter.compact(SpaceGlobalConfig.defaults.licenseCostCash)})'
                    : 'Activate License (${NumberFormatter.compact(SpaceGlobalConfig.defaults.licenseCostCash)})',
                icon: LucideIcons.rocket,
                isExpanded: true,
                onPressed: state.isSubmitting
                    ? null
                    : () => controller.activateLicense(_nameController.text),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar(BuildContext context, {required bool isArabic}) {
    final List<({String labelAr, String labelEn, IconData icon})> tabs =
        <({String labelAr, String labelEn, IconData icon})>[
      (labelAr: 'البعثات', labelEn: 'Missions', icon: LucideIcons.rocket),
      (labelAr: 'البورصة', labelEn: 'Exchange', icon: LucideIcons.trendingUp),
      (labelAr: 'المرافق', labelEn: 'Facilities', icon: LucideIcons.building2),
      (labelAr: 'القادة', labelEn: 'Commanders', icon: LucideIcons.crown),
    ];

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark.withValues(alpha: 0.72),
        border: const Border(
          bottom: BorderSide(color: AppColors.borderGoldDark),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List<Widget>.generate(tabs.length, (int i) {
            final bool selected = _selectedTab == i;
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
              child: ChoiceChip(
                key: Key('space_tab_$i'),
                avatar: Icon(
                  tabs[i].icon,
                  size: 16,
                  color: selected
                      ? AppColors.bgNightSky
                      : AppColors.neonTechAccent,
                ),
                label: Text(isArabic ? tabs[i].labelAr : tabs[i].labelEn),
                selected: selected,
                selectedColor: AppColors.goldPrimary,
                onSelected: (_) {
                  setState(() {
                    _selectedTab = i;
                  });
                },
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _EconomyHeader extends StatelessWidget {
  const _EconomyHeader({
    required this.profile,
    required this.station,
    required this.isArabic,
  });

  final PlayerProfile profile;
  final PlayerSpaceStation? station;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      color: AppColors.hudPanelDark.withValues(alpha: 0.9),
      child: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.xxs,
        children: <Widget>[
          _metric(
            textTheme,
            icon: LucideIcons.banknote,
            color: AppColors.statusSuccess,
            value: NumberFormatter.compact(profile.cash),
          ),
          _metric(
            textTheme,
            icon: LucideIcons.coins,
            color: AppColors.goldBright,
            value: NumberFormatter.full(profile.bullion),
          ),
          _metric(
            textTheme,
            icon: LucideIcons.atom,
            color: AppColors.neonTechAccent,
            value: isArabic
                ? '${NumberFormatter.full(profile.darkMatter)} مادة مظلمة'
                : '${NumberFormatter.full(profile.darkMatter)} DM',
          ),
          if (station != null && station!.licenseActive)
            _metric(
              textTheme,
              icon: LucideIcons.sparkles,
              color: AppColors.statusInfo,
              value: isArabic
                  ? 'خبرة الفضاء: ${NumberFormatter.full(station!.spaceXp)}'
                  : 'Space XP: ${NumberFormatter.full(station!.spaceXp)}',
            ),
        ],
      ),
    );
  }

  Widget _metric(
    TextTheme textTheme, {
    required IconData icon,
    required Color color,
    required String value,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: color),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          value,
          style: AppTypography.tabular(
            textTheme.labelMedium!.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      color: AppColors.statusSuccess.withValues(alpha: 0.16),
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.check,
            size: 16,
            color: AppColors.statusSuccess,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: const Icon(
              LucideIcons.x,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
