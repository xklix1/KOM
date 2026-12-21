import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Dynamic Admin-Managed Bundle Store & Top-Up Wallet
/// (Vodafone Cash / InstaPay / PayPal top-up requests + bundle purchases).
class BundleStoreScreen extends ConsumerStatefulWidget {
  const BundleStoreScreen({super.key});

  @override
  ConsumerState<BundleStoreScreen> createState() => _BundleStoreScreenState();
}

class _BundleStoreScreenState extends ConsumerState<BundleStoreScreen> {
  bool _loading = true;
  bool _mutating = false;
  double _topupBalance = 0;
  String _currency = 'USD';
  String _vodafone = '';
  String _instapay = '';
  String _paypal = '';
  int _selectedStoreTab = 0;
  List<Map<String, Object?>> _bundles = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _requests = const <Map<String, Object?>>[];

  List<Map<String, Object?>> _filteredBundles() {
    if (_selectedStoreTab == 0) return _bundles;
    return _bundles.where((Map<String, Object?> b) {
      final String hay =
          '${b['category'] ?? ''} ${b['title_ar'] ?? ''} ${b['description_ar'] ?? ''} ${b['badge_ar'] ?? ''}'
              .toLowerCase();
      return switch (_selectedStoreTab) {
        1 => hay.contains('vip') || hay.contains('ملكي') || hay.contains('نخب'),
        2 => hay.contains('حرب') ||
            hay.contains('عتاد') ||
            hay.contains('درع') ||
            hay.contains('قوة') ||
            hay.contains('war') ||
            hay.contains('gear') ||
            hay.contains('shield'),
        3 => hay.contains('موارد') ||
            hay.contains('تسريع') ||
            hay.contains('ذهب') ||
            hay.contains('سبائك') ||
            hay.contains('resource') ||
            hay.contains('speedup'),
        _ => true,
      };
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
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
                b.map((Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v)),
              );
            }
          }
        }
        final List<Map<String, Object?>> parsedReqs = <Map<String, Object?>>[];
        if (res['my_requests'] is List) {
          for (final Object? r in res['my_requests'] as List<Object?>) {
            if (r is Map) {
              parsedReqs.add(
                r.map((Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v)),
              );
            }
          }
        }
        setState(() {
          _topupBalance =
              double.tryParse('${res['topup_balance'] ?? 0}') ?? 0.0;
          _currency = '${settings['currency_label'] ?? 'USD'}';
          _vodafone = '${settings['vodafone_cash_number'] ?? ''}';
          _instapay = '${settings['instapay_link'] ?? ''}';
          _paypal = '${settings['paypal_email'] ?? ''}';
          _bundles = parsedBundles;
          _requests = parsedReqs;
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
                        'شحن رصيد المحفظة (فودافون كاش / إنستا باي / PayPal)',
                        style: TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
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
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'المبلغ المحوّل ($_currency)',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(
                          labelText: 'رقم المحفظة / الحساب المحوّل منه أو رقم العملية',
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
    final TextTheme tt = Theme.of(context).textTheme;
    const List<String> storeTabs = <String>[
      'الكل',
      'حزم VIP',
      'حرب',
      'موارد',
      'War Pass',
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double w = constraints.maxWidth;
            final double h = constraints.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Rendered AAA Blank Store Vault Template
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/ui/bag_screen_template.jpg',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const ColoredBox(color: Color(0xFF0B111E)),
                  ),
                ),

                // 2. Top Header Title + Top-Right Back Button (inside painted bevel)
                Positioned(
                  left: w * 0.04,
                  top: h * 0.008,
                  width: w * 0.78,
                  height: h * 0.062,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'متجر الحزم ومحفظة الشحن',
                        style: tt.titleLarge?.copyWith(
                          color: const Color(0xFFF6E7C3),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.83,
                  top: h * 0.006,
                  width: w * 0.16,
                  height: h * 0.064,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(
                          LucideIcons.arrowRight,
                          color: Color(0xFFF6E7C3),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Five Painted Store Tabs (War Pass tab jumps straight to /war-pass!)
                for (int i = 0; i < storeTabs.length; i++)
                  Positioned(
                    left: w * (0.032 + i * 0.190),
                    top: h * 0.128,
                    width: w * 0.178,
                    height: h * 0.048,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('store_tab_$i'),
                        onTap: i == 4
                            ? () => context.push('/war-pass')
                            : () => setState(() => _selectedStoreTab = i),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          decoration: _selectedStoreTab == i && i != 4
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.goldBright,
                                    width: 1.4,
                                  ),
                                  color: AppColors.goldPrimary.withValues(
                                    alpha: 0.24,
                                  ),
                                )
                              : null,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              storeTabs[i],
                              style: tt.labelSmall?.copyWith(
                                color: (_selectedStoreTab == i || i == 4)
                                    ? const Color(0xFFFFF8E1)
                                    : const Color(0xFFD4C29A),
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // 4. Main Scrollable Bundles & Requests Vault (inside painted vault!)
                Positioned(
                  left: w * 0.056,
                  top: h * 0.232,
                  width: w * 0.888,
                  height: h * 0.556,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: const EdgeInsets.all(8),
                          children: <Widget>[
                            // War Pass Banner
                            InkWell(
                              onTap: () => context.push('/war-pass'),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: <Color>[
                                      Color(0xFF3A1D4D),
                                      Color(0xFF1A132B),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.goldBright,
                                    width: 1.4,
                                  ),
                                ),
                                child: const Row(
                                  children: <Widget>[
                                    Icon(
                                      LucideIcons.crown,
                                      color: AppColors.goldBright,
                                      size: 26,
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'التذكرة الملكية — War Pass (30 تير)',
                                            style: TextStyle(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'افتح البطل الأسطوري الخارق فوراً + جوائز 30 تير!',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(LucideIcons.chevronLeft, color: AppColors.goldBright),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'حزم العروض المتاحة',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),

                if (_filteredBundles().isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151E30).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.borderGoldDark.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Text(
                      'لا توجد حزم في هذا القسم حالياً.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                for (final Map<String, Object?> b
                    in _filteredBundles()) ...<Widget>[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151E30),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.borderGoldDark.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${b['title_ar'] ?? ''}',
                                style: tt.titleMedium?.copyWith(
                                  color: AppColors.goldBright,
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
                                color: AppColors.statusDanger,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${b['badge_text'] ?? '+300%'}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${b['description_ar'] ?? ''}',
                          style: tt.bodySmall?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'السعر: ${b['price_topup']} $_currency',
                              style: tt.titleSmall?.copyWith(
                                color: AppColors.neonTechAccent,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _mutating ? null : () => _buyBundle(b),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.goldBright,
                                foregroundColor: Colors.black,
                              ),
                              child: const Text(
                                'شراء من الرصيد',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                if (_requests.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  const Text(
                    'آخر طلبات الشحن',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final Map<String, Object?> r in _requests.take(5))
                    ListTile(
                      dense: true,
                      tileColor: const Color(0xFF131B2A),
                      title: Text(
                        '${r['amount']} $_currency — ${r['method']}',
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

                // 5. Bottom 2 Painted Action Plates: Available Balance + Top-Up Button
                Positioned(
                  left: w * 0.112,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${_topupBalance.toStringAsFixed(2)} $_currency',
                        style: AppTypography.tabular(
                          tt.labelLarge!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.528,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('bundle_store_topup_btn'),
                      onTap: _openTopupSheet,
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'شحن الرصيد',
                            style: tt.labelLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              shadows: const <Shadow>[
                                Shadow(color: Colors.black87, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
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
            icon: const Icon(LucideIcons.copy, size: 16, color: AppColors.neonTechAccent),
          ),
        ],
      ),
    );
  }
}
