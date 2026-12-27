import 'dart:async';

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
    (key: 'all', label: 'الكل'),
    (key: 'value', label: 'القيمة'),
    (key: 'offer', label: 'العروض'),
    (key: 'hero', label: 'الأبطال'),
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
    final List<Map<String, Object?>> list = catKey == 'all'
        ? List<Map<String, Object?>>.from(_bundles)
        : _bundles.where((Map<String, Object?> b) {
            final String c = '${b['category'] ?? 'value'}'.trim().toLowerCase();
            return c == catKey;
          }).toList();
    list.sort((Map<String, Object?> a, Map<String, Object?> b) {
      final double pa = double.tryParse('${a['price_topup'] ?? 0}') ?? 0;
      final double pb = double.tryParse('${b['price_topup'] ?? 0}') ?? 0;
      return pa.compareTo(pb);
    });
    return list;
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
    final List<Map<String, Object?>> tabBundles =
        isCumulativeTab ? const <Map<String, Object?>>[] : _bundlesForTab(_selectedTabIndex);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF09101D),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              // 1. Royal Navy & Gold Top Header Bar
              _buildTopHeader(context),

              // 2. Category Tabs (الكل | القيمة | العروض | الأبطال | الشحن التراكمي)
              _buildCategoryTabs(),

              // 3. Body (AAA Navy-Gold Bundle Cards or 7-Tier Cumulative Top-Up)
              Expanded(
                child: isCumulativeTab
                    ? CumulativeTopupTabView(onOpenTopup: _openTopupSheet)
                    : _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.goldBright,
                            ),
                          )
                        : tabBundles.isEmpty
                            ? _buildEmptyTabState()
                            : _buildBundleCardsList(tabBundles),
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
      height: 46,
      decoration: const BoxDecoration(
        color: Color(0xFF0E1728),
        border: Border(
          bottom: BorderSide(color: Color(0xFF6B5027), width: 1.2),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < _tabs.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: InkWell(
                  key: Key('store_tab_$i'),
                  onTap: () => _selectTab(i),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: _selectedTabIndex == i
                          ? const LinearGradient(
                              colors: <Color>[
                                Color(0xFFE8BE5A),
                                Color(0xFFAA7B22),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            )
                          : null,
                      color: _selectedTabIndex == i
                          ? null
                          : const Color(0xFF152238),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _selectedTabIndex == i
                            ? const Color(0xFFFFF1BA)
                            : const Color(0xFF2B3E5F),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _tabs[i].label,
                      style: TextStyle(
                        color: _selectedTabIndex == i
                            ? const Color(0xFF171004)
                            : const Color(0xFFCBD8EE),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBundleCardsList(List<Map<String, Object?>> tabBundles) {
    return RefreshIndicator(
      color: AppColors.goldBright,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: <Widget>[
          // Compact Cumulative Top-Up Teaser Banner -> jumps to Tab 4
          InkWell(
            onTap: () => _selectTab(_tabs.length - 1),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF233960), Color(0xFF101B30)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.goldBright, width: 1.3),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(LucideIcons.crown, color: AppColors.goldBright, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '🎁 هدايا الشحن التراكمي (7 مستويات: \$1 ← \$100)',
                          style: TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'كل شحنة تفتح لك جوائز إضافية مجانية — اضغط لعرض واستلام هداياك!',
                          style: TextStyle(
                            color: Color(0xFFCFDDF5),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.chevronLeft, color: AppColors.goldBright, size: 18),
                ],
              ),
            ),
          ),

          // Royal Navy & Gold AAA Bundle Cards
          for (final Map<String, Object?> bundle in tabBundles)
            _buildAaaBundleCard(bundle),
        ],
      ),
    );
  }

  Widget _buildAaaBundleCard(Map<String, Object?> bundle) {
    final double priceUsd =
        double.tryParse('${bundle['price_topup'] ?? 0}') ?? 0;
    final bool isFeaturedLowPrice = priceUsd <= 2.01;
    final Object? rawRewards = bundle['rewards_json'];
    final int baseBullion = rawRewards is Map
        ? (int.tryParse('${rawRewards['bullion'] ?? 0}') ?? 0)
        : 0;
    final int bonusBullion = int.tryParse('${bundle['bonus_bullion'] ?? 0}') ?? 0;
    final int totalGold = baseBullion > 0 ? baseBullion : bonusBullion;
    final String badgeText = '${bundle['badge_text'] ?? 'عرض مميز'}';
    final String limitType = '${bundle['purchase_limit_type'] ?? 'unlimited'}';
    final String limitLabel = switch (limitType) {
      'one_time' => 'مرة واحدة',
      'daily' => 'يومية',
      'weekly' => 'أسبوعية',
      _ => 'مفتوحة',
    };
    final List<_BundleRewardLine> rewardLines = _extractRewardLines(bundle);
    final String? remaining = _formatRemainingTime(bundle['expires_at']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isFeaturedLowPrice
              ? const <Color>[Color(0xFF1F2D49), Color(0xFF0E1728)]
              : const <Color>[Color(0xFF152036), Color(0xFF0B1220)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFeaturedLowPrice
              ? AppColors.goldBright
              : const Color(0xFF6B532A),
          width: isFeaturedLowPrice ? 1.7 : 1.2,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Top Row: Badges + Title + Buy Price CTA
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: <Color>[
                                  Color(0xFFD93C2B),
                                  Color(0xFF991B1B),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: AppColors.goldBright),
                            ),
                            child: Text(
                              badgeText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A1220),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: const Color(0xFF33476A),
                              ),
                            ),
                            child: Text(
                              limitLabel,
                              style: const TextStyle(
                                color: Color(0xFFB8C7E0),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (remaining != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2B1B0A),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '⏳ $remaining',
                                style: const TextStyle(
                                  color: AppColors.goldBright,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${bundle['title_ar'] ?? ''}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if ('${bundle['description_ar'] ?? ''}'.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            '${bundle['description_ar']}',
                            style: const TextStyle(
                              color: Color(0xFFB8C7E0),
                              fontSize: 11,
                              height: 1.3,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Golden Price & Instant Buy Button
                InkWell(
                  onTap: _mutating ? null : () => _buyBundle(bundle),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 88),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[
                          Color(0xFFF3D272),
                          Color(0xFFC9952C),
                          Color(0xFF9C6C17),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFFF3C4),
                        width: 1.3,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          _formatPrice(priceUsd),
                          style: const TextStyle(
                            color: Color(0xFF1A1003),
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'شراء الآن',
                          style: TextStyle(
                            color: Color(0xFF2B1B05),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Gold Bullion Highlight Bar
            if (totalGold > 0) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF241B0B),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.goldPrimary.withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.coins,
                      color: AppColors.goldBright,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_formatInt(totalGold)} سبائك ذهب فورية',
                      style: const TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Compact AAA Rewards Grid (2 columns via Wrap)
            if (rewardLines.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: rewardLines.map((_BundleRewardLine line) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A1220),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: const Color(0xFF2B3E5F),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Image.asset(
                            line.assetPath,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Icon(
                              line.fallbackIcon,
                              color: AppColors.goldBright,
                              size: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          line.name,
                          style: const TextStyle(
                            color: Color(0xFFE4ECF8),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '×${line.quantityText}',
                          style: const TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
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
