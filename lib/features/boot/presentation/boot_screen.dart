import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/boot/presentation/widgets/ban_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/boot_error_panel.dart';
import 'package:kom/features/boot/presentation/widgets/boot_tips_ticker.dart';
import 'package:kom/features/boot/presentation/widgets/maintenance_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/night_skyline_backdrop.dart';
import 'package:kom/features/boot/presentation/widgets/update_gate_dialog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BootScreen extends ConsumerStatefulWidget {
  const BootScreen({super.key});

  @override
  ConsumerState<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends ConsumerState<BootScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final BootState current = ref.read(bootControllerProvider);
      if (current.stage == BootStage.idle &&
          current.gateStatus == BootGateStatus.loading) {
        ref.read(bootControllerProvider.notifier).startBoot();
      }
    });
  }

  IconData _iconForStage(BootStage stage) {
    switch (stage) {
      case BootStage.idle:
      case BootStage.gatekeeper:
        return LucideIcons.shield;
      case BootStage.authAndSanctions:
        return LucideIcons.keyRound;
      case BootStage.configSync:
        return LucideIcons.download;
      case BootStage.timeAndProfile:
        return LucideIcons.clock;
      case BootStage.realtimeAndPreload:
      case BootStage.ready:
        return LucideIcons.radio;
    }
  }

  Widget? _buildGateOverlay({
    required BootState state,
    required bool isArabic,
  }) {
    final BootController controller = ref.read(bootControllerProvider.notifier);

    switch (state.gateStatus) {
      case BootGateStatus.loading:
      case BootGateStatus.authRequired:
      case BootGateStatus.ready:
        return null;
      case BootGateStatus.configurationMissing:
        return BootErrorPanel(
          isConfigurationMissing: true,
          isArabic: isArabic,
          details: state.errorDetails,
          onRetry: controller.retryBoot,
        );
      case BootGateStatus.networkError:
        return BootErrorPanel(
          isConfigurationMissing: false,
          isArabic: isArabic,
          details: state.errorDetails,
          onRetry: controller.retryBoot,
        );
      case BootGateStatus.maintenance:
        final SystemSettings? settings = state.systemSettings;
        if (settings == null) {
          return null;
        }
        return MaintenanceGateDialog(
          settings: settings,
          deviceId: state.deviceId ?? 'unknown-device',
          liveKickTriggered: state.liveKickTriggered,
          isArabic: isArabic,
          onRetry: controller.retryBoot,
        );
      case BootGateStatus.forceUpdate:
      case BootGateStatus.softUpdate:
        final UpdateGateInfo? info = state.updateInfo;
        if (info == null) {
          return null;
        }
        return UpdateGateDialog(
          info: info,
          isArabic: isArabic,
          onSkipOptional: controller.skipOptionalUpdate,
        );
      case BootGateStatus.banned:
        final BanGateInfo? info = state.banInfo;
        if (info == null) {
          return null;
        }
        return BanGateDialog(
          info: info,
          liveKickTriggered: state.liveKickTriggered,
          isArabic: isArabic,
          onRetry: controller.retryBoot,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final BootState state = ref.watch(bootControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Widget? gateOverlay = _buildGateOverlay(
      state: state,
      isArabic: isArabic,
    );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const NightSkylineBackdrop(),
          SafeArea(
            child: Column(
              children: <Widget>[
                if (state.isOffline) const KomOfflineBanner(),
                Expanded(
                  child: Padding(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      children: <Widget>[
                        const Spacer(flex: 2),
                        _BrandEmblem(isArabic: isArabic, textTheme: textTheme),
                        const Spacer(flex: 3),
                        _ProgressDock(
                          progress: state.progress,
                          statusMessage: isArabic
                              ? state.statusMessageAr
                              : state.statusMessageEn,
                          stageIcon: _iconForStage(state.stage),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        BootTipsTicker(isArabic: isArabic),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (gateOverlay != null)
            ColoredBox(
              color: AppColors.bgNightSky.withValues(alpha: 0.78),
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: gateOverlay,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BrandEmblem extends StatelessWidget {
  const _BrandEmblem({
    required this.isArabic,
    required this.textTheme,
  });

  final bool isArabic;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[
                AppColors.goldPrimary.withValues(alpha: 0.25),
                AppColors.hudPanelDark,
              ],
            ),
            border: Border.all(color: AppColors.goldPrimary, width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.goldPrimary.withValues(alpha: 0.28),
                blurRadius: 24,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            LucideIcons.crown,
            color: AppColors.goldBright,
            size: 40,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic ? 'ملوك المال' : 'Kings of Money',
          style: textTheme.displaySmall?.copyWith(
            color: AppColors.goldBright,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'KINGS OF MONEY',
          style: AppTypography.tabular(
            textTheme.labelMedium!.copyWith(
              color: AppColors.neonTechAccent,
              letterSpacing: 3.0,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProgressDock extends StatelessWidget {
  const _ProgressDock({
    required this.progress,
    required this.statusMessage,
    required this.stageIcon,
  });

  final double progress;
  final String statusMessage;
  final IconData stageIcon;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double animatedValue, Widget? _) {
        final int percent = (animatedValue * 100).round();

        return KomPanelCard(
          elevated: true,
          borderColor: AppColors.borderGoldDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    stageIcon,
                    size: 18,
                    color: AppColors.neonTechAccent,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      statusMessage,
                      style: textTheme.labelLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '$percent%',
                    style: AppTypography.counterLarge.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: AppRadii.pillRadius,
                child: SizedBox(
                  height: 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ColoredBox(
                        color: AppColors.bgNightSky.withValues(alpha: 0.9),
                      ),
                      FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: animatedValue,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: AppColors.goldActionGradient,
                            borderRadius: AppRadii.pillRadius,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
