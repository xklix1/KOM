import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/widgets/commander_profile_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AllianceMembersRosterTab extends StatefulWidget {
  const AllianceMembersRosterTab({
    required this.alliance,
    required this.members,
    required this.currentUserId,
    required this.serverNowUtc,
    required this.isArabic,
    required this.isSubmitting,
    required this.onSetRank,
    required this.onTransferLeadership,
    required this.onKickMember,
    super.key,
  });

  final AllianceInfo alliance;
  final List<AllianceMember> members;
  final String currentUserId;
  final DateTime serverNowUtc;
  final bool isArabic;
  final bool isSubmitting;
  final Future<void> Function(String targetUserId, AllianceRole newRank)
      onSetRank;
  final Future<void> Function(String targetUserId) onTransferLeadership;
  final Future<void> Function(String targetUserId) onKickMember;

  @override
  State<AllianceMembersRosterTab> createState() =>
      _AllianceMembersRosterTabState();
}

class _AllianceMembersRosterTabState extends State<AllianceMembersRosterTab> {
  final Set<AllianceRole> _expandedRanks = <AllianceRole>{
    AllianceRole.r5,
    AllianceRole.r4,
    AllianceRole.r3,
    AllianceRole.r2,
    AllianceRole.r1,
  };

  Color _rankAccent(AllianceRole role) {
    return switch (role) {
      AllianceRole.r5 => AppColors.goldBright,
      AllianceRole.r4 => AppColors.neonTechAccent,
      AllianceRole.r3 => const Color(0xFFB36BFF),
      AllianceRole.r2 => AppColors.statusSuccess,
      AllianceRole.r1 => const Color(0xFF94A3B8),
    };
  }

  AllianceRole get _myRole {
    for (final AllianceMember m in widget.members) {
      if (m.userId == widget.currentUserId) {
        return m.role;
      }
    }
    if (widget.alliance.leaderId == widget.currentUserId) {
      return AllianceRole.r5;
    }
    return AllianceRole.r1;
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AllianceRole myRole = _myRole;

    final Map<AllianceRole, List<AllianceMember>> grouped =
        <AllianceRole, List<AllianceMember>>{
      for (final AllianceRole r in AllianceRole.values) r: <AllianceMember>[],
    };

    for (final AllianceMember m in widget.members) {
      grouped[m.role]!.add(m);
    }
    for (final List<AllianceMember> bucket in grouped.values) {
      bucket.sort(
        (AllianceMember a, AllianceMember b) =>
            b.powerScore.compareTo(a.powerScore),
      );
    }

    return Column(
      key: const Key('alliance_members_r1_r5_roster'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Tactical Summary Strip
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: <Color>[Color(0xFF141D2B), Color(0xFF0E141F)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.goldPrimary.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  myRole.badgeAsset,
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'رتبتك الحالية: ${myRole.label(isArabic: true)}'
                          : 'Your Rank: ${myRole.label(isArabic: false)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        color: _rankAccent(myRole),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      isArabic
                          ? 'الأعضاء: ${widget.members.length}/${widget.alliance.maxMembers} • اضغط على أي عضو للبروفايل أو الإدارة'
                          : 'Members: ${widget.members.length}/${widget.alliance.maxMembers} • Tap any member for profile or rank actions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Collapsible R5 -> R1 Accordion Groups
        ...AllianceRole.values.map((AllianceRole role) {
          final List<AllianceMember> bucket = grouped[role]!;
          final bool expanded = _expandedRanks.contains(role);
          final Color accent = _rankAccent(role);

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0E1522),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: bucket.isEmpty ? 0.22 : 0.55),
                  width: role == AllianceRole.r5 ? 1.5 : 1.1,
                ),
                boxShadow: <BoxShadow>[
                  if (role == AllianceRole.r5)
                    BoxShadow(
                      color: AppColors.goldPrimary.withValues(alpha: 0.14),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  InkWell(
                    key: Key('alliance_rank_header_${role.dbValue}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() {
                        if (expanded) {
                          _expandedRanks.remove(role);
                        } else {
                          _expandedRanks.add(role);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        10,
                        8,
                        10,
                        8,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.centerStart,
                          end: AlignmentDirectional.centerEnd,
                          colors: <Color>[
                            accent.withValues(alpha: 0.22),
                            const Color(0xFF101826),
                          ],
                        ),
                        borderRadius: expanded && bucket.isNotEmpty
                            ? const BorderRadius.vertical(
                                top: Radius.circular(11),
                              )
                            : BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              role.badgeAsset,
                              width: 30,
                              height: 30,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.75),
                              ),
                            ),
                            child: Text(
                              role.code,
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              role.shortTitle(isArabic: isArabic),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A0F1A),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              '${bucket.length}',
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            expanded
                                ? LucideIcons.chevronUp
                                : LucideIcons.chevronDown,
                            size: 16,
                            color: accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (expanded && bucket.isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 8),
                      child: Column(
                        children: bucket.map((AllianceMember member) {
                          return _MemberTacticalRow(
                            member: member,
                            accent: accent,
                            isMe: member.userId == widget.currentUserId,
                            canManage: member.userId != widget.currentUserId &&
                                myRole.canManage(member.role),
                            isArabic: isArabic,
                            onTap: () => _openMemberActionSheet(
                              context,
                              member: member,
                              myRole: myRole,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _openMemberActionSheet(
    BuildContext context, {
    required AllianceMember member,
    required AllianceRole myRole,
  }) {
    final bool isArabic = widget.isArabic;
    final bool isMe = member.userId == widget.currentUserId;
    final bool canManage = !isMe && myRole.canManage(member.role);
    final bool canTransfer = !isMe && myRole.isLeader;
    final Color accent = _rankAccent(member.role);

    final List<AllianceRole> assignableRanks = AllianceRole.values
        .where((AllianceRole r) => r != AllianceRole.r5 && r.weight < myRole.weight)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetCtx) {
        final TextTheme textTheme = Theme.of(sheetCtx).textTheme;
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF141E2E), Color(0xFF0A0F18)],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(
              top: BorderSide(color: AppColors.goldPrimary, width: 1.5),
            ),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.goldPrimary.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Member Identity Header
                Row(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accent, width: 1.6),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          GameAssets.avatarExecGold,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            member.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: Image.asset(
                                  member.role.badgeAsset,
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                member.role.label(isArabic: isArabic),
                                style: textTheme.labelMedium?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          NumberFormatter.compact(member.powerScore),
                          style: AppTypography.tabular(
                            textTheme.titleSmall!.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          isArabic ? 'القوة' : 'POWER',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Primary Action: View Commander Public Profile
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B2B40),
                      foregroundColor: AppColors.neonTechAccent,
                      side: BorderSide(
                        color: AppColors.neonTechAccent.withValues(alpha: 0.7),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.userCheck, size: 17),
                    label: Text(
                      isArabic ? 'عرض بروفايل القائد' : 'View Commander Profile',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      unawaited(
                        CommanderProfileSheet.show(
                          context,
                          tile: WorldMapTile(
                            x: 300,
                            y: 300,
                            tileType: WorldTileType.playerHq,
                            level: 1,
                            ownerUserId: member.userId,
                            ownerName: member.displayName,
                            ownerPower: member.powerScore,
                            allianceTag: widget.alliance.tag,
                          ),
                          isMyHq: isMe,
                          isSameAlliance: true,
                          isArabic: isArabic,
                          serverNowUtc: widget.serverNowUtc,
                        ),
                      );
                    },
                  ),
                ),

                if (canManage && assignableRanks.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  Text(
                    isArabic
                        ? 'تعديل رتبة العضو (ترقية / تنزيل)'
                        : 'Assign Rank (Promote / Demote)',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: assignableRanks.map((AllianceRole targetRank) {
                      final bool isCurrent = member.role == targetRank;
                      final Color rColor = _rankAccent(targetRank);
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: isCurrent || widget.isSubmitting
                                ? null
                                : () {
                                    Navigator.of(sheetCtx).pop();
                                    unawaited(
                                      widget.onSetRank(
                                        member.userId,
                                        targetRank,
                                      ),
                                    );
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? rColor.withValues(alpha: 0.25)
                                    : const Color(0xFF101826),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isCurrent
                                      ? rColor
                                      : rColor.withValues(alpha: 0.4),
                                  width: isCurrent ? 1.6 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.asset(
                                      targetRank.badgeAsset,
                                      width: 24,
                                      height: 24,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    targetRank.code,
                                    style: AppTypography.tabular(
                                      textTheme.labelSmall!.copyWith(
                                        color: rColor,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],

                if (canTransfer || canManage) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      if (canTransfer)
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.goldBright,
                                side: const BorderSide(
                                  color: AppColors.goldPrimary,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(LucideIcons.crown, size: 15),
                              label: Text(
                                isArabic ? 'نقل قيادة R5' : 'Transfer R5',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              onPressed: widget.isSubmitting
                                  ? null
                                  : () {
                                      Navigator.of(sheetCtx).pop();
                                      _confirmTransferLeadership(
                                        context,
                                        member,
                                      );
                                    },
                            ),
                          ),
                        ),
                      if (canTransfer && canManage) const SizedBox(width: 8),
                      if (canManage)
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.statusDanger,
                                side: BorderSide(
                                  color: AppColors.statusDanger
                                      .withValues(alpha: 0.75),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(LucideIcons.userMinus, size: 15),
                              label: Text(
                                isArabic ? 'طرد العضو' : 'Kick Member',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              onPressed: widget.isSubmitting
                                  ? null
                                  : () {
                                      Navigator.of(sheetCtx).pop();
                                      _confirmKick(context, member);
                                    },
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmTransferLeadership(BuildContext context, AllianceMember member) {
    final bool isArabic = widget.isArabic;
    showDialog<void>(
      context: context,
      builder: (BuildContext dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFF131B2A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.goldPrimary),
        ),
        title: Text(
          isArabic ? 'تأكيد نقل قيادة التحالف (R5)' : 'Transfer R5 Leadership',
          style: const TextStyle(color: AppColors.goldBright),
        ),
        content: Text(
          isArabic
              ? 'هل أنت متأكد من نقل قيادة التحالف (R5) إلى "${member.displayName}"؟ ستتحول رتبتك تلقائياً إلى R4.'
              : 'Transfer R5 Leadership to "${member.displayName}"? Your rank will automatically become R4.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.goldPrimary,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              unawaited(widget.onTransferLeadership(member.userId));
            },
            child: Text(isArabic ? 'تأكيد النقل' : 'Confirm Transfer'),
          ),
        ],
      ),
    );
  }

  void _confirmKick(BuildContext context, AllianceMember member) {
    final bool isArabic = widget.isArabic;
    showDialog<void>(
      context: context,
      builder: (BuildContext dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFF131B2A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.statusDanger),
        ),
        title: Text(
          isArabic ? 'طرد عضو من التحالف' : 'Remove Alliance Member',
          style: const TextStyle(color: AppColors.statusDanger),
        ),
        content: Text(
          isArabic
              ? 'هل تريد طرد "${member.displayName}" (${member.role.code}) من التحالف؟'
              : 'Remove "${member.displayName}" (${member.role.code}) from the alliance?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              unawaited(widget.onKickMember(member.userId));
            },
            child: Text(isArabic ? 'تأكيد الطرد' : 'Confirm Kick'),
          ),
        ],
      ),
    );
  }
}

class _MemberTacticalRow extends StatelessWidget {
  const _MemberTacticalRow({
    required this.member,
    required this.accent,
    required this.isMe,
    required this.canManage,
    required this.isArabic,
    required this.onTap,
  });

  final AllianceMember member;
  final Color accent;
  final bool isMe;
  final bool canManage;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: Key('alliance_member_row_${member.userId}'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: isMe
                ? accent.withValues(alpha: 0.12)
                : const Color(0xFF131D2D),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isMe
                  ? accent.withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.8),
                        width: 1.4,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.asset(
                        GameAssets.avatarExecGold,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: -2,
                    end: -2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.statusSuccess,
                        border: Border.all(
                          color: const Color(0xFF0E1522),
                          width: 1.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            member.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (isMe) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.goldPrimary
                                  .withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              isArabic ? 'أنت' : 'YOU',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.goldBright,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isArabic
                          ? 'تبرع: ${NumberFormatter.compact(member.contributedCash)} كاش'
                          : 'Donated: ${NumberFormatter.compact(member.contributedCash)} Cash',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    NumberFormatter.compact(member.powerScore),
                    style: AppTypography.tabular(
                      textTheme.titleSmall!.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    isArabic ? 'القوة' : 'PWR',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              Icon(
                canManage ? LucideIcons.ellipsisVertical : LucideIcons.chevronLeft,
                size: 16,
                color: canManage ? accent : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
