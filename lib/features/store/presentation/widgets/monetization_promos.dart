import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/ads/rewarded_ad_service.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
// 1. Login Value-Bundles Promo Popup (3-Slide Carousel, Once/Session + Hide Today)
// ============================================================================

class LoginPromoPopupDialog extends StatefulWidget {
  const LoginPromoPopupDialog({
    required this.isArabic,
    required this.onOpenStore,
    super.key,
  });

  final bool isArabic;
  final VoidCallback onOpenStore;

  static bool _shownThisSession = false;
  static const String _hideDateKey = 'kom_hide_login_promo_utc_date';

  static Future<void> maybeShow(
    BuildContext context, {
    required bool isArabic,
    required VoidCallback onOpenStore,
  }) async {
    if (_shownThisSession) return;
    _shownThisSession = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String todayUtc =
          DateTime.now().toUtc().toIso8601String().substring(0, 10);
      if (prefs.getString(_hideDateKey) == todayUtc) {
        return;
      }
    } catch (_) {
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext _) => LoginPromoPopupDialog(
        isArabic: isArabic,
        onOpenStore: onOpenStore,
      ),
    );
  }

  @override
  State<LoginPromoPopupDialog> createState() => _LoginPromoPopupDialogState();
}

class _LoginPromoPopupDialogState extends State<LoginPromoPopupDialog> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _hideToday = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _saveHidePrefIfNeeded() async {
    if (!_hideToday) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String todayUtc =
          DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await prefs.setString(LoginPromoPopupDialog._hideDateKey, todayUtc);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = widget.isArabic;
    final List<
        ({
          String badge,
          String title,
          String subtitle,
          String priceTag,
          String image,
          List<String> perks,
          List<Color> colors,
        })> slides = <({
      String badge,
      String title,
      String subtitle,
      String priceTag,
      String image,
      List<String> perks,
      List<Color> colors,
    })>[
      (
        badge: isAr ? 'الشحن التراكمي 🎁' : 'CUMULATIVE TOP-UP 🎁',
        title: isAr ? 'مكافآت الشحن التراكمي (7 مستويات!)' : 'Cumulative Top-Up (7 Tiers!)',
        subtitle: isAr
            ? 'اشحن من 1\$ حتى 100\$ واحصل على هدايا أسطورية مجانية في كل مستوى!'
            : 'Top up from \$1 to \$100 and unlock massive bonus rewards at every tier!',
        priceTag: isAr ? 'تبدأ من 1\$ فقط!' : 'Starts at \$1!',
        image: GameAssets.heroInfantryTariq,
        perks: isAr
            ? <String>[
                'المستويات 1\$ و 5\$ و 10\$: حتى 2,100 ذهب + 80 شظية بطل + 19 مفتاح تجنيد',
                'المستويات 15\$ ← 100\$: حتى 25,000+ ذهب + مئات الشظايا وكتب المهارة',
              ]
            : <String>[
                'Tiers \$1, \$5 & \$10: up to 2,100 Gold + 80 Shards + 19 Recruit Keys',
                'Tiers \$15 to \$100: 25,000+ Gold + hundreds of Shards & Skill Books',
              ],
        colors: const <Color>[Color(0xFF1F3358), Color(0xFF0D1524)],
      ),
      (
        badge: isAr ? 'قيمة 1200% 🔥' : '1200% VALUE 🔥',
        title: isAr ? 'حزمة البداية الذهبية (مضاعفة 3×)' : 'Golden Starter Pack (3x Boosted)',
        subtitle: isAr
            ? 'أقوى حزمة بـ 1\$ في اللعبة — متاحة مرة واحدة لكل قائد!'
            : 'Best \$1 value bundle in the game — one-time commander offer!',
        priceTag: '\$1.00',
        image: 'assets/images/bag/hero_recruit_ticket.png',
        perks: isAr
            ? <String>[
                '500 سبائك ذهب + 300 نقطة VIP + درع سلام 24 ساعة',
                '15× شظايا أبطال + 5× مفتاح تجنيد + 2× كتاب مهارة',
                '1M كاش + 1M غذاء + 5× مسرّع 60 دقيقة',
              ]
            : <String>[
                '500 Bullion + 300 VIP Points + 24h Peace Shield',
                '15x Hero Shards + 5x Recruit Keys + 2x Skill Books',
                '1M Cash & Food + 5x 60m Speedups',
              ],
        colors: const <Color>[Color(0xFF3E2D0B), Color(0xFF0D1524)],
      ),
      (
        badge: isAr ? 'أبطال ×3 ⚡' : 'HEROES 3X ⚡',
        title: isAr ? 'حزمة الأبطال اليومية + التطوير السريع' : 'Daily Heroes & Rapid Dev',
        subtitle: isAr
            ? 'طوّر أبطالك بـ 2\$ فقط أو ضاعف سرعة البناء بـ 1\$ يومياً!'
            : 'Supercharge heroes for \$2 or boost city growth for \$1 daily!',
        priceTag: '\$2.00',
        image: 'assets/images/bag/hero_skill_book.png',
        perks: isAr
            ? <String>[
                'حزمة الأبطال (\$2): 750 ذهب + 20 شظية + 8 مفاتيح + 5 كتب مهارة + 1M موارد',
                'حزمة البناء السريع (\$1): 350 ذهب + 16× مسرّع 60د + 2.4M موارد شاملة',
                'ولا تنسَ المهام اليومية وزر «هدايا» أسفل الدفاع للذهب المجاني!',
              ]
            : <String>[
                'Daily Heroes (\$2): 750 Gold + 20 Shards + 8 Keys + 5 Skill Books',
                'Rapid Dev (\$1): 350 Gold + 16x 60m Speedups + 2.4M Resources',
                'Plus Daily Quests & Free Gold Ads right under Defense on your city screen!',
              ],
        colors: const <Color>[Color(0xFF162A4D), Color(0xFF0B1322)],
      ),
    ];

    return AaaPopupFrame(
      title: isAr ? 'عروض الإمبراطورية الخاصة' : 'Special Empire Offers',
      maxWidth: 460,
      onClose: () async {
        await _saveHidePrefIfNeeded();
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            height: 280,
            child: PageView.builder(
              controller: _pageController,
              itemCount: slides.length,
              onPageChanged: (int i) => setState(() => _pageIndex = i),
              itemBuilder: (BuildContext context, int i) {
                final s = slides[i];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: s.colors,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.goldBright.withValues(alpha: 0.7),
                      width: 1.3,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.goldPrimary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              s.badge,
                              style: const TextStyle(
                                color: Color(0xFF120E06),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF22C55E)),
                            ),
                            child: Text(
                              s.priceTag,
                              style: const TextStyle(
                                color: Color(0xFF52D17C),
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              s.image,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                LucideIcons.gift,
                                size: 42,
                                color: AppColors.goldBright,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  s.title,
                                  style: const TextStyle(
                                    color: AppColors.goldBright,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  s.subtitle,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: s.perks
                              .map(
                                (String p) => Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      const Icon(
                                        LucideIcons.checkCircle2,
                                        size: 14,
                                        color: AppColors.goldBright,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          p,
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          // Dots indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(slides.length, (int i) {
              final bool active = i == _pageIndex;
              return GestureDetector(
                onTap: () => _pageController.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active ? AppColors.goldBright : const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await _saveHidePrefIfNeeded();
                if (!context.mounted) return;
                Navigator.of(context).pop();
                widget.onOpenStore();
              },
              icon: const Icon(LucideIcons.shoppingBag, size: 16),
              label: Text(
                isAr ? 'اكتشف العروض في المتجر' : 'View Offers in Store',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.goldPrimary,
                foregroundColor: const Color(0xFF120E06),
                padding: const EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () => setState(() => _hideToday = !_hideToday),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Checkbox(
                  value: _hideToday,
                  onChanged: (bool? v) =>
                      setState(() => _hideToday = v ?? false),
                  activeColor: AppColors.goldPrimary,
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  isAr ? 'لا تظهر هذه العروض مرة أخرى اليوم' : 'Do not show again today',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. 7-Tier Progressive Cumulative Top-Up Tab View ($1 -> $100)
// ============================================================================

class CumulativeTopupTabView extends ConsumerStatefulWidget {
  const CumulativeTopupTabView({
    required this.onOpenTopup,
    super.key,
  });

  final VoidCallback onOpenTopup;

  @override
  ConsumerState<CumulativeTopupTabView> createState() =>
      _CumulativeTopupTabViewState();
}

class _CumulativeTopupTabViewState
    extends ConsumerState<CumulativeTopupTabView> {
  static const List<({int usd, String title, String rewards, String badge})>
      _tiers = <({int usd, String title, String rewards, String badge})>[
    (
      usd: 1,
      title: 'الشحن الأول (\$1)',
      badge: 'بداية ذهبية',
      rewards: '300 ذهب • 15 شظية بطل • 3 مفاتيح تجنيد • درع 24س • 4× مسرّع 60د • 300K كاش وغذاء',
    ),
    (
      usd: 5,
      title: 'القائد الصاعد (\$5)',
      badge: 'قوة مضاعفة',
      rewards: '600 ذهب • 25 شظية بطل • 6 مفاتيح تجنيد • 3 كتب مهارة • 6× مسرّع 60د • 600K كاش وغذاء',
    ),
    (
      usd: 10,
      title: 'درع الإمبراطورية (\$10)',
      badge: 'نخبة القادة',
      rewards: '1,200 ذهب • 40 شظية • 10 مفاتيح • 5 كتب مهارة • بف هجوم ودفاع 24س • 5× مسرّع 3س • 1M موارد',
    ),
    (
      usd: 15,
      title: 'الجنرال الذهبي (\$15)',
      badge: 'موارد ضخمة',
      rewards: '1,800 ذهب • 55 شظية • 14 مفتاح • 8 كتب مهارة • 8× مسرّع 3س • 2M كاش وغذاء • 1M حديد وبترول',
    ),
    (
      usd: 20,
      title: 'فاتح الممالك (\$20)',
      badge: 'حرب شاملة',
      rewards: '2,500 ذهب • 75 شظية • 18 مفتاح • 12 كتاب مهارة • 2× درع 24س • 10× مسرّع 3س • 3M موارد',
    ),
    (
      usd: 50,
      title: 'سلطان الحرب (\$50)',
      badge: 'رتبة ملكية',
      rewards: '6,000 ذهب • 150 شظية • 35 مفتاح • 25 كتاب مهارة • 15× مسرّع 8س • 8M كاش وغذاء • 4M حديد وبترول',
    ),
    (
      usd: 100,
      title: 'إمبراطور العرب الأعظم (\$100)',
      badge: 'أسطوري 👑',
      rewards: '15,000 ذهب • 300 شظية • 70 مفتاح • 50 كتاب مهارة • 30× مسرّع 8س • 20M كاش وغذاء • 10M حديد وبترول',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(monetizationProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final MonetizationState st = ref.watch(monetizationProvider);
    final MonetizationStatus s = st.status;
    final double spent = s.totalSpentUsd;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: <Widget>[
        // Header Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF1D2F52), Color(0xFF0E1728)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.goldBright, width: 1.4),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF2B2210),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.goldBright),
                ),
                child: const Icon(
                  LucideIcons.crown,
                  color: AppColors.goldBright,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'الشحن التراكمي التدريجي',
                      style: TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'إجمالي شحنك المعتمد: \$${spent.toStringAsFixed(2)}  •  كل دولار يقرّبك للهدية التالية!',
                      style: const TextStyle(
                        color: Color(0xFFD2DEF2),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: widget.onOpenTopup,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.goldPrimary,
                  foregroundColor: const Color(0xFF140E05),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                child: const Text(
                  'شحن الآن',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 7 Progressive Tiers
        for (final ({int usd, String title, String rewards, String badge}) tier
            in _tiers)
          Builder(
            builder: (BuildContext context) {
              final bool claimed = s.claimedCumulativeTiers.contains(tier.usd);
              final bool unlocked = spent >= tier.usd;
              final double ratio = (spent / tier.usd).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: claimed
                        ? const <Color>[Color(0xFF0E1522), Color(0xFF0A0F1A)]
                        : unlocked
                            ? const <Color>[Color(0xFF163526), Color(0xFF0E1B1A)]
                            : const <Color>[Color(0xFF142038), Color(0xFF0C1424)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: claimed
                        ? const Color(0xFF28354B)
                        : unlocked
                            ? const Color(0xFF22C55E)
                            : const Color(0xFF7B5D2E),
                    width: unlocked && !claimed ? 1.6 : 1.1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: <Color>[Color(0xFFEBC35D), Color(0xFFA6761E)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '\$${tier.usd}',
                            style: const TextStyle(
                              color: Color(0xFF140E04),
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tier.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B1220),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: AppColors.goldPrimary.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            tier.badge,
                            style: const TextStyle(
                              color: AppColors.goldBright,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tier.rewards,
                      style: const TextStyle(
                        color: Color(0xFFCFDDF5),
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 6,
                                  backgroundColor: const Color(0xFF090F1A),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    unlocked
                                        ? const Color(0xFF22C55E)
                                        : AppColors.goldBright,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '\$${spent.toStringAsFixed(2)} / \$${tier.usd}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (claimed)
                          const Row(
                            children: <Widget>[
                              Icon(LucideIcons.check, color: Color(0xFF22C55E), size: 16),
                              SizedBox(width: 4),
                              Text(
                                'تم الاستلام',
                                style: TextStyle(
                                  color: Color(0xFF4ADE80),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          )
                        else if (unlocked)
                          ElevatedButton(
                            onPressed: st.isSubmitting
                                ? null
                                : () async {
                                    final String msg = await ref
                                        .read(monetizationProvider.notifier)
                                        .claimCumulativeTier(tier.usd);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(SnackBar(content: Text(msg)));
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                            ),
                            child: const Text(
                              'استلام الهدية',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          )
                        else
                          OutlinedButton(
                            onPressed: widget.onOpenTopup,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.goldBright,
                              side: const BorderSide(color: AppColors.goldPrimary),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                            ),
                            child: Text(
                              'متبقّي \$${(tier.usd - spent).clamp(0, tier.usd).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

// ============================================================================
// 2. First Recharge 2-Tier Banner Card (mounted inside BundleStoreScreen)
// ============================================================================

class FirstRechargeBannerCard extends ConsumerStatefulWidget {
  const FirstRechargeBannerCard({required this.isArabic, super.key});

  final bool isArabic;

  @override
  ConsumerState<FirstRechargeBannerCard> createState() =>
      _FirstRechargeBannerCardState();
}

class _FirstRechargeBannerCardState
    extends ConsumerState<FirstRechargeBannerCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(monetizationProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final MonetizationState st = ref.watch(monetizationProvider);
    final MonetizationStatus s = st.status;
    if (s.allFirstRechargeClaimed) {
      return const SizedBox.shrink();
    }
    final bool isAr = widget.isArabic;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF42210B), Color(0xFF141B29)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.goldBright, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(LucideIcons.crown, color: AppColors.goldBright, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isAr
                      ? '🎁 هدية الشحن الأول التراكمية (إجمالي شحنك: \$${s.totalSpentUsd.toStringAsFixed(2)})'
                      : '🎁 First Recharge Bonus (Total Spent: \$${s.totalSpentUsd.toStringAsFixed(2)})',
                  style: const TextStyle(
                    color: AppColors.goldBright,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!s.tier1Claimed)
            _FirstRechargeTierRow(
              title: isAr ? 'المستوى 1 (شحن 1\$ فأعلى)' : 'Tier 1 (\$1+ Top-Up)',
              rewards: isAr
                  ? '300 ذهب • 15 شظية بطل • 3 مفاتيح • درع 24س • 4× مسرّع 60د • 300K كاش وغذاء'
                  : '300 Gold • 15 Shards • 3 Keys • 24h Shield • 4x 60m Speedups',
              unlocked: s.tier1Unlocked,
              busy: st.isSubmitting,
              isArabic: isAr,
              onClaim: () async {
                final String msg = await ref
                    .read(monetizationProvider.notifier)
                    .claimFirstRecharge(1);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(msg)));
              },
            ),
          if (!s.tier1Claimed && !s.tier2Claimed) const SizedBox(height: 6),
          if (!s.tier2Claimed)
            _FirstRechargeTierRow(
              title: isAr ? 'المستوى 2 (شحن 10\$ فأعلى)' : 'Tier 2 (\$10+ Total)',
              rewards: isAr
                  ? '1,000 ذهب • 40 شظية • 10 مفاتيح • 5 كتب مهارة • بف هجوم ودفاع 24س • 5× مسرّع 3س'
                  : '1,000 Gold • 40 Shards • 10 Keys • 5 Skill Books • 24h Buffs',
              unlocked: s.tier2Unlocked,
              busy: st.isSubmitting,
              isArabic: isAr,
              onClaim: () async {
                final String msg = await ref
                    .read(monetizationProvider.notifier)
                    .claimFirstRecharge(2);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(msg)));
              },
            ),
        ],
      ),
    );
  }
}

class _FirstRechargeTierRow extends StatelessWidget {
  const _FirstRechargeTierRow({
    required this.title,
    required this.rewards,
    required this.unlocked,
    required this.busy,
    required this.isArabic,
    required this.onClaim,
  });

  final String title;
  final String rewards;
  final bool unlocked;
  final bool busy;
  final bool isArabic;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1522),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: unlocked ? const Color(0xFF22C55E) : const Color(0xFF28354B),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  rewards,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: (unlocked && !busy) ? onClaim : null,
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  unlocked ? const Color(0xFF22C55E) : const Color(0xFF1E293B),
              foregroundColor:
                  unlocked ? const Color(0xFF06160D) : AppColors.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              unlocked
                  ? (isArabic ? 'استلام 🎁' : 'Claim 🎁')
                  : (isArabic ? 'مغلق' : 'Locked'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. Opt-In Rewarded Ad Card ("Watch Ad -> Earn +30 Gold + 15m Speedup + 50K Cash")
// ============================================================================

class RewardedAdFreeGoldCard extends ConsumerWidget {
  const RewardedAdFreeGoldCard({required this.isArabic, super.key});

  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MonetizationState st = ref.watch(monetizationProvider);
    final MonetizationStatus s = st.status;
    if (!s.adsEnabled) {
      return const SizedBox.shrink();
    }
    final bool canWatch = s.adsRemaining > 0 && !st.isSubmitting;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF102821), Color(0xFF0E1624)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF22C55E).withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF22C55E)),
            ),
            child: const Icon(
              LucideIcons.clapperboard,
              color: Color(0xFF52D17C),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isArabic
                      ? '🎬 ذهب مجاني (${s.adsUsedToday}/${s.adsMaxDaily} اليوم)'
                      : '🎬 Free Gold Ad (${s.adsUsedToday}/${s.adsMaxDaily} today)',
                  style: const TextStyle(
                    color: Color(0xFF52D17C),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  isArabic
                      ? 'شاهد إعلان قصير ← +30 ذهب + مسرّع 15د + 50K كاش'
                      : 'Watch short ad → +30 Gold + 15m Speedup + 50K Cash',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            key: const Key('store_watch_rewarded_ad_button'),
            onPressed: !canWatch
                ? null
                : () async {
                    final String msg = await ref
                        .read(monetizationProvider.notifier)
                        .watchRewardedAdAndClaim(context);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(msg)));
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: const Color(0xFF06160D),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              s.adsRemaining > 0
                  ? (isArabic ? 'شاهد واربح' : 'Watch')
                  : (isArabic ? 'مكتمل' : 'Done'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper to open Store directly from Promo Popup
void openStoreFromPromo(BuildContext context) {
  context.push('/store');
}
