import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Dedicated Alliance Rallies live panel ("الحشود النشطة") mounted inside the
/// Alliance War Room tab so members can inspect countdowns, participants (max 10),
/// join rallies with heroes/troops, or cancel (leader only).
class AllianceRalliesPanel extends ConsumerStatefulWidget {
  const AllianceRalliesPanel({
    required this.currentUserId,
    required this.isArabic,
    super.key,
  });

  final String currentUserId;
  final bool isArabic;

  @override
  ConsumerState<AllianceRalliesPanel> createState() =>
      _AllianceRalliesPanelState();
}

class _AllianceRalliesPanelState extends ConsumerState<AllianceRalliesPanel> {
  Timer? _ticker;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      unawaited(ref.read(combatControllerProvider.notifier).refreshCombat());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _cancelRally(String rallyId) async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      await Supabase.instance.client.rpc<Object?>(
        'cancel_world_rally',
        params: <String, Object?>{'p_rally_id': rallyId},
      );
      await ref.read(combatControllerProvider.notifier).refreshCombat();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isArabic ? 'تم إلغاء الحشد بنجاح.' : 'Rally cancelled.',
            ),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CombatState combatState = ref.watch(combatControllerProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<WorldRally> activeRallies = combatState.rallies
        .where((WorldRally r) => r.status == 'preparing' || r.status == 'marching')
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141B29),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFF8C42).withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(LucideIcons.users, color: Color(0xFFFF8C42), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isArabic
                      ? 'حشود التحالف النشطة (${activeRallies.length})'
                      : 'Active Alliance Rallies (${activeRallies.length})',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                tooltip: isArabic ? 'تحديث' : 'Refresh',
                onPressed: () => unawaited(
                  ref.read(combatControllerProvider.notifier).refreshCombat(),
                ),
                icon: const Icon(
                  LucideIcons.refreshCw,
                  size: 16,
                  color: AppColors.goldBright,
                ),
              ),
            ],
          ),
          if (activeRallies.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                isArabic
                    ? 'لا توجد حشود نشطة حالياً. أطلق حشداً على معسكر متمردين أو عدو من خريطة العالم ليظهر هنا وينضم إليه أعضاء التحالف.'
                    : 'No active rallies right now. Launch a rally from the World Map for alliance members to join.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            for (final WorldRally rally in activeRallies) ...<Widget>[
              const SizedBox(height: 8),
              Builder(
                builder: (BuildContext _) {
                  final Duration rem = rally.prepRemainingAt(nowUtc);
                  final bool isLeader =
                      rally.leaderUserId == widget.currentUserId;
                  final bool joined = rally.hasMember(widget.currentUserId);
                  final bool isFull = rally.members.length >= 10;

                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B2436),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.borderGoldDark.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${rally.leaderName} -> ${rally.targetLabel}',
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF8C42)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                rally.status == 'preparing'
                                    ? '${rem.inMinutes.toString().padLeft(2, '0')}:${(rem.inSeconds % 60).toString().padLeft(2, '0')}'
                                    : (isArabic ? 'انطلق' : 'Marching'),
                                style: AppTypography.tabular(
                                  textTheme.labelSmall!.copyWith(
                                    color: const Color(0xFFFF8C42),
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Text(
                              isArabic
                                  ? 'المشاركون: ${rally.members.length} / 10'
                                  : 'Members: ${rally.members.length} / 10',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.neonTechAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            if (rally.status == 'preparing' &&
                                !joined &&
                                !isFull)
                              ElevatedButton.icon(
                                key: Key('join_rally_btn_${rally.id}'),
                                onPressed: () {
                                  unawaited(
                                    MarchDispatchSheet.show(
                                      context,
                                      marchType: MarchType.rally,
                                      targetCoord: rally.target,
                                      targetLabel: rally.targetLabel,
                                      joinRallyId: rally.id,
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.statusSuccess,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                icon: const Icon(LucideIcons.plus, size: 14),
                                label: Text(
                                  isArabic ? 'انضمام للحشد' : 'Join Rally',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            else if (joined && !isLeader)
                              Text(
                                isArabic ? 'تم الانضمام' : 'Joined',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.statusSuccess,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            if (isLeader && rally.status == 'preparing') ...<Widget>[
                              const SizedBox(width: 6),
                              OutlinedButton(
                                onPressed: _cancelling
                                    ? null
                                    : () => _cancelRally(rally.id),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.statusDanger,
                                  side: const BorderSide(
                                    color: AppColors.statusDanger,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                                child: Text(
                                  isArabic ? 'إلغاء' : 'Cancel',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}
