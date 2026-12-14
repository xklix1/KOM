import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _MarchRadialAction {
  const _MarchRadialAction({
    required this.buttonKey,
    required this.label,
    required this.assetPath,
    required this.fallbackIcon,
    required this.accentColor,
    required this.enabled,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final String assetPath;
  final IconData fallbackIcon;
  final Color accentColor;
  final bool enabled;
  final VoidCallback onTap;
}

/// Conquerors-style floating radial action ring anchored around an active
/// World Map march: Recall, Target, March Speedup (25%/50%), and Troop Details.
class WorldMarchRadialOverlay extends ConsumerStatefulWidget {
  const WorldMarchRadialOverlay({
    required this.march,
    required this.isArabic,
    required this.isOwnMarch,
    required this.onDismiss,
    required this.onRecall,
    required this.onJumpToTarget,
    required this.onOpenTroopDetails,
    required this.onSpeedupCompleted,
    super.key,
  });

  final WorldMarch march;
  final bool isArabic;
  final bool isOwnMarch;
  final VoidCallback onDismiss;
  final VoidCallback onRecall;
  final VoidCallback onJumpToTarget;
  final VoidCallback onOpenTroopDetails;
  final VoidCallback onSpeedupCompleted;

  @override
  ConsumerState<WorldMarchRadialOverlay> createState() =>
      _WorldMarchRadialOverlayState();
}

class _WorldMarchRadialOverlayState
    extends ConsumerState<WorldMarchRadialOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scaleAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutBack,
    );
    _fadeAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOut,
    );
    _animCtrl.forward();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(covariant WorldMarchRadialOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.march.id != widget.march.id) {
      _animCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  String _formatHms(Duration d) {
    final int total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final int h = total ~/ 3600;
    final int m = (total % 3600) ~/ 60;
    final int s = total % 60;
    final String hh = h.toString().padLeft(2, '0');
    final String mm = m.toString().padLeft(2, '0');
    final String ss = s.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  Future<void> _openSpeedupDialog() async {
    final bool? didSpeedup = await WorldMarchSpeedupDialog.show(
      context,
      marchId: widget.march.id,
      isArabic: widget.isArabic,
    );
    if (didSpeedup == true && mounted) {
      widget.onSpeedupCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    // Resolve live march from controller so countdown & status update immediately
    // after a speedup or recall.
    final CombatState combatState = ref.watch(combatControllerProvider);
    WorldMarch liveMarch = widget.march;
    for (final WorldMarch m in combatState.activeMarches) {
      if (m.id == widget.march.id) {
        liveMarch = m;
        break;
      }
    }

    final bool canRecall = widget.isOwnMarch && liveMarch.canRecall;
    final bool canSpeedup =
        widget.isOwnMarch && (liveMarch.isMarching || liveMarch.isReturning);

    final Duration remaining = liveMarch.remainingAt(nowUtc);
    final String phaseLabel = liveMarch.isReturning
        ? (isArabic ? 'عودة' : 'Returning')
        : liveMarch.isGathering
            ? (isArabic ? 'جمع' : 'Gathering')
            : liveMarch.status == 'camping'
                ? (isArabic ? 'معسكر' : 'Camping')
                : (isArabic ? 'إرسال' : 'Marching');

    final int destX =
        liveMarch.isReturning ? liveMarch.origin.x : liveMarch.target.x;
    final int destY =
        liveMarch.isReturning ? liveMarch.origin.y : liveMarch.target.y;

    final List<_MarchRadialAction> actions = <_MarchRadialAction>[
      _MarchRadialAction(
        buttonKey: const Key('march_radial_speedup_btn'),
        label: isArabic ? 'تسريع' : 'Speed Up',
        assetPath: GameAssets.btnMarchSpeedup,
        fallbackIcon: LucideIcons.fastForward,
        accentColor: const Color(0xFF42C4FF),
        enabled: canSpeedup,
        onTap: () {
          unawaited(_openSpeedupDialog());
        },
      ),
      _MarchRadialAction(
        buttonKey: const Key('march_radial_target_btn'),
        label: isArabic ? 'هدف الحملة' : 'Target',
        assetPath: GameAssets.btnMarchTarget,
        fallbackIcon: LucideIcons.crosshair,
        accentColor: AppColors.goldBright,
        enabled: true,
        onTap: () {
          widget.onDismiss();
          widget.onJumpToTarget();
        },
      ),
      _MarchRadialAction(
        buttonKey: const Key('march_radial_recall_btn'),
        label: isArabic ? 'إستعادة' : 'Recall',
        assetPath: GameAssets.btnRecall,
        fallbackIcon: LucideIcons.undo2,
        accentColor: const Color(0xFFE0B45A),
        enabled: canRecall,
        onTap: () {
          widget.onDismiss();
          widget.onRecall();
        },
      ),
      _MarchRadialAction(
        buttonKey: const Key('march_radial_troops_btn'),
        label: isArabic ? 'تفاصيل القوات' : 'Troops',
        assetPath: GameAssets.btnMarchTroops,
        fallbackIcon: LucideIcons.shield,
        accentColor: const Color(0xFF66D9A5),
        enabled: true,
        onTap: () {
          widget.onDismiss();
          widget.onOpenTroopDetails();
        },
      ),
    ];

    const double overlaySize = 330.0;
    const double ringRadius = 104.0;
    const double centerX = overlaySize * 0.5;
    const double centerY = overlaySize * 0.50;
    // Four medallions distributed across the upper arc (matching Conquerors screenshot)
    const List<double> anglesDeg = <double>[-162, -112, -68, -18];

    return GestureDetector(
      key: const Key('world_march_radial_backdrop'),
      behavior: HitTestBehavior.translucent,
      onTap: widget.onDismiss,
      child: Center(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            child: SizedBox(
              key: const Key('world_march_radial_overlay'),
              width: overlaySize,
              height: overlaySize,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: <Widget>[
                  const IgnorePointer(
                    child: CustomPaint(
                      size: Size(overlaySize, overlaySize),
                      painter: _MarchOrbitRingPainter(
                        center: Offset(centerX, centerY),
                        radius: ringRadius,
                      ),
                    ),
                  ),
                  for (int i = 0; i < actions.length; i++)
                    _buildPositionedAction(
                      center: const Offset(centerX, centerY),
                      radius: ringRadius,
                      angleDeg: anglesDeg[i],
                      action: actions[i],
                    ),
                  // Bottom Conquerors-style march status + quick speedup bar
                  Positioned(
                    top: centerY + 52.0,
                    child: GestureDetector(
                      onTap: () {},
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 256),
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE8131720),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.goldBright.withValues(alpha: 0.72),
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              liveMarch.ownerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  '$phaseLabel ${_formatHms(remaining)}',
                                  style: AppTypography.tabular(
                                    Theme.of(context)
                                        .textTheme
                                        .labelSmall!
                                        .copyWith(
                                          color: const Color(0xFF7BE88C),
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                                if (canSpeedup) ...<Widget>[
                                  const SizedBox(width: 8),
                                  InkWell(
                                    key: const Key('march_radial_quick_ff_btn'),
                                    onTap: () => unawaited(_openSpeedupDialog()),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding:
                                          const EdgeInsetsDirectional.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: <Color>[
                                            Color(0xFF1E88E5),
                                            Color(0xFF1565C0),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: const Color(0xFF90CAF9),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: const Icon(
                                        LucideIcons.fastForward,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isArabic
                                  ? 'إلى: X:$destX Y:$destY'
                                  : 'To: X:$destX Y:$destY',
                              style: AppTypography.tabular(
                                Theme.of(context)
                                    .textTheme
                                    .labelSmall!
                                    .copyWith(
                                      color: AppColors.textSecondary,
                                      fontSize: 10.5,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionedAction({
    required Offset center,
    required double radius,
    required double angleDeg,
    required _MarchRadialAction action,
  }) {
    final double rad = angleDeg * math.pi / 180.0;
    const double itemW = 82.0;
    const double itemH = 74.0;
    final double left = center.dx + math.cos(rad) * radius - itemW * 0.5;
    final double top = center.dy + math.sin(rad) * radius - itemH * 0.5;

    return Positioned(
      left: left,
      top: top,
      width: itemW,
      height: itemH,
      child: Opacity(
        opacity: action.enabled ? 1.0 : 0.42,
        child: GestureDetector(
          key: action.buttonKey,
          onTap: action.enabled ? action.onTap : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: <Color>[
                      Color(0xFF2B241A),
                      Color(0xFF14120F),
                    ],
                  ),
                  border: Border.all(
                    color: action.enabled
                        ? action.accentColor
                        : Colors.white24,
                    width: 2.0,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.65),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    action.assetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (
                      BuildContext _,
                      Object _,
                      StackTrace? _,
                    ) =>
                        Icon(
                      action.fallbackIcon,
                      size: 22,
                      color: action.accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xDC11151E),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppColors.goldBright.withValues(alpha: 0.35),
                    width: 0.7,
                  ),
                ),
                child: Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarchOrbitRingPainter extends CustomPainter {
  const _MarchOrbitRingPainter({
    required this.center,
    required this.radius,
  });

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint outerPaint = Paint()
      ..color = AppColors.goldBright.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, radius, outerPaint);

    final Paint innerPaint = Paint()
      ..color = const Color(0xFF7BE88C).withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius * 0.42, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _MarchOrbitRingPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}

/// Conquerors-style March Speedup dialog letting the player apply 25% or 50%
/// March Speedup items from the Bag, or buy & apply directly with Gold Bullion.
class WorldMarchSpeedupDialog extends ConsumerStatefulWidget {
  const WorldMarchSpeedupDialog({
    required this.marchId,
    required this.isArabic,
    super.key,
  });

  final String marchId;
  final bool isArabic;

  static Future<bool?> show(
    BuildContext context, {
    required String marchId,
    required bool isArabic,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (BuildContext _) => WorldMarchSpeedupDialog(
        marchId: marchId,
        isArabic: isArabic,
      ),
    );
  }

  @override
  ConsumerState<WorldMarchSpeedupDialog> createState() =>
      _WorldMarchSpeedupDialogState();
}

class _WorldMarchSpeedupDialogState
    extends ConsumerState<WorldMarchSpeedupDialog> {
  Timer? _tickTimer;
  bool _isSubmitting = false;
  bool _usedAny = false;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  String _formatHms(Duration d) {
    final int total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final int h = total ~/ 3600;
    final int m = (total % 3600) ~/ 60;
    final int s = total % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  Future<void> _applySpeedup({
    required String itemKey,
    required bool buyWithBullion,
  }) async {
    if (_isSubmitting) {
      return;
    }
    setState(() => _isSubmitting = true);
    final bool ok = await ref
        .read(combatControllerProvider.notifier)
        .speedupMarch(
          marchId: widget.marchId,
          itemKey: itemKey,
          buyWithBullion: buyWithBullion,
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _isSubmitting = false;
      if (ok) {
        _usedAny = true;
      }
    });
    if (ok) {
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
    } else {
      final String? err = ref.read(combatControllerProvider).errorMessage;
      if (err != null && err.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final CombatState combatState = ref.watch(combatControllerProvider);
    final bagState = ref.watch(bagControllerProvider);
    final int qty25 = bagState.quantityOf('march_speedup_25');
    final int qty50 = bagState.quantityOf('march_speedup_50');
    final int bullion = ref.watch(hqControllerProvider).profile?.bullion ??
        ref.watch(bootControllerProvider).playerProfile?.bullion ??
        combatState.profile?.bullion ??
        0;

    WorldMarch? march;
    for (final WorldMarch m in combatState.activeMarches) {
      if (m.id == widget.marchId) {
        march = m;
        break;
      }
    }

    final Duration remaining =
        march != null ? march.remainingAt(nowUtc) : Duration.zero;
    final bool canSpeed =
        march != null && (march.isMarching || march.isReturning) &&
            remaining.inSeconds > 1;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        key: const Key('world_march_speedup_dialog'),
        constraints: const BoxConstraints(maxWidth: 380),
        padding: const EdgeInsetsDirectional.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF1B202C),
              Color(0xFF10141D),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.goldBright.withValues(alpha: 0.72),
            width: 1.4,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Image.asset(
                  GameAssets.btnMarchSpeedup,
                  width: 28,
                  height: 28,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const Icon(
                    LucideIcons.fastForward,
                    color: AppColors.goldBright,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isArabic ? 'تسريع المسيرة' : 'March Speedup',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(_usedAny),
                  icon: const Icon(
                    LucideIcons.x,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.goldBright.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isArabic ? 'الوقت المتبقي للوصول' : 'Remaining Travel Time',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  Text(
                    canSpeed
                        ? _formatHms(remaining)
                        : (isArabic ? 'وصلت القوات' : 'Arrived'),
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: const Color(0xFF7BE88C),
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildSpeedupRow(
              context: context,
              itemKey: 'march_speedup_25',
              title: isArabic ? 'تسريع مسيرة 25%' : '25% March Speedup',
              subtitle: isArabic
                  ? 'يقلص الوقت المتبقي للمسيرة بمقدار الربع'
                  : 'Cuts remaining march time by 25%',
              assetPath: GameAssets.bagItemAsset('march_speedup_25')!,
              ownedQty: qty25,
              bullionPrice: 20,
              userBullion: bullion,
              accentColor: const Color(0xFF42C4FF),
              enabled: canSpeed && !_isSubmitting,
              isArabic: isArabic,
            ),
            const SizedBox(height: 10),
            _buildSpeedupRow(
              context: context,
              itemKey: 'march_speedup_50',
              title: isArabic ? 'تسريع مسيرة 50%' : '50% March Speedup',
              subtitle: isArabic
                  ? 'يقلص الوقت المتبقي للمسيرة إلى النصف'
                  : 'Cuts remaining march time in half (50%)',
              assetPath: GameAssets.bagItemAsset('march_speedup_50')!,
              ownedQty: qty50,
              bullionPrice: 45,
              userBullion: bullion,
              accentColor: AppColors.goldBright,
              enabled: canSpeed && !_isSubmitting,
              isArabic: isArabic,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeedupRow({
    required BuildContext context,
    required String itemKey,
    required String title,
    required String subtitle,
    required String assetPath,
    required int ownedQty,
    required int bullionPrice,
    required int userBullion,
    required Color accentColor,
    required bool enabled,
    required bool isArabic,
  }) {
    final bool hasItem = ownedQty > 0;
    final bool canAffordBullion = userBullion >= bullionPrice;
    final bool buttonEnabled = enabled && (hasItem || canAffordBullion);

    return Container(
      padding: const EdgeInsetsDirectional.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF161B26),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              assetPath,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                  Container(
                width: 48,
                height: 48,
                color: accentColor.withValues(alpha: 0.2),
                child: Icon(LucideIcons.fastForward, color: accentColor),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'x$ownedQty',
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: hasItem
                                  ? const Color(0xFF7BE88C)
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            key: Key('march_speedup_apply_$itemKey'),
            onPressed: buttonEnabled
                ? () => unawaited(
                      _applySpeedup(
                        itemKey: itemKey,
                        buyWithBullion: !hasItem,
                      ),
                    )
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  hasItem ? const Color(0xFF1F7A4C) : const Color(0xFFB3842D),
              foregroundColor: Colors.white,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              minimumSize: const Size(74, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              hasItem
                  ? (isArabic ? 'استخدام' : 'Use')
                  : (isArabic ? '$bullionPrice سبيكة' : '$bullionPrice Gold'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
