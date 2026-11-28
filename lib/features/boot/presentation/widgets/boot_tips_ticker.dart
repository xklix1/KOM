import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BootTipsTicker extends StatefulWidget {
  const BootTipsTicker({
    required this.isArabic,
    this.frameless = false,
    super.key,
  });

  final bool isArabic;
  final bool frameless;

  @override
  State<BootTipsTicker> createState() => _BootTipsTickerState();
}

class _BootTipsTickerState extends State<BootTipsTicker> {
  static const List<String> _arabicTips = <String>[
    'نصيحة: لا يمكن لأي مبنى تجاوز مستوى الشركة الأم في مدينتك.',
    'نصيحة: اربط مشاريع سلسلة الإمداد لرفع العائد التشغيلي المستمر.',
    'نصيحة: اجمع العتاد التنفيذي الستة لزيادة القوة الاقتصادية والدفاعية.',
    'نصيحة: جميع الأرصدة ومؤقتات البناء محسوبة وموثقة من الخادم لحظياً.',
    'نصيحة: التحالفات القوية تمنحك دعماً استراتيجياً عند البورصة العالمية.',
    'نصيحة: فعّل درع الحماية لحماية خزنتك قبل الخروج لفترات طويلة.',
  ];

  static const List<String> _englishTips = <String>[
    'Tip: No building can exceed the level of your Parent Company HQ.',
    'Tip: Link supply-chain projects together for steady cash cycles.',
    'Tip: Craft all 6 Executive Gear slots to boost power and defense.',
    'Tip: All balances and upgrade timers are server-authoritative in UTC.',
    'Tip: Strong alliances unlock coordinated plays at the Global Exchange.',
    'Tip: Activate your protection shield before stepping away.',
  ];

  Timer? _timer;
  int _tipIndex = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (Timer _) {
      if (!mounted) {
        return;
      }
      setState(() {
        _tipIndex = (_tipIndex + 1) % _arabicTips.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> tips = widget.isArabic ? _arabicTips : _englishTips;
    final String tip = tips[_tipIndex % tips.length];

    if (widget.frameless) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xxs,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Text(
            tip,
            key: ValueKey<String>(tip),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFFF3E6C3),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  shadows: const <Shadow>[
                    Shadow(
                      color: Color(0xF204060D),
                      blurRadius: 6,
                      offset: Offset(0, 1),
                    ),
                    Shadow(
                      color: Color(0xCC04060D),
                      blurRadius: 12,
                      offset: Offset(0, 0),
                    ),
                  ],
                ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelDark.withValues(alpha: 0.9),
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: AppColors.borderGoldDark.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            LucideIcons.lightbulb,
            size: 16,
            color: AppColors.goldBright,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                tip,
                key: ValueKey<String>(tip),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
