import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _BuffOption {
  const _BuffOption({
    required this.itemKey,
    required this.labelAr,
    required this.labelEn,
    required this.bullionCost,
  });

  final String itemKey;
  final String labelAr;
  final String labelEn;
  final int bullionCost;
}

class _BuffCategory {
  const _BuffCategory({
    required this.key,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
    required this.icon,
    required this.accent,
    required this.options,
  });

  final String key;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
  final IconData icon;
  final Color accent;
  final List<_BuffOption> options;

  String get assetPath => 'assets/images/ui/buff_cat_$key.png';
}

const List<_BuffCategory> _kCastleBuffCategories = <_BuffCategory>[
  _BuffCategory(
    key: 'recall_all',
    titleAr: 'إسترجاع القوات',
    titleEn: 'Recall Forces',
    descAr: 'إعادة جميع قوات الحملات فوراً',
    descEn: 'Instantly recall all active marches back to the city',
    icon: LucideIcons.undo2,
    accent: Color(0xFFF59E0B),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'recall_all_marches',
        labelAr: 'إسترجاع جميع الحملات فوراً',
        labelEn: 'Recall All Active Marches',
        bullionCost: 400,
      ),
    ],
  ),
  _BuffCategory(
    key: 'shield',
    titleAr: 'الدرع',
    titleEn: 'Peace Shield',
    descAr: 'يجعل القلعة في حالة سلام، خلال هذه الفترة لا يمكن أن تتعرض للهجوم من الآخرين',
    descEn: 'Protects your city from all enemy attacks during the shield duration',
    icon: LucideIcons.shieldCheck,
    accent: Color(0xFF38BDF8),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'peace_shield_8h',
        labelAr: 'درع سلام 8 ساعات',
        labelEn: '8h Peace Shield',
        bullionCost: 250,
      ),
      _BuffOption(
        itemKey: 'peace_shield_24h',
        labelAr: 'درع سلام 24 ساعة',
        labelEn: '24h Peace Shield',
        bullionCost: 600,
      ),
      _BuffOption(
        itemKey: 'peace_shield_72h',
        labelAr: 'درع سلام 3 أيام',
        labelEn: '3-Day Peace Shield',
        bullionCost: 1500,
      ),
    ],
  ),
  _BuffCategory(
    key: 'attack_boost',
    titleAr: 'تعزيز الهجوم',
    titleEn: 'Attack Boost',
    descAr: 'يعزز القوات ويرفع من القوة الهجومية الكاملة لجميع القوات',
    descEn: 'Increases combat attack power for all your troops',
    icon: LucideIcons.sword,
    accent: Color(0xFFEF4444),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'attack_boost_15_12h',
        labelAr: 'تعزيز هجوم +15% (12 ساعة)',
        labelEn: 'Attack +15% (12h)',
        bullionCost: 200,
      ),
      _BuffOption(
        itemKey: 'attack_boost_25_24h',
        labelAr: 'تعزيز هجوم +25% (24 ساعة)',
        labelEn: 'Attack +25% (24h)',
        bullionCost: 450,
      ),
    ],
  ),
  _BuffCategory(
    key: 'defense_boost',
    titleAr: 'تعزيز الدفاع',
    titleEn: 'Defense Boost',
    descAr: 'يرفع من صلابة ودفاع جميع القوات في المعارك والحامية',
    descEn: 'Increases combat defense for all defending and marching troops',
    icon: LucideIcons.shield,
    accent: Color(0xFF60A5FA),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'defense_boost_15_12h',
        labelAr: 'تعزيز دفاع +15% (12 ساعة)',
        labelEn: 'Defense +15% (12h)',
        bullionCost: 200,
      ),
      _BuffOption(
        itemKey: 'defense_boost_25_24h',
        labelAr: 'تعزيز دفاع +25% (24 ساعة)',
        labelEn: 'Defense +25% (24h)',
        bullionCost: 450,
      ),
    ],
  ),
  _BuffCategory(
    key: 'march_size',
    titleAr: 'توسعة القوات',
    titleEn: 'March Expansion',
    descAr: 'ترفع من الحد الأقصى للجنود المرافقة بجميع الحملات',
    descEn: 'Increases maximum troop capacity across all marches',
    icon: LucideIcons.users,
    accent: Color(0xFFEAB308),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'march_size_25_1h',
        labelAr: 'توسعة القوات +25% (ساعة واحدة)',
        labelEn: 'March Size +25% (1h)',
        bullionCost: 300,
      ),
      _BuffOption(
        itemKey: 'march_size_25_4h',
        labelAr: 'توسعة القوات +25% (4 ساعات)',
        labelEn: 'March Size +25% (4h)',
        bullionCost: 900,
      ),
    ],
  ),
  _BuffCategory(
    key: 'production',
    titleAr: 'تسريع الإنتاج',
    titleEn: 'Production Boost',
    descAr: 'ترفع إنتاجية جميع الموارد المتواجدة داخل القلعة',
    descEn: 'Boosts all resource production rates inside your city',
    icon: LucideIcons.factory,
    accent: Color(0xFF22C55E),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'production_boost_50_24h',
        labelAr: 'تسريع الإنتاج +50% (24 ساعة)',
        labelEn: 'Production +50% (24h)',
        bullionCost: 200,
      ),
    ],
  ),
  _BuffCategory(
    key: 'gather',
    titleAr: 'تسريع الجمع',
    titleEn: 'Gather Speed',
    descAr: 'زيادة سرعة جمع القوات للموارد الموجودة بالبرية',
    descEn: 'Boosts world map resource gathering speed',
    icon: LucideIcons.wheat,
    accent: Color(0xFF84CC16),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'gather_boost_50_8h',
        labelAr: 'تسريع الجمع +50% (8 ساعات)',
        labelEn: 'Gather Speed +50% (8h)',
        bullionCost: 150,
      ),
      _BuffOption(
        itemKey: 'gather_boost_50_24h',
        labelAr: 'تسريع الجمع +50% (24 ساعة)',
        labelEn: 'Gather Speed +50% (24h)',
        bullionCost: 350,
      ),
    ],
  ),
  _BuffCategory(
    key: 'anti_spy',
    titleAr: 'مضاد التجسس',
    titleEn: 'Anti-Scout',
    descAr: 'تمنع الأعداء من التجسس على قلعتك',
    descEn: 'Blocks enemy scouts from inspecting your city troops & resources',
    icon: LucideIcons.eyeOff,
    accent: Color(0xFFA855F7),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'anti_spy_8h',
        labelAr: 'مضاد تجسس 8 ساعات',
        labelEn: '8h Anti-Scout',
        bullionCost: 150,
      ),
      _BuffOption(
        itemKey: 'anti_spy_24h',
        labelAr: 'مضاد تجسس 24 ساعة',
        labelEn: '24h Anti-Scout',
        bullionCost: 350,
      ),
    ],
  ),
  _BuffCategory(
    key: 'training_research',
    titleAr: 'تسريع التدريب والأبحاث',
    titleEn: 'Training & Research Boost',
    descAr: 'يُستخدم لتسريع تجنيد الجنود وزيادة سرعة بحوث التقنيات',
    descEn: 'Speeds up troop training and science research timers',
    icon: LucideIcons.zap,
    accent: Color(0xFF06B6D4),
    options: <_BuffOption>[
      _BuffOption(
        itemKey: 'training_boost_25_4h',
        labelAr: 'تسريع التدريب +25% (4 ساعات)',
        labelEn: 'Training +25% (4h)',
        bullionCost: 250,
      ),
      _BuffOption(
        itemKey: 'research_boost_25_4h',
        labelAr: 'سرعة بحوث التقنيات +25% (4 ساعات)',
        labelEn: 'Research +25% (4h)',
        bullionCost: 250,
      ),
    ],
  ),
];

/// Conquerors-style Castle Status / Buffs screen ("حالة القلعة").
/// Consumes real Bag items first, with instant Bullion buy-and-use fallback.
class CastleBuffsScreen extends ConsumerStatefulWidget {
  const CastleBuffsScreen({super.key});

  @override
  ConsumerState<CastleBuffsScreen> createState() => _CastleBuffsScreenState();
}

class _CastleBuffsScreenState extends ConsumerState<CastleBuffsScreen> {
  bool _activating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
    });
  }

  Future<void> _activateBuff(_BuffOption option, bool isArabic) async {
    if (_activating) return;
    setState(() => _activating = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'activate_castle_buff',
        params: <String, Object?>{
          'p_buff_key': option.itemKey,
          'p_idempotency_key': UuidGenerator.v4(),
        },
      );
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(combatControllerProvider.notifier).refreshCombat());
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'تم تفعيل ${option.labelAr} بنجاح!'
                  : '${option.labelEn} activated!',
            ),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _activating = false);
      }
    }
  }

  void _openCategorySheet(_BuffCategory cat, bool isArabic) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFF1D1812),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (BuildContext ctx) {
          return Consumer(
            builder: (BuildContext _, WidgetRef sheetRef, Widget? _) {
              final BagState bag = sheetRef.watch(bagControllerProvider);
              final TextTheme tt = Theme.of(ctx).textTheme;
              return SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        isArabic ? cat.titleAr : cat.titleEn,
                        style: tt.titleMedium?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isArabic ? cat.descAr : cat.descEn,
                        style: tt.bodySmall?.copyWith(
                          color: const Color(0xFFB3A58E),
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final _BuffOption opt in cat.options) ...<Widget>[
                        Builder(
                          builder: (BuildContext _) {
                            final int owned = bag.quantityOf(opt.itemKey);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF282117),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF564731),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          isArabic ? opt.labelAr : opt.labelEn,
                                          style: tt.titleSmall?.copyWith(
                                            color: const Color(0xFFF6E8CB),
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isArabic
                                              ? 'في الحقيبة: $owned'
                                              : 'Owned: $owned',
                                          style: tt.labelSmall?.copyWith(
                                            color: owned > 0
                                                ? AppColors.statusSuccess
                                                : const Color(0xFFA0917B),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: _activating
                                        ? null
                                        : () => _activateBuff(opt, isArabic),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: owned > 0
                                          ? AppColors.statusSuccess
                                          : AppColors.goldBright,
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: Text(
                                      owned > 0
                                          ? (isArabic ? 'استخدام' : 'Use')
                                          : (isArabic
                                              ? 'شراء (${opt.bullionCost})'
                                              : 'Buy (${opt.bullionCost})'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final int bullion = ref.watch(hqControllerProvider).profile?.bullion ?? 0;
    final BagState bag = ref.watch(bagControllerProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: const Color(0xFF17130E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF211B13),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(LucideIcons.chevronRight, color: AppColors.goldBright),
        ),
        title: Text(
          isArabic ? 'حالة القلعة' : 'Castle Buffs',
          style: textTheme.titleLarge?.copyWith(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: <Widget>[
          Container(
            margin: const EdgeInsetsDirectional.only(end: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF2F261A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(LucideIcons.coins, size: 15, color: AppColors.goldBright),
                const SizedBox(width: 5),
                Text(
                  '$bullion',
                  style: AppTypography.tabular(
                    textTheme.labelLarge!.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(10),
        itemCount: _kCastleBuffCategories.length,
        separatorBuilder: (BuildContext _, int _) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) {
          final _BuffCategory cat = _kCastleBuffCategories[index];
          int totalOwned = 0;
          for (final _BuffOption o in cat.options) {
            totalOwned += bag.quantityOf(o.itemKey);
          }

          return InkWell(
            key: Key('castle_buff_cat_${cat.key}'),
            onTap: () => _openCategorySheet(cat, isArabic),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF2B2318), Color(0xFF1F1911)],
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF564731), width: 1.1),
              ),
              child: Row(
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(
                            colors: <Color>[Color(0xFF3E3322), Color(0xFF1A140D)],
                          ),
                          border: Border.all(
                            color: cat.accent.withValues(alpha: 0.65),
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(8),
                        child: Image.asset(
                          cat.assetPath,
                          fit: BoxFit.contain,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) => Icon(
                            cat.icon,
                            color: cat.accent,
                            size: 26,
                          ),
                        ),
                      ),
                      if (totalOwned > 0)
                        PositionedDirectional(
                          bottom: -2,
                          end: -2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.statusSuccess,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$totalOwned',
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isArabic ? cat.titleAr : cat.titleEn,
                          style: textTheme.titleMedium?.copyWith(
                            color: const Color(0xFFF6E7C8),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isArabic ? cat.descAr : cat.descEn,
                          style: textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFB3A58E),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    LucideIcons.chevronLeft,
                    color: Color(0xFFB3A58E),
                    size: 18,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
