import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/boot/presentation/widgets/ban_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/boot_cinematic_backdrop.dart';
import 'package:kom/features/boot/presentation/widgets/boot_cinematic_hud.dart';
import 'package:kom/features/boot/presentation/widgets/boot_error_panel.dart';
import 'package:kom/features/boot/presentation/widgets/boot_tips_ticker.dart';
import 'package:kom/features/boot/presentation/widgets/maintenance_gate_dialog.dart';
import 'package:kom/features/boot/presentation/widgets/update_gate_dialog.dart';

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
    final BootController controller = ref.read(bootControllerProvider.notifier);
    final Widget? gateOverlay = _buildGateOverlay(
      state: state,
      isArabic: isArabic,
    );

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const BootCinematicBackdrop(),
          SafeArea(
            child: Column(
              children: <Widget>[
                if (state.isOffline) const KomOfflineBanner(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: <Widget>[
                        BootTopUtilityBar(
                          state: state,
                          isArabic: isArabic,
                          onRetry: controller.retryBoot,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        BootLogoEmblem(isArabic: isArabic),
                        const Spacer(),
                        BootCinematicProgressDock(
                          progress: state.progress,
                          statusMessage: isArabic
                              ? state.statusMessageAr
                              : state.statusMessageEn,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        BootTipsTicker(isArabic: isArabic, frameless: true),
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
