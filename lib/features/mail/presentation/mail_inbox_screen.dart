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
      backgroundColor: const Color(0xFF17130E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF211B13),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () {
            if (_openFolder != null) {
              setState(() => _openFolder = null);
            } else {
              Navigator.of(context).maybePop();
            }
          },
          icon: const Icon(LucideIcons.chevronRight, color: AppColors.goldBright),
        ),
        title: Text(
          _openFolder == null
              ? (isArabic ? 'البريد' : 'Mail')
              : (isArabic ? _openFolder!.titleAr : _openFolder!.titleEn),
          style: textTheme.titleLarge?.copyWith(
            color: AppColors.goldBright,
            fontWeight: FontWeight.w900,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Container(
            height: 1.5,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Colors.transparent,
                  AppColors.goldBright,
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ),
      body: _openFolder == null
          ? _buildFolderList(context, allReports, isArabic)
          : _buildFolderDetail(context, _openFolder!, allReports, isArabic),
      bottomNavigationBar: _openFolder == null
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 10, 24, 14),
                decoration: const BoxDecoration(
                  color: Color(0xFF1B1610),
                  border: Border(
                    top: BorderSide(color: Color(0xFF4A3C26), width: 1),
                  ),
                ),
                child: Center(
                  heightFactor: 1,
                  child: SizedBox(
                    width: 190,
                    height: 42,
                    child: OutlinedButton(
                      key: const Key('mail_mark_all_read_button'),
                      onPressed: _markAllRead,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFF3E3A34),
                        foregroundColor: Colors.white,
                        side: const BorderSide(
                          color: Color(0xFF8B7D65),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        isArabic ? 'قراءة الكل' : 'Read All',
                        style: textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildFolderList(
    BuildContext context,
    List<BattleReport> allReports,
    bool isArabic,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return ListView.separated(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
      itemCount: _MailFolder.values.length,
      separatorBuilder: (BuildContext _, int _) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFF32291D),
      ),
      itemBuilder: (BuildContext context, int index) {
        final _MailFolder folder = _MailFolder.values[index];
        final List<BattleReport> reps = _reportsForFolder(folder, allReports);
        final List<_SystemMailItem> sys = _systemMailsForFolder(folder);
        final int totalCount = reps.length + sys.length;
        final int unreadCount =
            reps.where((BattleReport r) => !r.isRead).length +
                sys.where((_SystemMailItem m) => !m.isRead).length;

        String preview = '';
        String timeLabel = '';
        if (folder == _MailFolder.favorites) {
          timeLabel = isArabic ? 'الكمية : $totalCount' : 'Count: $totalCount';
        } else if (sys.isNotEmpty) {
          preview = sys.first.titleAr;
          timeLabel = _formatDate(sys.first.createdAtUtc, isArabic: isArabic);
        } else if (reps.isNotEmpty) {
          final BattleReport latest = reps.first;
          preview = latest.title;
          timeLabel = _formatDate(latest.createdAtUtc, isArabic: isArabic);
        } else {
          timeLabel = isArabic ? 'لا يوجد' : 'Empty';
        }

        return InkWell(
          key: Key('mail_folder_${folder.key}'),
          onTap: () => setState(() => _openFolder = folder),
          child: Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            color: const Color(0xFF1D1812),
            child: Row(
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: <Color>[Color(0xFF3A3122), Color(0xFF1B150E)],
                        ),
                        border: Border.all(
                          color: const Color(0xFF6B593B),
                          width: 1.4,
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Image.asset(
                        folder.assetPath,
                        fit: BoxFit.contain,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) => Icon(
                          folder.icon,
                          color: folder.accent,
                          size: 28,
                        ),
                      ),
                    ),
                    if (unreadCount > 0)
                      PositionedDirectional(
                        top: -2,
                        end: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusDanger,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              isArabic ? folder.titleAr : folder.titleEn,
                              style: textTheme.titleMedium?.copyWith(
                                color: const Color(0xFFF3E4C6),
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            timeLabel,
                            style: textTheme.labelMedium?.copyWith(
                              color: const Color(0xFFB5A589),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (preview.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 5),
                        Text(
                          preview,
                          style: textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFA69881),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
