import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/aaa_vault_scaffold.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Dedicated AAA screen for the Exclusive Tester Referral Event:
/// - Testers see their unique gift code, 1-tap copy, and ONLY their own stats
///   (invited count, HQ10+ count, paid count, points, 20% cashback earned).
/// - Eligible players (HQ < 10 & not yet redeemed) can enter a tester's gift
///   code to receive the instant welcome bundle (200 Bullion + 5x 15m speedups
///   + 50,000 of each resource).
/// - Public leaderboard is intentionally hidden (Admin-Only).
class TesterReferralScreen extends ConsumerStatefulWidget {
  const TesterReferralScreen({super.key});

  @override
  ConsumerState<TesterReferralScreen> createState() =>
      _TesterReferralScreenState();
}

class _TesterReferralScreenState extends ConsumerState<TesterReferralScreen> {
  final TextEditingController _codeController = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadStatus());
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadStatus() async {
    final SupabaseClient? client = _client;
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'غير متصل بالخادم حالياً.';
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dynamic res = await client.rpc<dynamic>('get_my_referral_status');
      if (!mounted) {
        return;
      }
      setState(() {
        _data = res is Map<String, dynamic>
            ? res
            : Map<String, dynamic>.from(res as Map);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _redeemCode(bool isArabic) async {
    final SupabaseClient? client = _client;
    final String code = _codeController.text.trim();
    if (client == null || code.isEmpty) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final String? deviceId = ref.read(bootControllerProvider).deviceId;
      await client.rpc<dynamic>(
        'redeem_tester_referral_code',
        params: <String, dynamic>{
          'p_code': code,
          'p_device_id': deviceId,
        },
      );
      if (!mounted) {
        return;
      }
      _codeController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text(
              isArabic
                  ? 'تم تفعيل كود الهدايا! تمت إضافة 200 ذهب + 5 مسرّعات 15د + 50K من كل مورد.'
                  : 'Gift code redeemed! +200 Bullion, 5x 15m speedups & 50K resources granted.',
            ),
          ),
        );
      await ref.read(hqControllerProvider.notifier).refreshCity();
      await _loadStatus();
    } catch (e) {
      if (!mounted) {
        return;
      }
      String msg = e.toString();
      final int colonIdx = msg.indexOf(':');
      if (msg.contains('PostgrestException') && msg.contains('message:')) {
        final RegExpMatch? m =
            RegExp(r'message:\s*([^,\)]+)').firstMatch(msg);
        if (m != null) {
          msg = m.group(1)!.trim();
          final int innerColon = msg.indexOf(':');
          if (innerColon > 0 && innerColon < 24) {
            msg = msg.substring(innerColon + 1).trim();
          }
        }
      } else if (colonIdx > 0 && colonIdx < 24) {
        msg = msg.substring(colonIdx + 1).trim();
      }
      setState(() => _error = msg);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Map<String, dynamic> event =
        (_data?['event'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final bool isLive = event['is_live'] == true;
    final int reqHq = (event['required_hq_level'] as num?)?.toInt() ?? 10;
    final num cashbackPct = (event['cashback_percent'] as num?) ?? 20;
    final int welcomeBullion =
        (event['welcome_bullion'] as num?)?.toInt() ?? 200;
    final int welcomeSpeedups =
        (event['welcome_speedups_15m'] as num?)?.toInt() ?? 5;
    final int welcomeRes =
        (event['welcome_resources'] as num?)?.toInt() ?? 50000;

    final bool isTester = _data?['is_tester'] == true;
    final String? myCode = _data?['my_code'] as String?;
    final Map<String, dynamic> myStats =
        (_data?['my_stats'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final List<dynamic> myInvitees =
        (_data?['my_invitees'] as List<dynamic>?) ?? <dynamic>[];
    final String? redeemedCode = _data?['redeemed_code'] as String?;
    final bool canRedeem = _data?['can_redeem'] == true;
    final int myHq = (_data?['my_hq_level'] as num?)?.toInt() ?? 1;

    return AaaVaultScaffold(
      title: isArabic ? 'كود الهدايا ودعوة الأصدقاء' : 'Gift & Referral Code',
      leadingActions: <Widget>[
        IconButton(
          tooltip: isArabic ? 'تحديث' : 'Refresh',
          onPressed: _loading ? null : _loadStatus,
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 18,
            color: Color(0xFFFFE59A),
          ),
        ),
      ],
      child: _loading
          ? const KomLoadingCrest()
          : ListView(
              padding: const EdgeInsets.only(bottom: 18),
              children: <Widget>[
                if (_error != null) ...<Widget>[
                  KomPanelCard(
                    borderColor: AppColors.statusDanger,
                    child: Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.statusDanger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],

                // 1. Event Status Banner
                KomPanelCard(
                  elevated: true,
                  borderColor:
                      isLive ? AppColors.goldBright : AppColors.borderGoldDark,
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.goldPrimary.withValues(alpha: 0.16),
                          border: Border.all(color: AppColors.goldBright),
                        ),
                        child: const Icon(
                          LucideIcons.gift,
                          color: AppColors.goldBright,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isArabic
                                  ? 'حدث نشر إمبراطورية العرب'
                                  : 'Arab Empire Referral Event',
                              style: textTheme.titleMedium?.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isLive
                                  ? (isArabic
                                      ? 'الحدث نشط الآن — ادخل كود الهدايا واحصل على مكافأتك الفورية!'
                                      : 'Event is LIVE — redeem a gift code for instant rewards!')
                                  : (isArabic
                                      ? 'الحدث متوقف أو لم يبدأ بعد — ترقّب إعلان الإدارة.'
                                      : 'Event is currently paused or not started yet.'),
                              style: textTheme.bodySmall?.copyWith(
                                color: isLive
                                    ? AppColors.statusSuccess
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. Redeem Gift Code Card (for invitees / new players)
                KomPanelCard(
                  borderColor: AppColors.borderGoldDark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        isArabic
                            ? 'تفعيل كود هدايا الترحيب'
                            : 'Redeem Welcome Gift Code',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isArabic
                            ? 'الهدية الفورية: $welcomeBullion ذهب + $welcomeSpeedups مسرّعات (15د) + ${NumberFormatter.compact(welcomeRes)} من كل مورد (متاح قبل الوصول لمقر Lv.$reqHq).'
                            : 'Instant Gift: $welcomeBullion Bullion + ${welcomeSpeedups}x 15m speedups + ${NumberFormatter.compact(welcomeRes)} each resource (available before HQ Lv.$reqHq).',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (redeemedCode != null)
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                AppColors.statusSuccess.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.statusSuccess
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.circleCheck,
                                color: AppColors.statusSuccess,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isArabic
                                      ? 'تم استخدام كود الدعوة: $redeemedCode بنجاح.'
                                      : 'Redeemed gift code: $redeemedCode',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: AppColors.statusSuccess,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (!canRedeem)
                        Text(
                          !isLive
                              ? (isArabic
                                  ? 'تفعيل الأكواد متاح فقط أثناء فترة الحدث.'
                                  : 'Code redemption is only open while the event is live.')
                              : (isArabic
                                  ? 'مقرك الحالي (Lv.$myHq) وصل أو تجاوز الحد المتاح لأكواد الترحيب (أقل من Lv.$reqHq).'
                                  : 'Your HQ (Lv.$myHq) has already reached Lv.$reqHq.'),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        )
                      else ...<Widget>[
                        TextField(
                          controller: _codeController,
                          textDirection: TextDirection.ltr,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            hintText: isArabic
                                ? 'أدخل كود التيستر هنا (مثال: SAIF)'
                                : 'Enter tester gift code',
                            filled: true,
                            fillColor: AppColors.bgCityGround,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.borderGoldDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        KomPrimaryButton(
                          label: _submitting
                              ? (isArabic ? 'جارٍ التفعيل...' : 'Redeeming...')
                              : (isArabic
                                  ? 'استلام هدية الترحيب'
                                  : 'Claim Welcome Gift'),
                          icon: LucideIcons.gift,
                          isExpanded: true,
                          onPressed:
                              _submitting ? null : () => _redeemCode(isArabic),
                        ),
                      ],
                    ],
                  ),
                ),

                // 3. Tester Exclusive Personal Dashboard (NO public rankings!)
                if (isTester && myCode != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  KomPanelCard(
                    elevated: true,
                    borderColor: AppColors.goldBright,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.crown,
                              color: AppColors.goldBright,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isArabic
                                    ? 'لوحة التيستر الخاصة بك'
                                    : 'Your Personal Tester Panel',
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bgCityGround,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  AppColors.goldBright.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      isArabic
                                          ? 'كود الهدايا الخاص بك'
                                          : 'Your Gift Code',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      myCode,
                                      textDirection: TextDirection.ltr,
                                      style: textTheme.titleLarge?.copyWith(
                                        color: AppColors.goldBright,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              KomAccentButton(
                                label: isArabic ? 'نسخ' : 'Copy',
                                icon: LucideIcons.copy,
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: myCode),
                                  );
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isArabic
                                              ? 'تم نسخ كودك: $myCode'
                                              : 'Copied code: $myCode',
                                        ),
                                      ),
                                    );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isArabic
                              ? '• +1 نقطة عندما يصل اللاعب المدعو لمقر Lv.$reqHq\n• +1 نقطة إضافية + $cashbackPct% رصيد متجر من أي شحنة له طوال الحدث'
                              : '• +1 pt when invitee reaches HQ Lv.$reqHq\n• +1 extra pt + $cashbackPct% store credit on every top-up during the event',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _MiniStatTile(
                                label: isArabic ? 'المدعوين' : 'Invited',
                                value: '${myStats['total_invited'] ?? 0}',
                                color: AppColors.neonTechAccent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _MiniStatTile(
                                label: isArabic ? 'مقر $reqHq+' : 'HQ$reqHq+',
                                value: '${myStats['hq10_count'] ?? 0}',
                                color: AppColors.statusSuccess,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _MiniStatTile(
                                label: isArabic ? 'نقاطك' : 'Points',
                                value: '${myStats['total_points'] ?? 0}',
                                color: AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _MiniStatTile(
                                label: isArabic ? 'رصيد 20%' : 'Cashback',
                                value:
                                    '\$${((myStats['total_cashback'] as num?) ?? 0).toStringAsFixed(2)}',
                                color: AppColors.statusSuccess,
                              ),
                            ),
                          ],
                        ),
                        if (myInvitees.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 12),
                          Text(
                            isArabic
                                ? 'اللاعبون المدعوون عبر كودك'
                                : 'Players Invited By You',
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...myInvitees.map((dynamic raw) {
                            final Map<String, dynamic> item =
                                (raw as Map).cast<String, dynamic>();
                            final bool hqDone = item['hq10_awarded'] == true;
                            final bool paidDone = item['topup_awarded'] == true;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bgCityGround
                                    .withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '${item['display_name'] ?? 'قائد'} · HQ Lv.${item['hq_level'] ?? 1}',
                                      style: textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (hqDone)
                                    const Icon(
                                      LucideIcons.circleCheck,
                                      size: 16,
                                      color: AppColors.statusSuccess,
                                    ),
                                  if (paidDone) ...<Widget>[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      LucideIcons.coins,
                                      size: 16,
                                      color: AppColors.goldBright,
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  const _MiniStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                ),
          ),
        ],
      ),
    );
  }
}
