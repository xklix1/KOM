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
        badge: isAr ? 'هدية الشحن الأول 🎁' : 'FIRST TOP-UP 🎁',
        title: isAr ? 'مكافأة الشحن الأول (مستويين!)' : 'First Recharge Bonus (2 Tiers!)',
        subtitle: isAr
            ? 'اشحن أي مبلغ ولو 1\$ واحصل فوراً على هدية أسطورية مجانية!'
            : 'Top up as little as \$1 and claim an epic starter bonus!',
        priceTag: isAr ? 'تفتح من 1\$ فقط!' : 'Unlocks at \$1!',
        image: GameAssets.heroInfantryTariq,
        perks: isAr
            ? <String>[
                'المستوى 1 (\$1+): 15 شظية بطل + 3 مفاتيح تجنيد + 300 ذهب + درع 24س',
                'المستوى 2 (\$10+): 40 شظية + 10 مفاتيح + 5 كتب مهارة + 1,000 ذهب',
              ]
            : <String>[
                'Tier 1 (\$1+): 15 Shards + 3 Recruit Keys + 300 Gold + 24h Shield',
                'Tier 2 (\$10+): 40 Shards + 10 Keys + 5 Skill Books + 1,000 Gold',
              ],
        colors: const <Color>[Color(0xFF4A250C), Color(0xFF151924)],
      ),
      (
        badge: isAr ? 'قيمة 800% 🔥' : '800% VALUE 🔥',
        title: isAr ? 'حزمة البداية الذهبية' : 'Golden Starter Pack',
        subtitle: isAr
            ? 'أفضل قيمة مقابل سعر في اللعبة — متاحة مرة واحدة لكل قائد!'
            : 'Best value starter bundle — one-time commander offer!',
        priceTag: '\$1.00',
        image: 'assets/images/bag/hero_recruit_ticket.png',
        perks: isAr
            ? <String>[
                '150 سبائك ذهب + 100 نقطة VIP',
                '5× شظايا أبطال + 2× مفتاح تجنيد بطل',
                '200K كاش + 200K غذاء + 4× مسرّع 15 دقيقة',
              ]
            : <String>[
                '150 Bullion + 100 VIP Points',
                '5x Hero Shards + 2x Hero Recruit Keys',
                '200K Cash & Food + 4x 15m Speedups',
              ],
        colors: const <Color>[Color(0xFF3B2C0A), Color(0xFF131822)],
      ),
      (
        badge: isAr ? 'عرض يومي + ذهب مجاني 🎬' : 'DAILY + FREE GOLD 🎬',
        title: isAr ? 'حزمة الأبطال اليومية + إعلانات الذهب' : 'Daily Heroes + Free Gold Ads',
        subtitle: isAr
            ? 'طوّر أبطالك بـ 2\$ فقط أو اربح 150 ذهب يومياً مجاناً من الإعلانات!'
            : 'Power up heroes for \$2 or earn 150 free Bullion daily via ads!',
        priceTag: '\$2.00',
        image: 'assets/images/bag/hero_skill_book.png',
        perks: isAr
            ? <String>[
                'حزمة الأبطال (\$2): 250 ذهب + 8 شظايا + 3 مفاتيح + 2 كتاب مهارة',
                'حزمة البناء السريع (\$1): 4× مسرّع بناء 60د + 4× مسرّع أبحاث 60د',
                'شاهد إعلان مجاني (5× يومياً): +30 ذهب + مسرّع 15د + 50K كاش',
              ]
            : <String>[
                'Daily Heroes (\$2): 250 Gold + 8 Shards + 3 Keys + 2 Skill Books',
                'Rapid Dev (\$1): 4x 60m Build + 4x 60m Research Speedups',
                'Free Rewarded Ads (5x/day): +30 Gold + 15m Speedup + 50K Cash',
              ],
        colors: const <Color>[Color(0xFF1A2A48), Color(0xFF111722)],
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
