import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/boot/domain/boot_models.dart';

const List<Shadow> _kStrongStrokeShadows = <Shadow>[
  Shadow(color: Color(0xE6050810), blurRadius: 4, offset: Offset(0, 1)),
  Shadow(color: Color(0xCC050810), blurRadius: 8, offset: Offset(0, 0)),
  Shadow(color: Color(0xB3050810), blurRadius: 2, offset: Offset(1, 1)),
];

/// Top utility HUD matching classic SLG loading screens:
/// support report shield on top-left and live version metrics on top-right.
class BootTopUtilityBar extends StatelessWidget {
  const BootTopUtilityBar({
    required this.state,
    required this.isArabic,
    required this.onRetry,
    super.key,
  });

  final BootState state;
  final bool isArabic;
  final VoidCallback onRetry;

  String _resolveServerVersion() {
    final SystemSettings? settings = state.systemSettings;
    if (settings == null) {
      return state.appVersion ?? '1.0.0';
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? settings.iosLatestVersion
        : settings.androidLatestVersion;
  }

  Future<void> _showDiagnosticsDialog(BuildContext context) async {
    final String appVer = state.appVersion ?? '1.0.0';
    final String serverVer = _resolveServerVersion();
    final String assetsVer = state.syncedConfigVersion ?? '1.0.0';
    final String devId = state.deviceId ?? 'initializing';
    final String statusText =
        isArabic ? state.statusMessageAr : state.statusMessageEn;

    final String reportPayload = 'KOM Diagnostics\n'
        'App: $appVer | Server: $serverVer | Assets: $assetsVer\n'
        'Stage: ${state.stage.name} (${state.percent}%)\n'
        'Status: $statusText\n'
        'Offline: ${state.isOffline}\n'
        'Device: $devId'
        '${state.errorDetails != null ? '\nError: ${state.errorDetails}' : ''}';

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelDark,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.cardRadius,
            side: BorderSide(color: AppColors.borderGoldDark, width: 1.4),
          ),
          title: Row(
            children: <Widget>[
              Image.asset(
                'assets/images/boot/boot_report_badge.png',
                width: 28,
                height: 32,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.help_outline,
                  color: AppColors.goldBright,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'تشخيص الاتصال والدعم' : 'Connection Diagnostics',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                      ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _DiagRow(
                label: isArabic ? 'الحالة الحالية' : 'Current Stage',
                value: '$statusText (${state.percent}%)',
              ),
              const SizedBox(height: AppSpacing.xs),
              _DiagRow(
                label: isArabic ? 'النسخة الحالية' : 'App Version',
                value: appVer,
              ),
              const SizedBox(height: AppSpacing.xs),
              _DiagRow(
                label: isArabic ? 'نسخة الخادم' : 'Server Version',
                value: serverVer,
              ),
              const SizedBox(height: AppSpacing.xs),
              _DiagRow(
                label: isArabic ? 'نسخة الموارد' : 'Assets Version',
                value: assetsVer,
              ),
              const SizedBox(height: AppSpacing.xs),
              _DiagRow(
                label: isArabic ? 'معرف الجهاز' : 'Device ID',
                value: devId,
              ),
              if (state.errorDetails != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                _DiagRow(
                  label: isArabic ? 'تفاصيل الخطأ' : 'Details',
                  value: state.errorDetails!,
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: reportPayload));
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: Text(isArabic ? 'نسخ التقرير' : 'Copy Report'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                onRetry();
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.goldPrimary,
                foregroundColor: AppColors.bgNightSky,
              ),
              child: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String appVer = state.appVersion ?? '1.0.0';
    final String serverVer = _resolveServerVersion();
    final String assetsVer = state.syncedConfigVersion ?? '1.0.0';
    final TextStyle versionStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: const Color(0xFFFDF8EA),
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      height: 1.35,
      shadows: _kStrongStrokeShadows,
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('boot_report_problem_button'),
              borderRadius: AppRadii.cardRadius,
              onTap: () => _showDiagnosticsDialog(context),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Image.asset(
                      'assets/images/boot/boot_report_badge.png',
                      width: 44,
                      height: 50,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.help_outline,
                        color: AppColors.goldBright,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isArabic ? 'بلّغ عن مشكلة' : 'Report',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFFDF8EA),
                            fontWeight: FontWeight.w700,
                            fontSize: 10.5,
                            letterSpacing: 0,
                            shadows: _kStrongStrokeShadows,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  isArabic ? 'النسخة الحالية: $appVer' : 'Version: $appVer',
                  style: AppTypography.tabular(versionStyle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  isArabic ? 'نسخة الخادم: $serverVer' : 'Server: $serverVer',
                  style: AppTypography.tabular(versionStyle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  isArabic ? 'نسخة الموارد: $assetsVer' : 'Assets: $assetsVer',
                  style: AppTypography.tabular(versionStyle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 3D rendered Arabic/English title emblem hovering over the sky area of the key art.
class BootLogoEmblem extends StatelessWidget {
  const BootLogoEmblem({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    final double logoW = (screenSize.width * 0.78).clamp(220.0, 340.0);
    final double logoMaxH = (screenSize.height * 0.25).clamp(110.0, 210.0);

    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // Soft dark-gold aura behind the title so champagne-gold 3D bevels pop over sky.
          Container(
            width: logoW * 0.92,
            height: logoMaxH * 0.85,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(140),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF0A0E17).withValues(alpha: 0.45),
                  blurRadius: 42,
                  spreadRadius: 8,
                ),
                BoxShadow(
                  color: AppColors.goldPrimary.withValues(alpha: 0.22),
                  blurRadius: 34,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: logoW,
              maxHeight: logoMaxH,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ShaderMask(
                  shaderCallback: (Rect bounds) => const LinearGradient(
                    colors: <Color>[
                      Color(0xFFFFF6CC),
                      Color(0xFFF5C754),
                      Color(0xFFC58A1E),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ).createShader(bounds),
                  child: Text(
                    isArabic ? 'إمبراطورية العرب' : 'Arab Empire',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          height: 1.12,
                          shadows: _kStrongStrokeShadows,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 1.5,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            Colors.transparent,
                            Color(0xFFF5C754),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'ARAB EMPIRE',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(
                              color: AppColors.goldBright,
                              letterSpacing: 4.0,
                              fontWeight: FontWeight.w900,
                              shadows: _kStrongStrokeShadows,
                            ),
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 1.5,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            Color(0xFFF5C754),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Frameless golden metallic loading bar with percentage and sweeping shimmer.
class BootCinematicProgressDock extends StatefulWidget {
  const BootCinematicProgressDock({
    required this.progress,
    required this.statusMessage,
    super.key,
  });

  final double progress;
  final String statusMessage;

  @override
  State<BootCinematicProgressDock> createState() =>
      _BootCinematicProgressDockState();
}

class _BootCinematicProgressDockState extends State<BootCinematicProgressDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: widget.progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double animatedValue, Widget? _) {
        final int percent = (animatedValue * 100).round();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.statusMessage,
              style: textTheme.labelMedium?.copyWith(
                color: const Color(0xFFE7DFCA),
                shadows: _kStrongStrokeShadows,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xD9080B13),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color: const Color(0xFF9C7622),
                      width: 1.0,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.72),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(1),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: animatedValue,
                          child: AnimatedBuilder(
                            animation: _shimmerController,
                            builder: (BuildContext context, Widget? _) {
                              final double s = _shimmerController.value;
                              return Stack(
                                fit: StackFit.expand,
                                children: <Widget>[
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: <Color>[
                                          Color(0xFFFFEEAA),
                                          Color(0xFFF0BE45),
                                          Color(0xFFA67312),
                                        ],
                                      ),
                                    ),
                                  ),
                                  FractionallySizedBox(
                                    alignment: Alignment(-1.5 + (s * 3.0), 0),
                                    widthFactor: 0.28,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: <Color>[
                                            Colors.white.withValues(alpha: 0.0),
                                            Colors.white.withValues(alpha: 0.48),
                                            Colors.white.withValues(alpha: 0.0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: -22,
                  child: Text(
                    '$percent%',
                    style: AppTypography.tabular(
                      textTheme.titleMedium!.copyWith(
                        color: const Color(0xFFFFF6DC),
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        shadows: _kStrongStrokeShadows,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _DiagRow extends StatelessWidget {
  const _DiagRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
          ),
        ),
      ],
    );
  }
}
