import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String _kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

const Color _kBg = Color(0xFF080D18);
const Color _kCard = Color(0xFF121B2E);
const Color _kGold = Color(0xFFF2C95D);
const Color _kCyan = Color(0xFF38BDF8);
const Color _kBorder = Color(0xFF283A5A);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: _kSupabaseUrl,
    anonKey: _kSupabaseAnonKey,
  );
  runApp(const KomAdminApp());
}

class KomAdminApp extends StatelessWidget {
  const KomAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KOM Admin Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _kBg,
        colorScheme: const ColorScheme.dark(
          primary: _kGold,
          secondary: _kCyan,
          surface: _kCard,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0C1322),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _kBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _kGold, width: 1.5),
          ),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: _AdminGate(),
      ),
    );
  }
}

class _AdminGate extends StatefulWidget {
  const _AdminGate();

  @override
  State<_AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<_AdminGate> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  bool _checking = true;
  bool _isAdmin = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_verifySession());
  }

  Future<void> _verifySession() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final Session? session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      setState(() {
        _isAdmin = false;
        _checking = false;
      });
      return;
    }
    try {
      final Object? ok = await Supabase.instance.client.rpc<Object?>('is_kom_admin');
      if (ok == true) {
        setState(() {
          _isAdmin = true;
          _checking = false;
        });
      } else {
        await Supabase.instance.client.auth.signOut();
        setState(() {
          _isAdmin = false;
          _checking = false;
          _error = 'هذا الحساب لا يملك صلاحية أدمن.';
        });
      }
    } on Object catch (e) {
      setState(() {
        _isAdmin = false;
        _checking = false;
        _error = '$e';
      });
    }
  }

  Future<void> _signIn() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      await _verifySession();
    } on Object catch (e) {
      setState(() {
        _checking = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isAdmin) {
      return _AdminHome(
        onSignOut: () async {
          await Supabase.instance.client.auth.signOut();
          if (mounted) setState(() => _isAdmin = false);
        },
      );
    }
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Icon(Icons.admin_panel_settings, size: 60, color: _kGold),
                const SizedBox(height: 12),
                const Text(
                  'KOM Admin Pro — مركز القيادة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _kGold,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني للأدمن'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة المرور'),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _signIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kGold,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'دخول آمن',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminHome extends StatefulWidget {
  const _AdminHome({required this.onSignOut});
  final Future<void> Function() onSignOut;

  @override
  State<_AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<_AdminHome> {
  int _tab = 0;
  bool _loading = false;
  String? _lastError;

  Map<String, Object?> _telemetry = const <String, Object?>{};
  List<Map<String, Object?>> _requests = const <Map<String, Object?>>[];
  String _reqFilter = 'all';
  List<Map<String, Object?>> _bundles = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _players = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _auditLogs = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _sanctions = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _chatReports = const <Map<String, Object?>>[];

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _vodaCtrl = TextEditingController();
  final TextEditingController _instaCtrl = TextEditingController();
  final TextEditingController _paypalCtrl = TextEditingController();
  final TextEditingController _currencyCtrl = TextEditingController(text: 'USD');
  final TextEditingController _wpPriceCtrl = TextEditingController(text: '10');

  final TextEditingController _mailTitleCtrl = TextEditingController();
  final TextEditingController _mailBodyCtrl = TextEditingController();
  final TextEditingController _mailBullionCtrl = TextEditingController(text: '0');
  final TextEditingController _mailCashCtrl = TextEditingController(text: '0');
  final TextEditingController _mailFoodCtrl = TextEditingController(text: '0');
  final TextEditingController _mailIronCtrl = TextEditingController(text: '0');
  final TextEditingController _mailOilCtrl = TextEditingController(text: '0');
  final TextEditingController _mailTopupCtrl = TextEditingController(text: '0');

  static const List<({String key, String label})> _kQuickItems =
      <({String key, String label})>[
    (key: 'gear_mat_titanium', label: 'سبائك التيتانيوم (مادة عتاد)'),
    (key: 'gear_mat_blueprint', label: 'مخططات تكتيكية (مادة عتاد)'),
    (key: 'gear_mat_microchip', label: 'شرائح إلكترونية (مادة عتاد)'),
    (key: 'gear_mat_power_core', label: 'نواة طاقة عسكرية (مادة عتاد)'),
    (key: 'crystal_red_lv6', label: 'كريستال أحمر Lv.6'),
    (key: 'crystal_blue_lv6', label: 'كريستال أزرق Lv.6'),
    (key: 'crystal_green_lv6', label: 'كريستال أخضر Lv.6'),
    (key: 'crystal_purple_lv6', label: 'كريستال بنفسجي Lv.6'),
    (key: 'speedup_60m', label: 'تسريع 1 ساعة'),
    (key: 'speedup_3h', label: 'تسريع 3 ساعات'),
    (key: 'speedup_8h', label: 'تسريع 8 ساعات'),
    (key: 'peace_shield_24h', label: 'درع سلام 24 ساعة'),
    (key: 'anti_spy_24h', label: 'مضاد تجسس 24 ساعة'),
    (key: 'march_size_25_4h', label: 'توسعة قوات +25% (4س)'),
    (key: 'recall_all_marches', label: 'إسترجاع جميع القوات'),
    (key: 'hero_xp_book_large', label: 'كتاب خبرة بطل كبير'),
    (key: 'hero_recruit_ticket', label: 'تذكرة تجنيد أبطال'),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_refreshAll());
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade800 : Colors.green.shade800,
      ),
    );
  }

  List<Map<String, Object?>> _parseMapList(Object? raw) {
    if (raw is! List) return const <Map<String, Object?>>[];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map((Map<Object?, Object?> m) =>
            m.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v)))
        .toList();
  }

  Future<void> _refreshAll() async {
    setState(() {
      _loading = true;
      _lastError = null;
    });
    final SupabaseClient client = Supabase.instance.client;
    try {
      // 1. Live Telemetry
      final Object? tel = await client.rpc<Object?>('admin_get_live_telemetry');
      if (tel is Map) {
        _telemetry = tel.map(
          (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
        );
        final Object? ps = tel['payment_settings'];
        if (ps is Map) {
          _vodaCtrl.text = '${ps['vodafone_cash_number'] ?? ''}';
          _instaCtrl.text = '${ps['instapay_link'] ?? ''}';
          _paypalCtrl.text = '${ps['paypal_email'] ?? ''}';
          _currencyCtrl.text = '${ps['currency_label'] ?? 'USD'}';
          _wpPriceCtrl.text = '${ps['war_pass_price'] ?? 10}';
        }
      }

      // 2. Top-Up Requests
      final Object? reqs = await client.rpc<Object?>(
        'admin_list_topup_requests',
        params: <String, Object?>{'p_status': 'all'},
      );
      if (reqs is Map) _requests = _parseMapList(reqs['requests']);

      // 3. Store Bundles
      final Object? bnd = await client.rpc<Object?>('admin_list_all_bundles');
      if (bnd is Map) _bundles = _parseMapList(bnd['bundles']);

      // 4. Players
      await _searchPlayers(silent: true);

      // 5. Moderation & Audit Logs (graceful if optional RPCs not present)
      try {
        final Object? logs = await client.rpc<Object?>(
          'admin_list_audit_logs',
          params: <String, Object?>{'p_limit': 50},
        );
        if (logs is Map) {
          _auditLogs = _parseMapList(logs['logs'] ?? logs['items']);
        } else if (logs is List) {
          _auditLogs = _parseMapList(logs);
        }
      } on Object {
        // Optional.
      }
      try {
        final Object? sanc = await client.rpc<Object?>('admin_list_sanctions');
        if (sanc is Map) {
          _sanctions = _parseMapList(sanc['sanctions'] ?? sanc['items']);
        } else if (sanc is List) {
          _sanctions = _parseMapList(sanc);
        }
      } on Object {
        // Optional.
      }
      try {
        final Object? reps = await client.rpc<Object?>('admin_list_chat_reports');
        if (reps is Map) {
          _chatReports = _parseMapList(reps['reports'] ?? reps['items']);
        } else if (reps is List) {
          _chatReports = _parseMapList(reps);
        }
      } on Object {
        // Optional.
      }
    } on Object catch (e) {
      _lastError = '$e';
      _toast('خطأ في التحديث: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchPlayers({bool silent = false}) async {
    try {
      final Object? res = await Supabase.instance.client.rpc<Object?>(
        'admin_search_players',
        params: <String, Object?>{'p_query': _searchCtrl.text.trim()},
      );
      if (res is Map && mounted) {
        setState(() => _players = _parseMapList(res['players']));
      }
    } on Object catch (e) {
      if (!silent) _toast('فشل البحث: $e', isError: true);
    }
  }

  Future<void> _managePlayer(
    String uid,
    String action,
    Map<String, Object?> payload,
  ) async {
    try {
      await Supabase.instance.client.rpc<Object?>(
        'admin_manage_player',
        params: <String, Object?>{
          'p_target_user_id': uid,
          'p_action': action,
          'p_payload': payload,
        },
      );
      await _searchPlayers(silent: true);
      _toast('تم التنفيذ بنجاح!');
    } on Object catch (e) {
      _toast('فشل التنفيذ: $e', isError: true);
    }
  }

  void _openPlayerControlSheet(Map<String, Object?> p) {
    final String uid = '${p['id']}';
    final String name = '${p['display_name'] ?? 'قائد'}';
    final TextEditingController cashC = TextEditingController(text: '0');
    final TextEditingController foodC = TextEditingController(text: '0');
    final TextEditingController ironC = TextEditingController(text: '0');
    final TextEditingController oilC = TextEditingController(text: '0');
    final TextEditingController bullC = TextEditingController(text: '0');
    final TextEditingController topC = TextEditingController(text: '0');
    final TextEditingController vipC =
        TextEditingController(text: '${p['vip_level'] ?? 1}');
    final TextEditingController itemQtyC = TextEditingController(text: '10');
    String selectedItemKey = _kQuickItems.first.key;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: _kCard,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (BuildContext ctx) {
          return StatefulBuilder(
            builder: (BuildContext _, StateSetter setSheetState) {
              return DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.88,
                maxChildSize: 0.95,
                builder: (BuildContext _, ScrollController scroll) {
                  return ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'تحكم شامل: $name (HQ Lv.${p['hq_level'] ?? 1})',
                              style: const TextStyle(
                                color: _kGold,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      Text(
                        'قوة: ${p['power_score']} | ذهب: ${p['bullion']} | رصيد شحن: ${p['topup_balance']} | VIP ${p['vip_level']}',
                        style: const TextStyle(color: _kCyan, fontSize: 12),
                      ),
                      Text(
                        'كاش: ${p['cash']} | غذاء: ${p['food']} | حديد: ${p['iron']} | بترول: ${p['oil']}',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      const Divider(height: 22),

                      // Section A: Send Custom Resources / Bullion / Top-Up Balance
                      const Text(
                        'إرسال موارد / ذهب / رصيد شحن مخصص',
                        style: TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: topC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'رصيد شحن (+)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: bullC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'ذهب/سبائك (+)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: cashC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'كاش (+)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: foodC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'غذاء (+)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: ironC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'حديد (+)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: oilC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'بترول (+)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: () async {
                          await _managePlayer(uid, 'add_resources', <String, Object?>{
                            'cash': int.tryParse(cashC.text.trim()) ?? 0,
                            'food': int.tryParse(foodC.text.trim()) ?? 0,
                            'iron': int.tryParse(ironC.text.trim()) ?? 0,
                            'oil': int.tryParse(oilC.text.trim()) ?? 0,
                            'bullion': int.tryParse(bullC.text.trim()) ?? 0,
                            'topup_balance': double.tryParse(topC.text.trim()) ?? 0,
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kGold,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.send),
                        label: const Text(
                          'إرسال الموارد والرصيد للاعب',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      const Divider(height: 24),

                      // Section B: Grant ANY Bag Item (Gear Mats / Crystals / Speedups / Shields)
                      const Text(
                        'إرسال أي عنصر للحقيبة (مواد عتاد / كريستال / مسرّعات / دروع)',
                        style: TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: selectedItemKey,
                        dropdownColor: _kCard,
                        items: _kQuickItems
                            .map(
                              (({String key, String label}) it) =>
                                  DropdownMenuItem<String>(
                                value: it.key,
                                child: Text(it.label),
                              ),
                            )
                            .toList(),
                        onChanged: (String? v) {
                          if (v != null) {
                            setSheetState(() => selectedItemKey = v);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: itemQtyC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'الكمية'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () async {
                              await _managePlayer(uid, 'grant_item', <String, Object?>{
                                'item_key': selectedItemKey,
                                'quantity': int.tryParse(itemQtyC.text.trim()) ?? 1,
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _kCyan,
                              foregroundColor: Colors.black,
                            ),
                            child: const Text(
                              'إرسال العنصر',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),

                      // Section C: VIP, Shield, Clear Timers, Ban
                      const Text(
                        'إجراءات الحساب السريعة',
                        style: TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: vipC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'مستوى VIP (1-20)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => _managePlayer(uid, 'set_vip', <String, Object?>{
                              'vip_level': int.tryParse(vipC.text.trim()) ?? 1,
                            }),
                            child: const Text('تعيين VIP'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton(
                            onPressed: () => _managePlayer(
                              uid,
                              'grant_shield',
                              const <String, Object?>{'hours': 24},
                            ),
                            child: const Text('درع 24 ساعة'),
                          ),
                          OutlinedButton(
                            onPressed: () => _managePlayer(
                              uid,
                              'grant_shield',
                              const <String, Object?>{'hours': 72},
                            ),
                            child: const Text('درع 3 أيام'),
                          ),
                          OutlinedButton(
                            onPressed: () => _managePlayer(
                              uid,
                              'clear_timers',
                              const <String, Object?>{},
                            ),
                            child: const Text('إنهاء جميع المؤقتات'),
                          ),
                          ElevatedButton(
                            onPressed: () => _managePlayer(uid, 'set_ban', <String, Object?>{
                              'is_banned': p['is_banned'] != true,
                              'reason': 'قرار الإدارة',
                            }),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p['is_banned'] == true
                                  ? Colors.green
                                  : Colors.redAccent,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              p['is_banned'] == true ? 'فك الحظر' : 'حظر اللاعب',
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _openBundleEditor({Map<String, Object?>? existing}) {
    final TextEditingController titleC =
        TextEditingController(text: '${existing?['title_ar'] ?? ''}');
    final TextEditingController descC =
        TextEditingController(text: '${existing?['description_ar'] ?? ''}');
    final TextEditingController priceC =
        TextEditingController(text: '${existing?['price_topup'] ?? 5}');
    final TextEditingController badgeC =
        TextEditingController(text: '${existing?['badge_text'] ?? 'عرض مميز'}');
    final TextEditingController rewardsC = TextEditingController(
      text: existing != null
          ? jsonEncode(existing['rewards_json'] ?? const <String, Object?>{})
          : '{"bullion": 500, "items": {"speedup_60m": 10, "gear_mat_titanium": 10}}',
    );
    String limitType = '${existing?['purchase_limit_type'] ?? 'daily'}';
    bool isActive = existing?['is_active'] != false;

    unawaited(
      showDialog<void>(
        context: context,
        builder: (BuildContext ctx) {
          return StatefulBuilder(
            builder: (BuildContext _, StateSetter setDlg) {
              return AlertDialog(
                backgroundColor: _kCard,
                title: Text(
                  existing == null ? 'إنشاء حزمة جديدة' : 'تعديل الحزمة',
                  style: const TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextField(
                        controller: titleC,
                        decoration: const InputDecoration(labelText: 'اسم الحزمة'),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: descC,
                        decoration: const InputDecoration(labelText: 'وصف الحزمة'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: priceC,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'السعر'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: badgeC,
                              decoration: const InputDecoration(labelText: 'الشارة'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: limitType,
                        dropdownColor: _kCard,
                        decoration: const InputDecoration(labelText: 'حد الشراء'),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(value: 'once', child: Text('مرة واحدة')),
                          DropdownMenuItem<String>(value: 'daily', child: Text('يومي')),
                          DropdownMenuItem<String>(value: 'weekly', child: Text('أسبوعي')),
                          DropdownMenuItem<String>(value: 'unlimited', child: Text('مفتوح')),
                        ],
                        onChanged: (String? v) {
                          if (v != null) setDlg(() => limitType = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: rewardsC,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'المحتويات (JSON)',
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('مفعّلة في المتجر'),
                        value: isActive,
                        onChanged: (bool v) => setDlg(() => isActive = v),
                      ),
                    ],
                  ),
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      try {
                        final Object? parsedRewards = jsonDecode(rewardsC.text.trim());
                        await Supabase.instance.client.rpc<Object?>(
                          'admin_upsert_store_bundle',
                          params: <String, Object?>{
                            'p_id': existing?['id'],
                            'p_title_ar': titleC.text.trim(),
                            'p_title_en': titleC.text.trim(),
                            'p_desc_ar': descC.text.trim(),
                            'p_price': double.tryParse(priceC.text.trim()) ?? 5.0,
                            'p_value_pct': 400,
                            'p_badge': badgeC.text.trim(),
                            'p_limit_type': limitType,
                            'p_rewards': parsedRewards,
                            'p_is_active': isActive,
                            'p_sort_order': 10,
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _refreshAll();
                        _toast('تم حفظ الحزمة بنجاح!');
                      } on Object catch (e) {
                        _toast('خطأ في الحفظ: $e', isError: true);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kGold,
                      foregroundColor: Colors.black,
                    ),
                    child: const Text('حفظ'),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> filteredReqs = _reqFilter == 'all'
        ? _requests
        : _requests
            .where((Map<String, Object?> r) => r['status'] == _reqFilter)
            .toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E1627),
        title: const Text(
          'KOM Admin Pro',
          style: TextStyle(color: _kGold, fontWeight: FontWeight.w900),
        ),
        actions: <Widget>[
          IconButton(onPressed: _refreshAll, icon: const Icon(Icons.refresh, color: _kGold)),
          IconButton(onPressed: widget.onSignOut, icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_loading) const LinearProgressIndicator(minHeight: 2, color: _kGold),
          if (_lastError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: Colors.red.shade900,
              child: Text(_lastError!, style: const TextStyle(fontSize: 11)),
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: <Widget>[
                // 0. Live Telemetry & Maintenance
                _buildTelemetryTab(),
                // 1. Top-Ups & Payment Settings
                _buildTopupsTab(filteredReqs),
                // 2. Bundle Store CRUD Editor
                _buildBundlesTab(),
                // 3. Full Player Search & Control
                _buildPlayersTab(),
                // 4. Capital War & Mass Mail
                _buildCapitalAndMailTab(),
                // 5. Moderation & Audit Logs
                _buildAuditTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF0E1627),
        selectedItemColor: _kGold,
        unselectedItemColor: Colors.white54,
        selectedFontSize: 10,
        unselectedFontSize: 9.5,
        onTap: (int i) => setState(() => _tab = i),
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.analytics), label: 'الأداء'),
          BottomNavigationBarItem(icon: Icon(Icons.payments), label: 'الشحن'),
          BottomNavigationBarItem(icon: Icon(Icons.shopping_bag), label: 'الحزم'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'اللاعبون'),
          BottomNavigationBarItem(icon: Icon(Icons.campaign), label: 'العاصمة'),
          BottomNavigationBarItem(icon: Icon(Icons.gavel), label: 'الرقابة'),
        ],
      ),
    );
  }

  Widget _buildTelemetryTab() {
    final List<({String title, String val, IconData icon, Color color})> kpis =
        <({String title, String val, IconData icon, Color color})>[
      (title: 'إجمالي اللاعبين', val: '${_telemetry['total_players'] ?? 0}', icon: Icons.people, color: _kGold),
      (title: 'نشطون آخر ساعة', val: '${_telemetry['active_1h'] ?? 0}', icon: Icons.bolt, color: Colors.greenAccent),
      (title: 'نشطون آخر 24س', val: '${_telemetry['active_24h'] ?? 0}', icon: Icons.today, color: _kCyan),
      (title: 'الحملات النشطة الآن', val: '${_telemetry['active_marches'] ?? 0}', icon: Icons.navigation, color: Colors.orangeAccent),
      (title: 'الحشود النشطة', val: '${_telemetry['active_rallies'] ?? 0}', icon: Icons.groups, color: Colors.redAccent),
      (title: 'التحالفات', val: '${_telemetry['total_alliances'] ?? 0}', icon: Icons.shield, color: Colors.purpleAccent),
      (title: 'طلبات شحن معلّقة', val: '${_telemetry['pending_topups'] ?? 0}', icon: Icons.pending_actions, color: Colors.amber),
      (title: 'إجمالي الشحن المعتمد', val: '${_telemetry['approved_topups_sum'] ?? 0}', icon: Icons.attach_money, color: Colors.lightGreenAccent),
    ];
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: kpis.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.85,
          ),
          itemBuilder: (BuildContext _, int i) {
            final k = kpis[i];
            return Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _kCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: k.color.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(k.icon, size: 16, color: k.color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          k.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    k.val,
                    style: TextStyle(
                      color: k.color,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _kCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'مؤشرات الاقتصاد والأمان',
                style: TextStyle(color: _kGold, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text('إجمالي الذهب المتداول: ${_telemetry['total_bullion'] ?? 0}'),
              Text('إجمالي رصيد الشحن المتداول: ${_telemetry['total_topup_balance'] ?? 0}'),
              Text('الحزم المفعلة: ${_telemetry['active_bundles'] ?? 0} | بلاغات الشات: ${_telemetry['pending_chat_reports'] ?? 0} | عقوبات نشطة: ${_telemetry['active_sanctions'] ?? 0}'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopupsTab(List<Map<String, Object?>> filteredReqs) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        ExpansionTile(
          collapsedBackgroundColor: _kCard,
          backgroundColor: _kCard,
          title: const Text(
            'إعدادات الدفع (فودافون كاش / إنستا باي / PayPal / War Pass)',
            style: TextStyle(color: _kGold, fontWeight: FontWeight.w900, fontSize: 13),
          ),
          childrenPadding: const EdgeInsets.all(12),
          children: <Widget>[
            TextField(controller: _vodaCtrl, decoration: const InputDecoration(labelText: 'رقم فودافون كاش')),
            const SizedBox(height: 8),
            TextField(controller: _instaCtrl, decoration: const InputDecoration(labelText: 'رابط / حساب إنستا باي')),
            const SizedBox(height: 8),
            TextField(controller: _paypalCtrl, decoration: const InputDecoration(labelText: 'بريد / رابط PayPal')),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(child: TextField(controller: _currencyCtrl, decoration: const InputDecoration(labelText: 'العملة (USD/EGP)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _wpPriceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر War Pass'))),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () async {
                try {
                  await Supabase.instance.client.rpc<Object?>(
                    'admin_update_payment_settings',
                    params: <String, Object?>{
                      'p_vodafone': _vodaCtrl.text.trim(),
                      'p_instapay': _instaCtrl.text.trim(),
                      'p_paypal': _paypalCtrl.text.trim(),
                      'p_currency': _currencyCtrl.text.trim(),
                      'p_war_pass_price': double.tryParse(_wpPriceCtrl.text.trim()) ?? 10.0,
                    },
                  );
                  _toast('تم حفظ إعدادات الدفع بنجاح!');
                } on Object catch (e) {
                  _toast('$e', isError: true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: _kGold, foregroundColor: Colors.black),
              child: const Text('حفظ الإعدادات', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: <({String key, String label})>[
            (key: 'all', label: 'الكل (${_requests.length})'),
            (key: 'pending', label: 'معلّق'),
            (key: 'approved', label: 'مقبول'),
            (key: 'rejected', label: 'مرفوض'),
          ]
              .map(
                (({String key, String label}) f) => ChoiceChip(
                  label: Text(f.label),
                  selected: _reqFilter == f.key,
                  onSelected: (_) => setState(() => _reqFilter = f.key),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        if (filteredReqs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('لا توجد طلبات شحن في هذا القسم حالياً.')),
          )
        else
          for (final Map<String, Object?> r in filteredReqs)
            Card(
              color: _kCard,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${r['player_name']} — ${r['amount']} (${r['method']})',
                      style: const TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                    ),
                    Text('المرجع: ${r['sender_ref']} | الحالة: ${r['status']}'),
                    if ('${r['notes'] ?? ''}'.isNotEmpty)
                      Text('ملاحظة: ${r['notes']}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    if (r['status'] == 'pending') ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          ElevatedButton(
                            onPressed: () async {
                              try {
                                await Supabase.instance.client.rpc<Object?>(
                                  'admin_review_topup_request',
                                  params: <String, Object?>{
                                    'p_request_id': r['id'],
                                    'p_approve': true,
                                    'p_admin_note': 'تمت الموافقة',
                                  },
                                );
                                await _refreshAll();
                                _toast('تمت الموافقة وشحن الرصيد!');
                              } on Object catch (e) {
                                _toast('$e', isError: true);
                              }
                            },
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.black),
                            child: const Text('موافقة وشحن'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () async {
                              try {
                                await Supabase.instance.client.rpc<Object?>(
                                  'admin_review_topup_request',
                                  params: <String, Object?>{
                                    'p_request_id': r['id'],
                                    'p_approve': false,
                                    'p_admin_note': 'مرفوض من الإدارة',
                                  },
                                );
                                await _refreshAll();
                                _toast('تم رفض الطلب.');
                              } on Object catch (e) {
                                _toast('$e', isError: true);
                              }
                            },
                            child: const Text('رفض'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildBundlesTab() {
    return Scaffold(
      backgroundColor: _kBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openBundleEditor(),
        backgroundColor: _kGold,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: const Text('حزمة جديدة', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
        itemCount: _bundles.length,
        itemBuilder: (BuildContext _, int i) {
          final Map<String, Object?> b = _bundles[i];
          return Card(
            color: _kCard,
            child: ListTile(
              title: Text(
                '${b['title_ar']} (${b['price_topup']} ${_currencyCtrl.text})',
                style: const TextStyle(color: _kGold, fontWeight: FontWeight.w900),
              ),
              subtitle: Text(
                '${b['description_ar']} | ${b['is_active'] == true ? 'مفعلة' : 'متوقفة'}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.edit, color: _kCyan),
                    onPressed: () => _openBundleEditor(existing: b),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.redAccent),
                    onPressed: () async {
                      try {
                        await Supabase.instance.client.rpc<Object?>(
                          'admin_delete_store_bundle',
                          params: <String, Object?>{'p_id': b['id']},
                        );
                        await _refreshAll();
                        _toast('تم حذف الحزمة.');
                      } on Object catch (e) {
                        _toast('$e', isError: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlayersTab() {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _searchPlayers(),
                  decoration: const InputDecoration(
                    labelText: 'بحث باسم المدينة أو القائد (مثلاً: خالد)',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _searchPlayers,
                style: ElevatedButton.styleFrom(backgroundColor: _kGold, foregroundColor: Colors.black),
                child: const Text('بحث', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _players.isEmpty
              ? const Center(child: Text('لا توجد نتائج — اضغط تحديث أو تأكد من تشغيل step6_42.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _players.length,
                  itemBuilder: (BuildContext _, int i) {
                    final Map<String, Object?> p = _players[i];
                    return Card(
                      color: _kCard,
                      child: ListTile(
                        onTap: () => _openPlayerControlSheet(p),
                        leading: CircleAvatar(
                          backgroundColor: p['is_banned'] == true ? Colors.red : _kGold,
                          child: Text(
                            '${p['hq_level'] ?? 1}',
                            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
                          ),
                        ),
                        title: Text(
                          '${p['display_name']} (VIP ${p['vip_level'] ?? 1})',
                          style: const TextStyle(color: _kGold, fontWeight: FontWeight.w900),
                        ),
                        subtitle: Text(
                          'قوة: ${p['power_score']} | ذهب: ${p['bullion']} | رصيد شحن: ${p['topup_balance']}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        trailing: const Icon(Icons.tune, color: _kCyan),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCapitalAndMailTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        const Text(
          'التحكم في حرب العاصمة الملكية والمدن الـ 4',
          style: TextStyle(color: _kGold, fontWeight: FontWeight.w900, fontSize: 15),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            ElevatedButton(
              onPressed: () async {
                try {
                  await Supabase.instance.client.rpc<Object?>(
                    'admin_manage_capital_war',
                    params: <String, Object?>{'p_action': 'open_war', 'p_target_key': 'all'},
                  );
                  _toast('تم فتح حرب العاصمة والمدن الـ 4 الآن!');
                } on Object catch (e) {
                  _toast('$e', isError: true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('فتح الحرب الآن'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await Supabase.instance.client.rpc<Object?>(
                    'admin_manage_capital_war',
                    params: <String, Object?>{'p_action': 'close_war', 'p_target_key': 'all'},
                  );
                  _toast('تم إغلاق الحرب وتفعيل الدرع!');
                } on Object catch (e) {
                  _toast('$e', isError: true);
                }
              },
              child: const Text('إغلاق وتفعيل الدرع'),
            ),
            OutlinedButton(
              onPressed: () async {
                try {
                  await Supabase.instance.client.rpc<Object?>(
                    'admin_manage_capital_war',
                    params: <String, Object?>{'p_action': 'reset_ruler', 'p_target_key': 'all'},
                  );
                  _toast('تمت إعادة تعيين الحكّام!');
                } on Object catch (e) {
                  _toast('$e', isError: true);
                }
              },
              child: const Text('إعادة تعيين الحاكم'),
            ),
          ],
        ),
        const Divider(height: 28),
        const Text(
          'إرسال بريد نظام + هدايا جماعية لجميع اللاعبين',
          style: TextStyle(color: _kGold, fontWeight: FontWeight.w900, fontSize: 15),
        ),
        const SizedBox(height: 8),
        TextField(controller: _mailTitleCtrl, decoration: const InputDecoration(labelText: 'عنوان الرسالة')),
        const SizedBox(height: 8),
        TextField(controller: _mailBodyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'نص الرسالة')),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: TextField(controller: _mailBullionCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ذهب'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _mailTopupCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رصيد شحن'))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: TextField(controller: _mailCashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'كاش'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _mailFoodCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'غذاء'))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: TextField(controller: _mailIronCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'حديد'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _mailOilCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'بترول'))),
          ],
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () async {
            try {
              final Map<String, Object?> rewards = <String, Object?>{
                'bullion': int.tryParse(_mailBullionCtrl.text.trim()) ?? 0,
                'cash': int.tryParse(_mailCashCtrl.text.trim()) ?? 0,
                'food': int.tryParse(_mailFoodCtrl.text.trim()) ?? 0,
                'iron': int.tryParse(_mailIronCtrl.text.trim()) ?? 0,
                'oil': int.tryParse(_mailOilCtrl.text.trim()) ?? 0,
                'topup_balance': double.tryParse(_mailTopupCtrl.text.trim()) ?? 0,
              };
              await Supabase.instance.client.rpc<Object?>(
                'admin_send_system_mail',
                params: <String, Object?>{
                  'p_target_user_id': null,
                  'p_title_ar': _mailTitleCtrl.text.trim(),
                  'p_body_ar': _mailBodyCtrl.text.trim(),
                  'p_rewards': rewards,
                },
              );
              _toast('تم إرسال البريد والهدايا لجميع اللاعبين!');
            } on Object catch (e) {
              _toast('$e', isError: true);
            }
          },
          style: ElevatedButton.styleFrom(backgroundColor: _kGold, foregroundColor: Colors.black),
          icon: const Icon(Icons.send),
          label: const Text('إرسال للجميع', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
      ],
    );
  }

  Widget _buildAuditTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Text(
          'العقوبات النشطة (${_sanctions.length}) | بلاغات الشات (${_chatReports.length})',
          style: const TextStyle(color: _kGold, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        for (final Map<String, Object?> s in _sanctions.take(15))
          Card(
            color: _kCard,
            child: ListTile(
              title: Text('${s['sanction_type'] ?? 'عقوبة'} — ${s['reason'] ?? ''}'),
              subtitle: Text('اللاعب: ${s['target_user_id'] ?? ''}'),
            ),
          ),
        const Divider(height: 24),
        Text(
          'آخر سجلات التدقيق Audit Logs (${_auditLogs.length})',
          style: const TextStyle(color: _kCyan, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        if (_auditLogs.isEmpty)
          const Text('لا توجد سجلات تدقيق حالياً.', style: TextStyle(color: Colors.white54))
        else
          for (final Map<String, Object?> a in _auditLogs.take(30))
            ListTile(
              dense: true,
              title: Text('${a['action'] ?? a['event_type'] ?? 'action'}', style: const TextStyle(color: Colors.white)),
              subtitle: Text('${a['created_at'] ?? ''}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ),
      ],
    );
  }
}
