import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String _kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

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
      title: 'KOM Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0F1A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF0C65A),
          secondary: Color(0xFF38BDF8),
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
      final Object? ok = await Supabase.instance.client.rpc('is_kom_admin');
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
      return _AdminHome(onSignOut: () async {
        await Supabase.instance.client.auth.signOut();
        if (mounted) setState(() => _isAdmin = false);
      });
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
                const Icon(Icons.admin_panel_settings,
                    size: 56, color: Color(0xFFF0C65A)),
                const SizedBox(height: 12),
                const Text(
                  'لوحة تحكم ملوك المال (للأدمن فقط)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني للأدمن',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _signIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF0C65A),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'دخول آمن',
                    style: TextStyle(fontWeight: FontWeight.w900),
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
  List<Map<String, Object?>> _requests = const <Map<String, Object?>>[];
  List<Map<String, Object?>> _players = const <Map<String, Object?>>[];
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _vodaCtrl = TextEditingController();
  final TextEditingController _instaCtrl = TextEditingController();
  final TextEditingController _paypalCtrl = TextEditingController();
  final TextEditingController _wpPriceCtrl = TextEditingController(text: '10');
  final TextEditingController _mailTitleCtrl = TextEditingController();
  final TextEditingController _mailBodyCtrl = TextEditingController();
  final TextEditingController _mailBullionCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    unawaited(_refreshAll());
  }

  Future<void> _refreshAll() async {
    try {
      final Object? dash =
          await Supabase.instance.client.rpc('admin_get_dashboard_overview');
      if (dash is Map && dash['payment_settings'] is Map) {
        final Map<Object?, Object?> s =
            dash['payment_settings'] as Map<Object?, Object?>;
        _vodaCtrl.text = '${s['vodafone_cash_number'] ?? ''}';
        _instaCtrl.text = '${s['instapay_link'] ?? ''}';
        _paypalCtrl.text = '${s['paypal_email'] ?? ''}';
        _wpPriceCtrl.text = '${s['war_pass_price'] ?? 10}';
      }
      final Object? reqs = await Supabase.instance.client.rpc(
        'admin_list_topup_requests',
        params: <String, Object?>{'p_status': 'all'},
      );
      if (reqs is Map && reqs['requests'] is List) {
        _requests = (reqs['requests'] as List<Object?>)
            .whereType<Map<Object?, Object?>>()
            .map((Map<Object?, Object?> m) =>
                m.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v)))
            .toList();
      }
      await _searchPlayers();
      if (mounted) setState(() {});
    } on Object {
      // Safe fallback.
    }
  }

  Future<void> _searchPlayers() async {
    final Object? res = await Supabase.instance.client.rpc(
      'admin_search_players',
      params: <String, Object?>{'p_query': _searchCtrl.text.trim()},
    );
    if (res is Map && res['players'] is List && mounted) {
      setState(() {
        _players = (res['players'] as List<Object?>)
            .whereType<Map<Object?, Object?>>()
            .map((Map<Object?, Object?> m) =>
                m.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v)))
            .toList();
      });
    }
  }

  Future<void> _reviewRequest(String id, bool approve) async {
    await Supabase.instance.client.rpc(
      'admin_review_topup_request',
      params: <String, Object?>{
        'p_request_id': id,
        'p_approve': approve,
        'p_admin_note': approve ? 'تمت الموافقة' : 'مرفوض',
      },
    );
    await _refreshAll();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(approve ? 'تمت الموافقة وشحن الرصيد!' : 'تم الرفض.')),
      );
    }
  }

  Future<void> _managePlayer(
    String uid,
    String action,
    Map<String, Object?> payload,
  ) async {
    await Supabase.instance.client.rpc(
      'admin_manage_player',
      params: <String, Object?>{
        'p_target_user_id': uid,
        'p_action': action,
        'p_payload': payload,
      },
    );
    await _searchPlayers();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تنفيذ ($action) بنجاح!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF131B2D),
        title: const Text(
          'KOM Admin Control',
          style: TextStyle(color: Color(0xFFF0C65A), fontWeight: FontWeight.w900),
        ),
        actions: <Widget>[
          IconButton(onPressed: _refreshAll, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: widget.onSignOut, icon: const Icon(Icons.logout)),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: <Widget>[
          // Tab 0: Top-Up Requests
          ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _requests.length,
            itemBuilder: (BuildContext _, int i) {
              final Map<String, Object?> r = _requests[i];
              final bool pending = r['status'] == 'pending';
              return Card(
                color: const Color(0xFF151E30),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${r['player_name']} — ${r['amount']} (${r['method']})',
                        style: const TextStyle(
                          color: Color(0xFFF0C65A),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text('المرجع: ${r['sender_ref']} | الحالة: ${r['status']}'),
                      if (pending) ...<Widget>[
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            ElevatedButton(
                              onPressed: () =>
                                  _reviewRequest('${r['id']}', true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.black,
                              ),
                              child: const Text('موافقة وشحن'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () =>
                                  _reviewRequest('${r['id']}', false),
                              child: const Text('رفض'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // Tab 1: Payment Settings & War Pass Price
          ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              TextField(
                controller: _vodaCtrl,
                decoration: const InputDecoration(
                  labelText: 'رقم فودافون كاش',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _instaCtrl,
                decoration: const InputDecoration(
                  labelText: 'رابط / حساب إنستا باي',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _paypalCtrl,
                decoration: const InputDecoration(
                  labelText: 'بريد / رابط PayPal',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _wpPriceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'سعر War Pass (من رصيد الشحن)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  await Supabase.instance.client.rpc(
                    'admin_update_payment_settings',
                    params: <String, Object?>{
                      'p_vodafone': _vodaCtrl.text.trim(),
                      'p_instapay': _instaCtrl.text.trim(),
                      'p_paypal': _paypalCtrl.text.trim(),
                      'p_currency': 'USD',
                      'p_war_pass_price':
                          double.tryParse(_wpPriceCtrl.text.trim()) ?? 10.0,
                    },
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم حفظ إعدادات الدفع بنجاح!')),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF0C65A),
                  foregroundColor: Colors.black,
                ),
                child: const Text('حفظ الإعدادات'),
              ),
            ],
          ),

          // Tab 2: Players Control
          Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'بحث باسم اللاعب',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _searchPlayers,
                      child: const Text('بحث'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _players.length,
                  itemBuilder: (BuildContext _, int i) {
                    final Map<String, Object?> p = _players[i];
                    final String uid = '${p['id']}';
                    return Card(
                      color: const Color(0xFF151E30),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${p['display_name']} | قوة: ${p['power_score']} | رصيد شحن: ${p['topup_balance']}',
                              style: const TextStyle(
                                color: Color(0xFFF0C65A),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                                OutlinedButton(
                                  onPressed: () => _managePlayer(
                                    uid,
                                    'add_resources',
                                    <String, Object?>{'topup_balance': 10},
                                  ),
                                  child: const Text('+10 رصيد'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _managePlayer(
                                    uid,
                                    'add_resources',
                                    <String, Object?>{'bullion': 1000},
                                  ),
                                  child: const Text('+1000 ذهب'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _managePlayer(
                                    uid,
                                    'grant_shield',
                                    <String, Object?>{'hours': 24},
                                  ),
                                  child: const Text('درع 24س'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _managePlayer(
                                    uid,
                                    'clear_timers',
                                    const <String, Object?>{},
                                  ),
                                  child: const Text('تصفير المؤقتات'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _managePlayer(
                                    uid,
                                    'set_ban',
                                    <String, Object?>{
                                      'is_banned': p['is_banned'] != true,
                                    },
                                  ),
                                  child: Text(
                                    p['is_banned'] == true ? 'فك حظر' : 'حظر',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),

          // Tab 3: Capital War & Global Mail Broadcast
          ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              const Text(
                'التحكم في حرب العاصمة والمدن الـ 4',
                style: TextStyle(
                  color: Color(0xFFF0C65A),
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  ElevatedButton(
                    onPressed: () async {
                      await Supabase.instance.client.rpc(
                        'admin_manage_capital_war',
                        params: <String, Object?>{
                          'p_action': 'open_war',
                          'p_target_key': 'all',
                        },
                      );
                    },
                    child: const Text('فتح حرب العاصمة الآن'),
                  ),
                  OutlinedButton(
                    onPressed: () async {
                      await Supabase.instance.client.rpc(
                        'admin_manage_capital_war',
                        params: <String, Object?>{
                          'p_action': 'close_war',
                          'p_target_key': 'all',
                        },
                      );
                    },
                    child: const Text('إغلاق وتفعيل الدرع'),
                  ),
                ],
              ),
              const Divider(height: 28),
              const Text(
                'إرسال بريد نظام + هدايا لجميع اللاعبين',
                style: TextStyle(
                  color: Color(0xFFF0C65A),
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mailTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'عنوان الرسالة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mailBodyCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'نص الرسالة',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mailBullionCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'هدية ذهب مرفقة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  final int b = int.tryParse(_mailBullionCtrl.text.trim()) ?? 0;
                  await Supabase.instance.client.rpc(
                    'admin_send_system_mail',
                    params: <String, Object?>{
                      'p_target_user_id': null,
                      'p_title_ar': _mailTitleCtrl.text.trim(),
                      'p_body_ar': _mailBodyCtrl.text.trim(),
                      'p_rewards': b > 0
                          ? jsonDecode('{"bullion": $b}')
                          : const <String, Object?>{},
                    },
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم إرسال البريد لجميع اللاعبين!')),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF0C65A),
                  foregroundColor: Colors.black,
                ),
                child: const Text('إرسال للجميع'),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (int i) => setState(() => _tab = i),
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(Icons.payments), label: 'الشحن'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الدفع'),
          NavigationDestination(icon: Icon(Icons.people), label: 'اللاعبون'),
          NavigationDestination(icon: Icon(Icons.campaign), label: 'العاصمة/بريد'),
        ],
      ),
    );
  }
}
