import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/ads/rewarded_ad_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/bag/domain/bag_catalog.dart';
import 'package:kom/features/bag/domain/bag_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/store/presentation/widgets/monetization_promos.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Conquerors-style Dynamic Admin-Managed Bundle Store & USD/EGP Top-Up Wallet.
class BundleStoreScreen extends ConsumerStatefulWidget {
  const BundleStoreScreen({super.key});

  @override
  ConsumerState<BundleStoreScreen> createState() => _BundleStoreScreenState();
}

class _BundleStoreScreenState extends ConsumerState<BundleStoreScreen> {
  static const List<({String key, String label})> _tabs =
      <({String key, String label})>[
    (key: 'value', label: 'القيمة'),
    (key: 'offer', label: 'العرض'),
    (key: 'hero', label: 'عرض البطل'),
    (key: 'cumulative', label: 'الشحن التراكمي'),
  ];

  bool _loading = true;
  bool _mutating = false;
  bool _showEgp = false;
  double _topupBalanceUsd = 0;
  double _usdToEgpRate = 50.0;
  int _bullion = 0;
  String _vodafone = '';
  String _instapay = '';
  String _paypal = '';
  int _selectedTabIndex = 0;
  int _carouselIndex = 0;
  List<Map<String, Object?>> _bundles = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _requests = const <Map<String, Object?>>[];

  late final PageController _pageController;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  List<Map<String, Object?>> _bundlesForTab(int tabIdx) {
    final String catKey = _tabs[tabIdx].key;
    final List<Map<String, Object?>> exact = _bundles.where((Map<String, Object?> b) {
      final String c = '${b['category'] ?? 'value'}'.trim().toLowerCase();
      return c == catKey;
    }).toList()
      ..sort((Map<String, Object?> a, Map<String, Object?> b) {
        final double pa = double.tryParse('${a['price_topup'] ?? 0}') ?? 0;
        final double pb = double.tryParse('${b['price_topup'] ?? 0}') ?? 0;
        return pa.compareTo(pb);
      });
    return exact;
  }

  String _formatPrice(double usdAmount) {
    if (_showEgp) {
      final double egp = usdAmount * _usdToEgpRate;
      return 'EGP ${egp.toStringAsFixed(2)}';
    }
    return '\$${usdAmount.toStringAsFixed(2)}';
  }

  String _formatInt(num value) {
    final String s = value.round().toString();
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final int rev = s.length - i;
      if (i > 0 && rev % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String? _formatRemainingTime(Object? expiresRaw) {
    if (expiresRaw == null) return null;
    final DateTime? dt = DateTime.tryParse('$expiresRaw')?.toUtc();
    if (dt == null) return null;
    final Duration diff = dt.difference(DateTime.now().toUtc());
    if (diff.isNegative) return 'منتهي';
    final int d = diff.inDays;
    final int h = diff.inHours % 24;
    final int m = diff.inMinutes % 60;
    final int s = diff.inSeconds % 60;
    if (d > 0) return '$dي $hس $mد';
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final Object? res = await Supabase.instance.client
          .rpc<Object?>('get_store_and_wallet_state');
      if (res is Map && mounted) {
        final Object? s = res['payment_settings'];
        final Map<Object?, Object?> settings =
            s is Map ? s : const <Object?, Object?>{};
        final List<Map<String, Object?>> parsedBundles =
            <Map<String, Object?>>[];
        if (res['bundles'] is List) {
          for (final Object? b in res['bundles'] as List<Object?>) {
            if (b is Map) {
              parsedBundles.add(
                b.map(
                  (Object? k, Object? v) =>
                      MapEntry<String, Object?>(k.toString(), v),
                ),
              );
            }
          }
        }
        final List<Map<String, Object?>> parsedReqs = <Map<String, Object?>>[];
        if (res['my_requests'] is List) {
          for (final Object? r in res['my_requests'] as List<Object?>) {
            if (r is Map) {
              parsedReqs.add(
                r.map(
                  (Object? k, Object? v) =>
                      MapEntry<String, Object?>(k.toString(), v),
                ),
              );
            }
          }
        }
        setState(() {
          _topupBalanceUsd =
              double.tryParse('${res['topup_balance'] ?? 0}') ?? 0.0;
          _bullion = int.tryParse('${res['bullion'] ?? 0}') ?? 0;
          final double rate =
              double.tryParse('${settings['usd_to_egp_rate'] ?? 50}') ?? 50.0;
          _usdToEgpRate = rate > 0 ? rate : 50.0;
          _vodafone = '${settings['vodafone_cash_number'] ?? ''}';
          _instapay = '${settings['instapay_link'] ?? ''}';
          _paypal = '${settings['paypal_email'] ?? ''}';
          _bundles = parsedBundles;
          _requests = parsedReqs;
          final List<Map<String, Object?>> currentList =
              _bundlesForTab(_selectedTabIndex);
          if (_carouselIndex >= currentList.length) {
            _carouselIndex = 0;
          }
        });
      }
    } on Object {
      // Safe fallback.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _buyBundle(Map<String, Object?> bundle) async {
    if (_mutating) return;
    final double priceUsd =
        double.tryParse('${bundle['price_topup'] ?? 0}') ?? 0.0;
    if (_topupBalanceUsd < priceUsd) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'رصيدك الحالي (${_formatPrice(_topupBalanceUsd)}) غير كافٍ. اشحن المحفظة أولاً.',
          ),
          action: SnackBarAction(
            label: 'شحن الرصيد',
            onPressed: _openTopupSheet,
          ),
        ),
      );
      _openTopupSheet();
      return;
    }

    setState(() => _mutating = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'purchase_store_bundle',
        params: <String, Object?>{
          'p_bundle_id': bundle['id'],
          'p_idempotency_key': UuidGenerator.v4(),
        },
      );
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      unawaited(ref.read(bagControllerProvider.notifier).refreshBag());
      unawaited(ref.read(monetizationProvider.notifier).refresh());
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم شراء ${bundle['title_ar']} بنجاح!')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  void _selectTab(int idx) {
    setState(() {
      _selectedTabIndex = idx;
      _carouselIndex = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  void _openQuickBundleList(List<Map<String, Object?>> tabBundles) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFF1A0D1C),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (BuildContext ctx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'حزم قسم ${_tabs[_selectedTabIndex].label}',
                        style: const TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openTopupSheet();
                        },
                        icon: const Icon(LucideIcons.wallet, size: 16),
                        label: const Text('شحن / طلباتي'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (tabBundles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'لا توجد حزم متاحة حالياً في هذا القسم.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: tabBundles.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext _, int i) {
                          final Map<String, Object?> b = tabBundles[i];
                          final double price =
                              double.tryParse('${b['price_topup'] ?? 0}') ?? 0;
                          final bool selected = i == _carouselIndex;
                          return ListTile(
                            tileColor: selected
                                ? const Color(0xFF3A1B3D)
                                : const Color(0xFF241227),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: selected
                                    ? AppColors.goldBright
                                    : Colors.white12,
                              ),
                            ),
                            title: Text(
                              '${b['title_ar'] ?? ''}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              '${b['badge_text'] ?? ''}',
                              style: const TextStyle(
                                color: AppColors.goldBright,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Text(
                              _formatPrice(price),
                              style: const TextStyle(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() => _carouselIndex = i);
                              if (_pageController.hasClients) {
                                _pageController.animateToPage(
                                  i,
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openTopupSheet() {
    String selectedMethod = 'vodafone_cash';
    final TextEditingController amountCtrl = TextEditingController(text: '10');
    final TextEditingController refCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF141B29),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (BuildContext ctx) {
          return StatefulBuilder(
            builder: (BuildContext _, StateSetter setSheetState) {
              final double enteredUsd =
                  double.tryParse(amountCtrl.text.trim()) ?? 0;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  MediaQuery.of(ctx).viewInsets.bottom + 18,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'شحن رصيد المحفظة (بالدولار USD)',
                        style: TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'سعر الصرف المعتمد: 1\$ = ${_usdToEgpRate.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _PaymentInfoTile(
                        label: 'فودافون كاش',
                        value: _vodafone,
                        icon: LucideIcons.smartphone,
                      ),
                      _PaymentInfoTile(
                        label: 'إنستا باي (InstaPay)',
                        value: _instapay,
                        icon: LucideIcons.landmark,
                      ),
                      _PaymentInfoTile(
                        label: 'باي بال (PayPal)',
                        value: _paypal,
                        icon: LucideIcons.creditCard,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedMethod,
                        dropdownColor: const Color(0xFF1C2638),
                        decoration: const InputDecoration(
                          labelText: 'وسيلة التحويل',
                          border: OutlineInputBorder(),
                        ),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(
                            value: 'vodafone_cash',
                            child: Text('فودافون كاش'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'instapay',
                            child: Text('إنستا باي (InstaPay)'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'paypal',
                            child: Text('باي بال (PayPal)'),
                          ),
                        ],
                        onChanged: (String? v) {
                          if (v != null) {
                            setSheetState(() => selectedMethod = v);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: amountCtrl,
                        onChanged: (_) => setSheetState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'المبلغ بالدولار (USD)',
                          helperText: enteredUsd > 0
                              ? 'يعادل ${(enteredUsd * _usdToEgpRate).toStringAsFixed(2)} جنيه مصري'
                              : null,
                          helperStyle: const TextStyle(
                            color: AppColors.goldBright,
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(
                          labelText:
                              'رقم المحفظة / الحساب المحوّل منه أو رقم العملية',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات (اختياري)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () async {
                          final double amt =
                              double.tryParse(amountCtrl.text.trim()) ?? 0;
                          if (amt <= 0 || refCtrl.text.trim().length < 3) {
                            return;
                          }
                          try {
                            await Supabase.instance.client.rpc<Object?>(
                              'submit_topup_request',
                              params: <String, Object?>{
                                'p_method': selectedMethod,
                                'p_amount': amt,
                                'p_sender_ref': refCtrl.text.trim(),
                                'p_notes': notesCtrl.text.trim(),
                              },
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _load();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'تم إرسال طلب الشحن للإدارة — سيتم إضافة الرصيد فور المراجعة.',
                                  ),
                                ),
                              );
                            }
                          } on Object catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('$e')),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.goldBright,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'إرسال تأكيد التحويل',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (_requests.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 16),
                        const Text(
                          'آخر طلبات الشحن',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final Map<String, Object?> r
                            in _requests.take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '\$${r['amount']} — ${r['method']}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            subtitle: Text(
                              'مرجع: ${r['sender_ref']}',
                              style: const TextStyle(color: Colors.white54),
                            ),
                            trailing: Text(
                              r['status'] == 'approved'
                                  ? 'تمت الموافقة'
                                  : r['status'] == 'rejected'
                                      ? 'مرفوض'
                                      : 'قيد المراجعة',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: r['status'] == 'approved'
                                    ? AppColors.statusSuccess
                                    : r['status'] == 'rejected'
                                        ? AppColors.statusDanger
                                        : AppColors.goldBright,
                              ),
                            ),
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

  List<_BundleRewardLine> _extractRewardLines(Map<String, Object?> bundle) {
    final List<_BundleRewardLine> lines = <_BundleRewardLine>[];
    final Object? rawRewards = bundle['rewards_json'];
    if (rawRewards is! Map) return lines;

    final int cash = int.tryParse('${rawRewards['cash'] ?? 0}') ?? 0;
    final int food = int.tryParse('${rawRewards['food'] ?? 0}') ?? 0;
    final int iron = int.tryParse('${rawRewards['iron'] ?? 0}') ?? 0;
    final int oil = int.tryParse('${rawRewards['oil'] ?? 0}') ?? 0;
    final int vipPts = int.tryParse('${rawRewards['vip_points'] ?? 0}') ?? 0;

    if (vipPts > 0) {
      lines.add(
        _BundleRewardLine(
          name: 'نقاط VIP',
          quantityText: _formatInt(vipPts),
          assetPath: 'assets/images/bag/vip_points_500.png',
          fallbackIcon: LucideIcons.crown,
        ),
      );
    }
    if (cash > 0) {
      lines.add(
        _BundleRewardLine(
          name: 'كاش مباشر',
          quantityText: _formatInt(cash),
          assetPath: 'assets/images/bag/crate_cash_25k.png',
          fallbackIcon: LucideIcons.banknote,
        ),
      );
    }
    if (food > 0) {
      lines.add(
        _BundleRewardLine(
          name: 'غذاء مباشر',
          quantityText: _formatInt(food),
          assetPath: 'assets/images/bag/crate_food_25k.png',
          fallbackIcon: LucideIcons.wheat,
        ),
      );
    }
    if (iron > 0) {
      lines.add(
        _BundleRewardLine(
          name: 'حديد مباشر',
          quantityText: _formatInt(iron),
          assetPath: 'assets/images/bag/crate_iron_25k.png',
          fallbackIcon: LucideIcons.hammer,
        ),
      );
    }
    if (oil > 0) {
      lines.add(
        _BundleRewardLine(
          name: 'بترول مباشر',
          quantityText: _formatInt(oil),
          assetPath: 'assets/images/bag/crate_oil_10k.png',
          fallbackIcon: LucideIcons.droplet,
        ),
      );
    }

    final Object? itemsObj = rawRewards['items'];
    if (itemsObj is Map) {
      itemsObj.forEach((Object? k, Object? v) {
        final String key = '$k'.trim().toLowerCase();
        final int qty = int.tryParse('$v') ?? 0;
        if (qty <= 0) return;
        final BagItemDefinition def = BagCatalog.byKey(key);
        final String label = def.nameAr != key ? def.nameAr : _fallbackItemName(key);
        final String assetPath = key.startsWith('crystal_') && !key.contains('pouch')
            ? 'assets/images/crystals/$key.png'
            : 'assets/images/bag/$key.png';
        lines.add(
          _BundleRewardLine(
            name: label,
            quantityText: _formatInt(qty),
            assetPath: assetPath,
            fallbackIcon: LucideIcons.package,
          ),
        );
      });
    }
    return lines;
  }

  String _fallbackItemName(String key) {
    return switch (key) {
      'gear_mat_titanium' => 'سبائك التيتانيوم',
      'gear_mat_blueprint' => 'مخططات تكتيكية',
      'gear_mat_microchip' => 'شرائح إلكترونية',
      'gear_mat_power_core' => 'نواة طاقة عسكرية',
      'peace_shield_24h' || 'shield_24h' => 'درع سلام 24 ساعة',
      'peace_shield_8h' || 'shield_8h' => 'درع سلام 8 ساعات',
      'anti_spy_24h' => 'مضاد تجسس 24 ساعة',
      'anti_spy_8h' => 'مضاد تجسس 8 ساعات',
      'march_size_25_4h' => 'توسعة القوات +25% (4س)',
      'march_size_25_1h' => 'توسعة القوات +25% (1س)',
      'gather_boost_50_24h' => 'تسريع الجمع +50% (24س)',
      'gather_boost_50_8h' => 'تسريع الجمع +50% (8س)',
      'production_boost_50_24h' => 'تسريع الإنتاج +50% (24س)',
      'training_boost_25_4h' => 'تسريع التدريب +25% (4س)',
      'research_boost_25_4h' => 'سرعة الأبحاث +25% (4س)',
      'recall_all_marches' => 'إسترجاع جميع القوات',
      _ => key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bool isCumulativeTab = _tabs[_selectedTabIndex].key == 'cumulative';
    final List<Map<String, Object?>> tabBundles = isCumulativeTab
        ? const <Map<String, Object?>>[]
        : _bundlesForTab(_selectedTabIndex);
    final Map<String, Object?>? activeBundle = tabBundles.isEmpty
        ? null
        : tabBundles[_carouselIndex.clamp(0, tabBundles.length - 1)];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF1A071E),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              // 1. Conquerors-style Top Header Bar
              _buildTopHeader(context),

              // 2. Four Category Tabs (القيمة | العرض | عرض البطل | الشحن التراكمي)
              _buildCategoryTabs(),

              // 3. Body (Conquerors Banner Carousel + Rewards OR 7-Tier Cumulative Top-Up)
              Expanded(
                child: isCumulativeTab
                    ? CumulativeTopupTabView(onOpenTopup: _openTopupSheet)
                    : _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.goldBright,
                            ),
                          )
                        : activeBundle == null
                            ? _buildEmptyTabState()
                            : _buildBundleShowcase(tabBundles, activeBundle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF221A10), Color(0xFF120E09)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(
          bottom: BorderSide(color: Color(0xFF7B5D2E), width: 1.2),
        ),
      ),
      child: Row(
        children: <Widget>[
          // Back Button
          InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF2B2214),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF9F7E42)),
              ),
              child: const Icon(
                LucideIcons.arrowRight,
                color: AppColors.goldBright,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Currency Switch Button ($ USD <-> ج.م EGP)
          InkWell(
            key: const Key('store_currency_toggle_btn'),
            onTap: () => setState(() => _showEgp = !_showEgp),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF2E2414),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFC59B48)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    LucideIcons.refreshCw,
                    color: AppColors.goldBright,
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _showEgp ? 'ج.م EGP' : '\$ USD',
                    style: const TextStyle(
                      color: Color(0xFFF6E7C3),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Wallet Balance Pill + Recharge (+)
          Expanded(
            child: InkWell(
              key: const Key('bundle_store_topup_btn'),
              onTap: _openTopupSheet,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F180E),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF8C6B32)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Icon(
                      LucideIcons.wallet,
                      color: AppColors.goldBright,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _formatPrice(_topupBalanceUsd),
                          style: const TextStyle(
                            color: Color(0xFFFFE59E),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD1A447),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add,
                        color: Colors.black,
                        size: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // War Pass Shortcut
          InkWell(
            key: const Key('store_tab_4'),
            onTap: () => context.push('/war-pass'),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF56236A), Color(0xFF2D123B)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.goldBright),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    LucideIcons.crown,
                    color: AppColors.goldBright,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _bullion > 0 ? _formatInt(_bullion) : 'Pass',
                    style: const TextStyle(
                      color: Color(0xFFFFF2C6),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs() {
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: Color(0xFF261E14),
        border: Border(
          bottom: BorderSide(color: Color(0xFF6B5027), width: 1.2),
        ),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < _tabs.length; i++)
            Expanded(
              child: InkWell(
                key: Key('store_tab_$i'),
                onTap: () => _selectTab(i),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: _selectedTabIndex == i
                        ? const LinearGradient(
                            colors: <Color>[
                              Color(0xFF5B4523),
                              Color(0xFF332613),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          )
                        : null,
                    border: Border(
                      bottom: BorderSide(
                        color: _selectedTabIndex == i
                            ? AppColors.goldBright
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _tabs[i].label,
                    style: TextStyle(
                      color: _selectedTabIndex == i
                          ? const Color(0xFFFFEAB3)
                          : const Color(0xFFB3A184),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyTabState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              LucideIcons.packageOpen,
              size: 48,
              color: Color(0xFFB89650),
            ),
            const SizedBox(height: 12),
            Text(
              'لا توجد حزم متاحة حالياً في قسم "${_tabs[_selectedTabIndex].label}".',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: const Text('تحديث المتجر'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBundleShowcase(
    List<Map<String, Object?>> tabBundles,
    Map<String, Object?> activeBundle,
  ) {
    final double priceUsd =
        double.tryParse('${activeBundle['price_topup'] ?? 0}') ?? 0;
    final Object? rawRewards = activeBundle['rewards_json'];
    final int baseBullion = rawRewards is Map
        ? (int.tryParse('${rawRewards['bullion'] ?? 0}') ?? 0)
        : 0;
    final int bonusBullion =
        int.tryParse('${activeBundle['bonus_bullion'] ?? 0}') ?? 0;
    final int bonusPct =
        int.tryParse('${activeBundle['bonus_pct'] ?? 0}') ?? 0;
    final List<_BundleRewardLine> rewardLines =
        _extractRewardLines(activeBundle);
    final String badgeText = '${activeBundle['badge_text'] ?? 'عرض مميز'}';

    return Column(
      children: <Widget>[
        // A. Hero Banner Carousel (16:9)
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              PageView.builder(
                controller: _pageController,
                itemCount: tabBundles.length,
                onPageChanged: (int idx) =>
                    setState(() => _carouselIndex = idx),
                itemBuilder: (BuildContext _, int idx) {
                  return _buildBannerSlide(tabBundles[idx]);
                },
              ),
              if (tabBundles.length > 1)
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < tabBundles.length; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _carouselIndex ? 10 : 7,
                          height: i == _carouselIndex ? 10 : 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _carouselIndex
                                ? const Color(0xFF7BE83B)
                                : Colors.white54,
                            border: Border.all(color: Colors.black87, width: 1),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // B. Ornate Purple/Gold Title Ribbon
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                Color(0xFF421552),
                Color(0xFF6B2482),
                Color(0xFF421552),
              ],
            ),
            border: Border.symmetric(
              horizontal: BorderSide(color: Color(0xFFD1A447), width: 1.4),
            ),
          ),
          child: Text(
            '${activeBundle['title_ar'] ?? ''}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFFF1CE),
              fontSize: 16,
              fontWeight: FontWeight.w900,
              shadows: <Shadow>[
                Shadow(color: Colors.black87, blurRadius: 4),
              ],
            ),
          ),
        ),

        // C. Scrollable Bundle Contents List
        Expanded(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[Color(0xFF280C2D), Color(0xFF17061A)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: <Widget>[
                // Gold Headline (e.g. 1,200 + Gold Coin)
                if (baseBullion > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          _formatInt(baseBullion),
                          style: const TextStyle(
                            color: Color(0xFFFFC95C),
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            shadows: <Shadow>[
                              Shadow(color: Colors.black, blurRadius: 6),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          LucideIcons.coins,
                          color: AppColors.goldBright,
                          size: 28,
                        ),
                      ],
                    ),
                  ),

                // Bonus Gold Row (+50% | هدايا إضافية 600 | Icon)
                if (bonusBullion > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    color: const Color(0xFF39143F),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFF251029),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.goldBright),
                          ),
                          child: const Icon(
                            LucideIcons.coins,
                            color: AppColors.goldBright,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'هدايا إضافية ${_formatInt(bonusBullion)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF4CFF6A),
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (bonusPct > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: <Color>[
                                  Color(0xFFD93C2B),
                                  Color(0xFF9C1D13),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.goldBright),
                            ),
                            child: Text(
                              '+$bonusPct%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                // Description (if present)
                if ('${activeBundle['description_ar'] ?? ''}'.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Text(
                      '${activeBundle['description_ar']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFD5BEDB),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                // Alternating Item Rows (Icon Right | Name Center | Qty Left)
                for (int i = 0; i < rewardLines.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    color: i.isEven
                        ? const Color(0xFF220A27)
                        : const Color(0xFF2E1034),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 42,
                          height: 42,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF150819),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF9A773B),
                              width: 1.2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.asset(
                              rewardLines[i].assetPath,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Icon(
                                rewardLines[i].fallbackIcon,
                                color: AppColors.goldBright,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            rewardLines[i].name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFF3EAF7),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 58,
                          child: Text(
                            rewardLines[i].quantityText,
                            textAlign: TextAlign.left,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // D. Bottom Action Bar (Seal Badge Right | Golden Price Buy Button Center | List Icon Left)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: const BoxDecoration(
            color: Color(0xFF1F0722),
            border: Border(
              top: BorderSide(color: Color(0xFF946E33), width: 1.4),
            ),
          ),
          child: Row(
            children: <Widget>[
              // Golden Seal Badge
              _RoyalSealBadge(label: badgeText),
              const SizedBox(width: 12),

              // Main Golden Buy Button
              Expanded(
                child: InkWell(
                  key: const Key('bundle_buy_btn'),
                  onTap: _mutating ? null : () => _buyBundle(activeBundle),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[
                          Color(0xFFF2CF6A),
                          Color(0xFFC9952C),
                          Color(0xFF9E6E19),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFFF2B8),
                        width: 1.5,
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Colors.black54,
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _mutating
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.black,
                            ),
                          )
                        : Text(
                            _formatPrice(priceUsd),
                            style: const TextStyle(
                              color: Color(0xFF1F1303),
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Quick List Button
              InkWell(
                onTap: () => _openQuickBundleList(tabBundles),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 46,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFFE3BC59), Color(0xFFA77A24)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFFEAB3)),
                  ),
                  child: const Icon(
                    LucideIcons.list,
                    color: Color(0xFF231604),
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBannerSlide(Map<String, Object?> bundle) {
    final String imgUrl = '${bundle['banner_image_url'] ?? ''}'.trim();
    final int remaining =
        int.tryParse('${bundle['remaining_purchases'] ?? -1}') ?? -1;
    final String limitType = '${bundle['purchase_limit_type'] ?? 'unlimited'}';
    final String? timeLeft = _formatRemainingTime(bundle['expires_at']);

    String limitLabel;
    if (remaining < 0 || limitType == 'unlimited') {
      limitLabel = 'الكمية المتاحة للشراء: غير محدود';
    } else {
      final String period = switch (limitType) {
        'daily' => ' (يومي)',
        'weekly' => ' (أسبوعي)',
        _ => '',
      };
      limitLabel = 'الكمية المتاحة للشراء: $remaining$period';
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (imgUrl.isNotEmpty)
          Image.network(
            imgUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _buildFallbackBanner(),
            loadingBuilder: (
              BuildContext _,
              Widget child,
              ImageChunkEvent? progress,
            ) {
              if (progress == null) return child;
              return _buildFallbackBanner();
            },
          )
        else
          _buildFallbackBanner(),

        // Bottom dark gradient for readability
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                Colors.transparent,
                Color(0x55000000),
                Color(0xCC000000),
              ],
              stops: <double>[0.45, 0.78, 1.0],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),

        // Top-Left Countdown Timer Badge (when timed)
        if (timeLeft != null)
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xCC1B0A1F),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.goldBright),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    LucideIcons.clock,
                    color: AppColors.goldBright,
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    timeLeft,
                    style: const TextStyle(
                      color: Color(0xFFFFEEB8),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Remaining Purchases Text (matching Conquerors bottom-center)
        Positioned(
          bottom: 22,
          left: 16,
          right: 16,
          child: Text(
            limitLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFFF4D2),
              fontSize: 13,
              fontWeight: FontWeight.w900,
              shadows: <Shadow>[
                Shadow(color: Colors.black, blurRadius: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackBanner() {
    return Image.asset(
      'assets/images/ui/hero_summon_template.jpg',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFF42194F), Color(0xFF1A0A24)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
    );
  }
}

class _BundleRewardLine {
  const _BundleRewardLine({
    required this.name,
    required this.quantityText,
    required this.assetPath,
    required this.fallbackIcon,
  });

  final String name;
  final String quantityText;
  final String assetPath;
  final IconData fallbackIcon;
}

class _RoyalSealBadge extends StatelessWidget {
  const _RoyalSealBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      height: 60,
      child: CustomPaint(
        painter: _StarburstSealPainter(),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  color: Color(0xFF281904),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StarburstSealPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double outerR = size.width / 2;
    final double innerR = outerR * 0.84;
    const int points = 18;
    final Path path = Path();
    for (int i = 0; i < points * 2; i++) {
      final double r = i.isEven ? outerR : innerR;
      final double angle = (i * math.pi) / points;
      final double x = center.dx + r * math.cos(angle);
      final double y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    final Paint fill = Paint()
      ..shader = const RadialGradient(
        colors: <Color>[Color(0xFFFFE79E), Color(0xFFB58931)],
      ).createShader(Rect.fromCircle(center: center, radius: outerR));
    final Paint stroke = Paint()
      ..color = const Color(0xFF6B4C13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PaymentInfoTile extends StatelessWidget {
  const _PaymentInfoTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2538),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: AppColors.goldBright),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
                Text(
                  value.isEmpty ? 'غير محدد' : value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: value.isEmpty
                ? null
                : () {
                    unawaited(Clipboard.setData(ClipboardData(text: value)));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('تم نسخ $label')),
                    );
                  },
            icon: const Icon(
              LucideIcons.copy,
              size: 16,
              color: AppColors.neonTechAccent,
            ),
          ),
        ],
      ),
    );
  }
}
