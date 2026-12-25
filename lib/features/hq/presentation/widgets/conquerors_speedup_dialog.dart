import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/events/application/events_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _SpeedupItemSpec {
  const _SpeedupItemSpec({
    required this.itemKey,
    required this.seconds,
    required this.shortLabelAr,
    required this.shortLabelEn,
    required this.nameAr,
    required this.nameEn,
    required this.rarityColor,
  });

  final String itemKey;
  final int seconds;
  final String shortLabelAr;
  final String shortLabelEn;
  final String nameAr;
  final String nameEn;
  final Color rarityColor;
}

const List<_SpeedupItemSpec> _kSpeedupSpecs = <_SpeedupItemSpec>[
  _SpeedupItemSpec(
    itemKey: 'speedup_5m',
    seconds: 300,
    shortLabelAr: '5د',
    shortLabelEn: '5m',
    nameAr: 'تسريع 5 دقائق',
    nameEn: '5m Speedup',
    rarityColor: Color(0xFF64748B),
  ),
  _SpeedupItemSpec(
    itemKey: 'speedup_15m',
    seconds: 900,
    shortLabelAr: '15د',
    shortLabelEn: '15m',
    nameAr: 'تسريع 15 دقيقة',
    nameEn: '15m Speedup',
    rarityColor: AppColors.neonTechAccent,
  ),
  _SpeedupItemSpec(
    itemKey: 'speedup_60m',
    seconds: 3600,
    shortLabelAr: '1س',
    shortLabelEn: '1h',
    nameAr: 'تسريع ساعة',
    nameEn: '1h Speedup',
    rarityColor: Color(0xFFB36BFF),
  ),
  _SpeedupItemSpec(
    itemKey: 'speedup_3h',
    seconds: 10800,
    shortLabelAr: '3س',
    shortLabelEn: '3h',
    nameAr: 'تسريع 3 ساعات',
    nameEn: '3h Speedup',
    rarityColor: Color(0xFFB36BFF),
  ),
  _SpeedupItemSpec(
    itemKey: 'speedup_8h',
    seconds: 28800,
    shortLabelAr: '8س',
    shortLabelEn: '8h',
    nameAr: 'تسريع 8 ساعات',
    nameEn: '8h Speedup',
    rarityColor: AppColors.goldBright,
  ),
];

List<_SpeedupItemSpec> _specsForTarget(String targetType) {
  final String clean = targetType.trim().toLowerCase();
  final ({String prefix, String tagAr, String tagEn, Color color})? spec =
      switch (clean) {
    'building' => (
        prefix: 'speedup_build',
        tagAr: 'بناء',
        tagEn: 'Build',
        color: AppColors.goldBright,
      ),
    'research' || 'science' => (
        prefix: 'speedup_research',
        tagAr: 'أبحاث',
        tagEn: 'Tech',
        color: AppColors.neonTechAccent,
      ),
    'training' => (
        prefix: 'speedup_train',
        tagAr: 'تجنيد',
        tagEn: 'Train',
        color: AppColors.statusDanger,
      ),
    'healing' => (
        prefix: 'speedup_heal',
        tagAr: 'علاج',
        tagEn: 'Heal',
        color: AppColors.statusSuccess,
      ),
    _ => null,
  };
  if (spec == null) {
    return _kSpeedupSpecs;
  }
  return <_SpeedupItemSpec>[
    _SpeedupItemSpec(
      itemKey: '${spec.prefix}_15m',
      seconds: 900,
      shortLabelAr: '${spec.tagAr} 15د',
      shortLabelEn: '${spec.tagEn} 15m',
      nameAr: 'مسرّع ${spec.tagAr} 15 دقيقة',
      nameEn: '15m ${spec.tagEn} Speedup',
      rarityColor: spec.color,
    ),
    _SpeedupItemSpec(
      itemKey: '${spec.prefix}_60m',
      seconds: 3600,
      shortLabelAr: '${spec.tagAr} 1س',
      shortLabelEn: '${spec.tagEn} 1h',
      nameAr: 'مسرّع ${spec.tagAr} 1 ساعة',
      nameEn: '1h ${spec.tagEn} Speedup',
      rarityColor: spec.color,
    ),
    _SpeedupItemSpec(
      itemKey: '${spec.prefix}_3h',
      seconds: 10800,
      shortLabelAr: '${spec.tagAr} 3س',
      shortLabelEn: '${spec.tagEn} 3h',
      nameAr: 'مسرّع ${spec.tagAr} 3 ساعات',
      nameEn: '3h ${spec.tagEn} Speedup',
      rarityColor: spec.color,
    ),
    ..._kSpeedupSpecs,
  ];
}

/// Conquerors-style Speedup by Items & Bullion modal dialog:
/// - Live countdown header (`الإستكمال بعد HH:MM:SS`)
/// - Horizontal selectable cards of speedup items with real PNG icons & owned counts
/// - Quantity slider with `- / +` buttons & live total speedup time readout
/// - Action buttons: `إستخدام` (use selected), `استخدم الكل` (finish/max), `تسريع بالذهب`
class ConquerorsSpeedupDialog extends ConsumerStatefulWidget {
  const ConquerorsSpeedupDialog({
    required this.titleAr,
    required this.titleEn,
    required this.targetType,
    required this.targetKey,
    required this.endsAtUtc,
    required this.bullionCost,
    required this.onInstantBullionSpeedup,
    super.key,
  });

  final String titleAr;
  final String titleEn;
  final String targetType; // 'building' | 'research' | 'training' | 'healing'
  final String targetKey;
  final DateTime endsAtUtc;
  final int bullionCost;
  final Future<bool> Function() onInstantBullionSpeedup;

  static Future<void> show(
    BuildContext context, {
    required String titleAr,
    required String titleEn,
    required String targetType,
    required String targetKey,
    required DateTime endsAtUtc,
    required int bullionCost,
    required Future<bool> Function() onInstantBullionSpeedup,
  }) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext _) => ConquerorsSpeedupDialog(
        titleAr: titleAr,
        titleEn: titleEn,
        targetType: targetType,
        targetKey: targetKey,
        endsAtUtc: endsAtUtc,
        bullionCost: bullionCost,
        onInstantBullionSpeedup: onInstantBullionSpeedup,
      ),
    );
  }

  @override
  ConsumerState<ConquerorsSpeedupDialog> createState() =>
      _ConquerorsSpeedupDialogState();
}

class _ConquerorsSpeedupDialogState
    extends ConsumerState<ConquerorsSpeedupDialog> {
  Timer? _ticker;
  String _selectedItemKey = 'speedup_15m';
  int _selectedQty = 1;
  bool _isSubmitting = false;
  late DateTime _effectiveEndsAtUtc;

  @override
  void initState() {
    super.initState();
    _effectiveEndsAtUtc = widget.endsAtUtc;
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final BagState bag = ref.read(bagControllerProvider);
      for (final _SpeedupItemSpec spec in _kSpeedupSpecs) {
        if (bag.quantityOf(spec.itemKey) > 0) {
          setState(() {
            _selectedItemKey = spec.itemKey;
            _selectedQty = 1;
          });
          break;
        }
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatHms(Duration d) {
    final int secs = d.inSeconds < 0 ? 0 : d.inSeconds;
    final int h = secs ~/ 3600;
    final int m = (secs % 3600) ~/ 60;
    final int s = secs % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  Future<void> _applyItemSpeedup({
    required _SpeedupItemSpec spec,
    required int qty,
    required bool isArabic,
  }) async {
    if (_isSubmitting || qty <= 0) {
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final bool ok = await ref
          .read(eventsControllerProvider.notifier)
          .speedupWithItems(
            targetType: widget.targetType,
            targetKey: widget.targetKey,
            itemKey: spec.itemKey,
            quantity: qty,
          );
      if (ok && mounted) {
        _effectiveEndsAtUtc = _effectiveEndsAtUtc.subtract(
          Duration(seconds: spec.seconds * qty),
        );
        unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
        unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
        unawaited(
          ref.read(combatControllerProvider.notifier).refreshCombat(),
        );
        unawaited(ref.read(scienceControllerProvider.notifier).syncNow());

        final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
        if (!_effectiveEndsAtUtc.isAfter(nowUtc)) {
          Navigator.of(context).pop();
        } else {
          setState(() {
            _selectedQty = 1;
          });
        }
      } else if (!ok && mounted) {
        final String? err = ref.read(eventsControllerProvider).errorMessage;
        if (err != null && err.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err)),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final BagState bagState = ref.watch(bagControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final Duration remaining = _effectiveEndsAtUtc.difference(nowUtc);
    final int remainingSecs = math.max(0, remaining.inSeconds);

    final List<_SpeedupItemSpec> visibleSpecs =
        _specsForTarget(widget.targetType);
    final _SpeedupItemSpec activeSpec = visibleSpecs.firstWhere(
      (_SpeedupItemSpec s) => s.itemKey == _selectedItemKey,
      orElse: () => visibleSpecs.first,
    );
    final int owned = bagState.quantityOf(activeSpec.itemKey);
    final int maxUsable = owned > 0 ? owned : 1;
    final int clampedQty = owned > 0 ? _selectedQty.clamp(1, owned) : 0;
    final int neededToFinish = activeSpec.seconds > 0
        ? (remainingSecs / activeSpec.seconds).ceil().clamp(1, 999)
        : 1;
    final int useAllQty = math.min(owned, neededToFinish);
    final Duration selectedTotalSpeedup =
        Duration(seconds: activeSpec.seconds * clampedQty);

    return Dialog(
      key: const Key('conquerors_speedup_dialog'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: AaaPopupFrame(
        title: isArabic ? widget.titleAr : widget.titleEn,
        leadingIcon: LucideIcons.zap,
        maxWidth: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Remaining Countdown Banner
              Center(
                child: RichText(
                  text: TextSpan(
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                    children: <InlineSpan>[
                      TextSpan(
                        text: isArabic
                            ? 'الإستكمال بعد  '
                            : 'Completes in  ',
                      ),
                      TextSpan(
                        text: _formatHms(remaining),
                        style: AppTypography.tabular(
                          const TextStyle(
                            color: AppColors.statusSuccess,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Horizontal Speedup Item Cards (with actual Bag PNG art)
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: visibleSpecs.length,
                  separatorBuilder: (BuildContext _, int _) =>
                      const SizedBox(width: 8),
                  itemBuilder: (BuildContext _, int index) {
                    final _SpeedupItemSpec spec = visibleSpecs[index];
                    final int count = bagState.quantityOf(spec.itemKey);
                    final bool selected = spec.itemKey == _selectedItemKey;
                    final String assetPath =
                        GameAssets.bagItemAsset(spec.itemKey) ??
                            GameAssets.btnSpeedupItems;

                    return GestureDetector(
                      key: Key('speedup_card_${spec.itemKey}'),
                      onTap: () {
                        setState(() {
                          _selectedItemKey = spec.itemKey;
                          _selectedQty = 1;
                        });
                      },
                      child: Opacity(
                        opacity: count > 0 ? 1.0 : 0.45,
                        child: Container(
                          width: 78,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF332919)
                                : const Color(0xFF15120E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? AppColors.goldBright
                                  : spec.rarityColor.withValues(alpha: 0.65),
                              width: selected ? 2.0 : 1.1,
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  isArabic
                                      ? spec.shortLabelAr
                                      : spec.shortLabelEn,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: spec.rarityColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Image.asset(
                                    assetPath,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '×$count',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Quantity Slider Row (- [Slider] + [qty / owned])
              Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('speedup_qty_minus'),
                    onPressed: owned > 0 && clampedQty > 1
                        ? () => setState(() => _selectedQty = clampedQty - 1)
                        : null,
                    icon: const Icon(LucideIcons.minus, size: 18),
                  ),
                  Expanded(
                    child: Slider(
                      value: clampedQty.toDouble().clamp(
                            0.0,
                            maxUsable.toDouble(),
                          ),
                      min: owned > 0 ? 1.0 : 0.0,
                      max: maxUsable.toDouble(),
                      divisions: owned > 1 ? owned - 1 : 1,
                      activeColor: AppColors.goldBright,
                      onChanged: owned > 0
                          ? (double v) =>
                              setState(() => _selectedQty = v.round())
                          : null,
                    ),
                  ),
                  IconButton(
                    key: const Key('speedup_qty_plus'),
                    onPressed: owned > 0 && clampedQty < owned
                        ? () => setState(() => _selectedQty = clampedQty + 1)
                        : null,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF120F0B),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF4A3D28)),
                    ),
                    child: Text(
                      '$clampedQty / $owned',
                      style: AppTypography.tabular(
                        const TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              Center(
                child: Text(
                  isArabic
                      ? 'إجمالي وقت التسريع: ${_formatHms(selectedTotalSpeedup)}'
                      : 'Total Speedup: ${_formatHms(selectedTotalSpeedup)}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: const Color(0xFFD5C4A1),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(height: 14),

              // Primary Row: إستخدام  |  تسريع بالذهب
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomPrimaryButton(
                      key: const Key('speedup_use_selected_button'),
                      label: isArabic ? 'إستخدام' : 'Use',
                      isExpanded: true,
                      onPressed: (!_isSubmitting && owned > 0 && clampedQty > 0)
                          ? () => _applyItemSpeedup(
                                spec: activeSpec,
                                qty: clampedQty,
                                isArabic: isArabic,
                              )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: KomSecondaryButton(
                      key: const Key('speedup_gold_button'),
                      label: widget.bullionCost == 0
                          ? (isArabic ? 'إنهاء مجاني' : 'Free Finish')
                          : (isArabic
                              ? 'بالذهب (${widget.bullionCost})'
                              : 'Gold (${widget.bullionCost})'),
                      isExpanded: true,
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              setState(() => _isSubmitting = true);
                              try {
                                final bool done =
                                    await widget.onInstantBullionSpeedup();
                                if (done && context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _isSubmitting = false);
                                }
                              }
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Secondary Full-Width Button: استخدم الكل
              KomAccentButton(
                key: const Key('speedup_use_all_button'),
                label: isArabic
                    ? 'استخدم الكل (${useAllQty > 0 ? '×$useAllQty' : '0'})'
                    : 'Use All (${useAllQty > 0 ? 'x$useAllQty' : '0'})',
                isExpanded: true,
                onPressed: (!_isSubmitting && useAllQty > 0)
                    ? () => _applyItemSpeedup(
                          spec: activeSpec,
                          qty: useAllQty,
                          isArabic: isArabic,
                        )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
