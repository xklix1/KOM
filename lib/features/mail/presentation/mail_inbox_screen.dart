import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/battle_report_detail_screen.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _SystemMailItem {
  const _SystemMailItem({
    required this.id,
    required this.folder,
    required this.titleAr,
    required this.bodyAr,
    required this.rewards,
    required this.isRead,
    required this.isStarred,
    required this.rewardsClaimed,
    required this.createdAtUtc,
  });

  final String id;
  final String folder;
  final String titleAr;
  final String bodyAr;
  final Map<String, Object?> rewards;
  final bool isRead;
  final bool isStarred;
  final bool rewardsClaimed;
  final DateTime createdAtUtc;

  bool get hasUnclaimedRewards => rewards.isNotEmpty && !rewardsClaimed;

  factory _SystemMailItem.fromMap(Map<String, Object?> raw) {
    final Object? rObj = raw['rewards_json'];
    final Map<String, Object?> rewardsMap = rObj is Map
        ? rObj.map((Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v))
        : <String, Object?>{};
    return _SystemMailItem(
      id: (raw['id'] ?? '').toString(),
      folder: (raw['folder'] ?? 'system').toString(),
      titleAr: (raw['title_ar'] ?? '').toString(),
      bodyAr: (raw['body_ar'] ?? '').toString(),
      rewards: rewardsMap,
      isRead: raw['is_read'] == true,
      isStarred: raw['is_starred'] == true,
      rewardsClaimed: raw['rewards_claimed'] == true,
      createdAtUtc: DateTime.tryParse((raw['created_at'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

enum _MailFolder {
  favorites('favorites', 'قائمة المفضلة', 'Favorites', LucideIcons.star, Color(0xFF22C55E)),
  notifications('notifications', 'الإشعارات', 'Notifications', LucideIcons.bellRing, Color(0xFFD9A648)),
  system('system', 'النظام', 'System', LucideIcons.mailCheck, Color(0xFFEAB308)),
  spy('spy', 'تقارير التجسس', 'Spy Reports', LucideIcons.telescope, Color(0xFF38BDF8)),
  battle('battle', 'تقرير المعارك', 'Battle Reports', LucideIcons.swords, Color(0xFFEF4444)),
  rebel('rebel', 'تقرير المتمردين', 'Rebel Reports', LucideIcons.skull, Color(0xFFF97316));

  const _MailFolder(this.key, this.titleAr, this.titleEn, this.icon, this.accent);
  final String key;
  final String titleAr;
  final String titleEn;
  final IconData icon;
  final Color accent;

  String get assetPath => 'assets/images/ui/mail_folder_$key.png';
}

/// Conquerors-style clean 6-folder Mail Inbox screen.
class MailInboxScreen extends ConsumerStatefulWidget {
  const MailInboxScreen({super.key});

  @override
  ConsumerState<MailInboxScreen> createState() => _MailInboxScreenState();
}

class _MailInboxScreenState extends ConsumerState<MailInboxScreen> {
  List<_SystemMailItem> _systemMails = const <_SystemMailItem>[];
  bool _loadingSystem = false;
  _MailFolder? _openFolder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      unawaited(_loadSystemMails());
      unawaited(ref.read(combatControllerProvider.notifier).refreshCombat());
    });
  }

  Future<void> _loadSystemMails() async {
    if (_loadingSystem) return;
    setState(() => _loadingSystem = true);
    try {
      final SupabaseClient client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      final Object? res =
          await client.rpc<Object?>('get_player_system_mails');
      if (res is Map && res['mails'] is List) {
        final List<_SystemMailItem> parsed = <_SystemMailItem>[];
        for (final Object? item in res['mails'] as List<Object?>) {
          if (item is Map) {
            parsed.add(
              _SystemMailItem.fromMap(
                item.map((Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v)),
              ),
            );
          }
        }
        if (mounted) {
          setState(() => _systemMails = parsed);
        }
      }
    } on Object {
      // Graceful fallback if migration step6_40 not applied yet.
    } finally {
      if (mounted) {
        setState(() => _loadingSystem = false);
      }
    }
  }

  Future<void> _markAllRead() async {
    final CombatController combatNotifier =
        ref.read(combatControllerProvider.notifier);
    final List<BattleReport> unreadReports = ref
        .read(combatControllerProvider)
        .reports
        .where((BattleReport r) => !r.isRead)
        .toList();
    for (final BattleReport r in unreadReports) {
      unawaited(combatNotifier.markReportRead(r.id));
    }
    try {
      final SupabaseClient client = Supabase.instance.client;
      if (client.auth.currentUser != null) {
        await client.rpc<Object?>('mark_all_system_mails_read');
      }
    } on Object {
      // Safe no-op.
    }
    if (mounted) {
      setState(() {
        _systemMails = _systemMails
            .map(
              (_SystemMailItem m) => _SystemMailItem(
                id: m.id,
                folder: m.folder,
                titleAr: m.titleAr,
                bodyAr: m.bodyAr,
                rewards: m.rewards,
                isRead: true,
                isStarred: m.isStarred,
                rewardsClaimed: m.rewardsClaimed,
                createdAtUtc: m.createdAtUtc,
              ),
            )
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تعليم جميع الرسائل كمقروءة.')),
      );
    }
  }

  Future<void> _claimSystemMail(_SystemMailItem mail) async {
    try {
      await Supabase.instance.client.rpc<Object?>(
        'claim_system_mail_rewards',
        params: <String, Object?>{'p_mail_id': mail.id},
      );
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      await _loadSystemMails();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم استلام الجوائز بنجاح!')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر الاستلام: $e')),
        );
      }
    }
  }

  String _formatDate(DateTime dt, {required bool isArabic}) {
    final Duration diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inMinutes < 60) {
      return isArabic ? 'منذ قليل' : 'Just now';
    }
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    return '$m-$d';
  }

  List<BattleReport> _reportsForFolder(_MailFolder folder, List<BattleReport> all) {
    bool isSpy(BattleReport r) => r.reportType == 'spy';
    bool isGather(BattleReport r) => r.reportType == 'gather';
    bool isRebel(BattleReport r) =>
        !isSpy(r) &&
        !isGather(r) &&
        (r.title.contains('متمرد') ||
            r.defenderName.contains('متمرد') ||
            r.defenderName.toLowerCase().contains('rebel'));

    switch (folder) {
      case _MailFolder.favorites:
        return all.where((BattleReport r) => r.isFavorite).toList();
      case _MailFolder.notifications:
        return all.where(isGather).toList();
      case _MailFolder.system:
        return const <BattleReport>[];
      case _MailFolder.spy:
        return all.where(isSpy).toList();
      case _MailFolder.rebel:
        return all.where(isRebel).toList();
      case _MailFolder.battle:
        return all
            .where((BattleReport r) => !isSpy(r) && !isGather(r) && !isRebel(r))
            .toList();
    }
  }

  List<_SystemMailItem> _systemMailsForFolder(_MailFolder folder) {
    switch (folder) {
      case _MailFolder.favorites:
        return _systemMails.where((_SystemMailItem m) => m.isStarred).toList();
      case _MailFolder.notifications:
        return _systemMails
            .where((_SystemMailItem m) => m.folder == 'notifications')
            .toList();
      case _MailFolder.system:
        return _systemMails
            .where((_SystemMailItem m) => m.folder != 'notifications')
            .toList();
      default:
        return const <_SystemMailItem>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final CombatState combatState = ref.watch(combatControllerProvider);
    final List<BattleReport> allReports = combatState.reports;
    final TextTheme textTheme = Theme.of(context).textTheme;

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
                // 1. Rendered AAA Blank 6-Folder Mail Hub Template
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/ui/mail_hub_template.jpg',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const ColoredBox(color: Color(0xFF0A101B)),
                  ),
                ),

                // 2. Top Header Title + Top-Right Back Button (inside painted bevel)
                Positioned(
                  left: w * 0.04,
                  top: h * 0.012,
                  width: w * 0.68,
                  height: h * 0.070,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _openFolder == null
                            ? (isArabic ? 'البريد' : 'Mail')
                            : (isArabic
                                ? _openFolder!.titleAr
                                : _openFolder!.titleEn),
                        style: textTheme.titleLarge?.copyWith(
                          color: const Color(0xFFF6E7C3),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.72,
                  top: h * 0.008,
                  width: w * 0.27,
                  height: h * 0.095,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (_openFolder != null) {
                          setState(() => _openFolder = null);
                        } else {
                          Navigator.of(context).maybePop();
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: const Center(
                        child: Icon(
                          LucideIcons.arrowRight,
                          color: Color(0xFFF6E7C3),
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Six Folder Plates (mounted directly over the 6 painted plates!)
                if (_openFolder == null)
                  for (int i = 0; i < _MailFolder.values.length; i++)
                    Builder(
                      builder: (BuildContext context) {
                        final _MailFolder folder = _MailFolder.values[i];
                        final List<BattleReport> reps =
                            _reportsForFolder(folder, allReports);
                        final List<_SystemMailItem> sys =
                            _systemMailsForFolder(folder);
                        final int totalCount = reps.length + sys.length;
                        final int unreadCount = reps
                                .where((BattleReport r) => !r.isRead)
                                .length +
                            sys.where((_SystemMailItem m) => !m.isRead).length;
                        final String previewText = sys.isNotEmpty
                            ? sys.first.titleAr
                            : (reps.isNotEmpty
                                ? reps.first.title
                                : (isArabic
                                    ? 'لا توجد رسائل حالياً'
                                    : 'No messages yet'));

                        return Positioned(
                          left: w * 0.052,
                          top: h * (0.145 + i * 0.122),
                          width: w * 0.896,
                          height: h * 0.102,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: Key('mail_folder_${folder.key}'),
                              onTap: () => setState(() => _openFolder = folder),
                              borderRadius: BorderRadius.circular(10),
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  children: <Widget>[
                                    const SizedBox(width: 14),
                                    // Unread badge + Title/Preview across left/center
                                    if (unreadCount > 0) ...<Widget>[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: AppColors.statusDanger,
                                          borderRadius: AppRadii.pillRadius,
                                        ),
                                        child: Text(
                                          unreadCount > 99
                                              ? '99+'
                                              : '$unreadCount',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: <Widget>[
                                          Text(
                                            '${isArabic ? folder.titleAr : folder.titleEn} ($totalCount)',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                              color: const Color(0xFFF6E7C3),
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            previewText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: AppColors.textSecondary,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Real PNG Folder Icon seated DEAD-CENTER inside right gold ring
                                    SizedBox(
                                      width: w * 0.140,
                                      child: Center(
                                        child: ClipOval(
                                          child: Image.asset(
                                            folder.assetPath,
                                            width: (h * 0.062).clamp(36.0, 48.0),
                                            height:
                                                (h * 0.062).clamp(36.0, 48.0),
                                            fit: BoxFit.cover,
                                            errorBuilder: (
                                              BuildContext _,
                                              Object _,
                                              StackTrace? _,
                                            ) =>
                                                Icon(
                                              folder.icon,
                                              color: folder.accent,
                                              size: 24,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: w * 0.048),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                else
                  // Open Folder Detail List inside a clean dark tactical drawer
                  Positioned(
                    left: w * 0.03,
                    right: w * 0.03,
                    top: h * 0.125,
                    bottom: h * 0.02,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xF20A111D),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.goldPrimary.withValues(alpha: 0.7),
                          width: 1.4,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildFolderDetail(
                        context,
                        _openFolder!,
                        allReports,
                        isArabic,
                      ),
                    ),
                  ),

                // 4. Bottom 2 Action Plates (Refresh + Read All)
                if (_openFolder == null) ...<Widget>[
                  Positioned(
                    left: w * 0.072,
                    top: h * 0.916,
                    width: w * 0.398,
                    height: h * 0.056,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _loadSystemMails,
                        borderRadius: BorderRadius.circular(8),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isArabic ? 'تحديث البريد' : 'Refresh',
                              style: textTheme.labelLarge?.copyWith(
                                color: const Color(0xFFF6E7C3),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.528,
                    top: h * 0.916,
                    width: w * 0.398,
                    height: h * 0.056,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('mail_mark_all_read_button'),
                        onTap: _markAllRead,
                        borderRadius: BorderRadius.circular(8),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isArabic ? 'قراءة الكل' : 'Read All',
                              style: textTheme.labelLarge?.copyWith(
                                color: const Color(0xFF1F1200),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFolderDetail(
    BuildContext context,
    _MailFolder folder,
    List<BattleReport> allReports,
    bool isArabic,
  ) {
    final List<BattleReport> reps = _reportsForFolder(folder, allReports);
    final List<_SystemMailItem> sys = _systemMailsForFolder(folder);
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (reps.isEmpty && sys.isEmpty) {
      return Center(
        child: Text(
          isArabic ? 'لا توجد رسائل في هذا المجلد حالياً.' : 'No messages here.',
          style: textTheme.bodyMedium?.copyWith(color: const Color(0xFFA69881)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        for (final _SystemMailItem m in sys)
          Card(
            color: const Color(0xFF231D15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: m.isRead
                    ? const Color(0xFF3E3426)
                    : AppColors.goldBright,
              ),
            ),
            child: ListTile(
              title: Text(
                m.titleAr,
                style: textTheme.titleSmall?.copyWith(
                  color: const Color(0xFFF5E6C8),
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  m.bodyAr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: const Color(0xFFB3A58E),
                  ),
                ),
              ),
              trailing: m.hasUnclaimedRewards
                  ? ElevatedButton(
                      onPressed: () => _claimSystemMail(m),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.goldBright,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text(
                        'استلام',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    )
                  : Text(
                      _formatDate(m.createdAtUtc, isArabic: isArabic),
                      style: textTheme.labelSmall?.copyWith(
                        color: const Color(0xFF9A8D76),
                      ),
                    ),
            ),
          ),
        for (final BattleReport r in reps)
          Card(
            color: const Color(0xFF231D15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: r.isRead
                    ? const Color(0xFF3E3426)
                    : AppColors.goldBright,
              ),
            ),
            child: ListTile(
              onTap: () {
                unawaited(
                  ref.read(combatControllerProvider.notifier).markReportRead(r.id),
                );
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext _) =>
                          BattleReportDetailScreen(report: r),
                    ),
                  ),
                );
              },
              title: Text(
                r.title,
                style: textTheme.titleSmall?.copyWith(
                  color: const Color(0xFFF5E6C8),
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${r.attackerName} -> ${r.defenderName} (${r.target.x}, ${r.target.y})',
                style: textTheme.bodySmall?.copyWith(
                  color: const Color(0xFFB3A58E),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                _formatDate(r.createdAtUtc, isArabic: isArabic),
                style: textTheme.labelSmall?.copyWith(
                  color: const Color(0xFF9A8D76),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
