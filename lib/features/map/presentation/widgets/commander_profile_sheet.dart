import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PublicCommanderProfile {
  const PublicCommanderProfile({
    required this.userId,
    required this.displayName,
    required this.avatarKey,
    required this.hqLevel,
    required this.powerScore,
    required this.killCount,
    required this.vipLevel,
    this.allianceName,
    this.allianceTag,
    this.allianceRole,
    this.hqX,
    this.hqY,
    this.shieldEndsAt,
    this.royalTitleAr,
    this.royalTitleEn,
  });

  final String userId;
  final String displayName;
  final String avatarKey;
  final int hqLevel;
  final int powerScore;
  final int killCount;
  final int vipLevel;
  final String? allianceName;
  final String? allianceTag;
  final String? allianceRole;
  final int? hqX;
  final int? hqY;
  final DateTime? shieldEndsAt;
  final String? royalTitleAr;
  final String? royalTitleEn;

  factory PublicCommanderProfile.fromTile(WorldMapTile tile) {
    return PublicCommanderProfile(
      userId: tile.ownerUserId ?? '',
      displayName: tile.ownerName?.isNotEmpty == true ? tile.ownerName! : 'قائد',
      avatarKey: 'exec_gold',
      hqLevel: tile.level,
      powerScore: tile.ownerPower,
      killCount: 0,
      vipLevel: 0,
      allianceTag: tile.allianceTag,
      hqX: tile.x,
      hqY: tile.y,
      shieldEndsAt: tile.shieldEndsAtUtc,
    );
  }

  factory PublicCommanderProfile.fromJson(
    Map<Object?, Object?> raw, {
    required PublicCommanderProfile fallback,
  }) {
    String? readStr(String k) {
      final Object? v = raw[k];
      if (v == null) {
        return null;
      }
      final String s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    int readInt(String k, int def) {
      final Object? v = raw[k];
      if (v is int) {
        return v;
      }
      if (v is num) {
        return v.toInt();
      }
      return int.tryParse(v?.toString() ?? '') ?? def;
    }

    DateTime? readDate(String k) {
      final String? s = readStr(k);
      return s == null ? null : DateTime.tryParse(s)?.toUtc();
    }

    return PublicCommanderProfile(
      userId: readStr('user_id') ?? fallback.userId,
      displayName: readStr('display_name') ?? fallback.displayName,
      avatarKey: readStr('avatar_key') ?? fallback.avatarKey,
      hqLevel: readInt('hq_level', fallback.hqLevel),
      powerScore: readInt('power_score', fallback.powerScore),
      killCount: readInt('kill_count', fallback.killCount),
      vipLevel: readInt('vip_level', fallback.vipLevel),
      allianceName: readStr('alliance_name') ?? fallback.allianceName,
      allianceTag: readStr('alliance_tag') ?? fallback.allianceTag,
      allianceRole: readStr('alliance_role') ?? fallback.allianceRole,
      hqX: readInt('hq_x', fallback.hqX ?? 100),
      hqY: readInt('hq_y', fallback.hqY ?? 100),
      shieldEndsAt: readDate('shield_ends_at') ?? fallback.shieldEndsAt,
      royalTitleAr: readStr('royal_title_ar'),
      royalTitleEn: readStr('royal_title_en'),
    );
  }
}

/// Conquerors-style Commander Profile modal opened when tapping "تفاصيل"
/// on a player's HQ in the World Map radial menu.
class CommanderProfileSheet extends StatefulWidget {
  const CommanderProfileSheet({
    required this.tile,
    required this.isMyHq,
    required this.isSameAlliance,
    required this.isArabic,
    required this.serverNowUtc,
    super.key,
  });

  final WorldMapTile tile;
  final bool isMyHq;
  final bool isSameAlliance;
  final bool isArabic;
  final DateTime serverNowUtc;

  static Future<void> show(
    BuildContext context, {
    required WorldMapTile tile,
    required bool isMyHq,
    required bool isSameAlliance,
    required bool isArabic,
    required DateTime serverNowUtc,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) => CommanderProfileSheet(
        tile: tile,
        isMyHq: isMyHq,
        isSameAlliance: isSameAlliance,
        isArabic: isArabic,
        serverNowUtc: serverNowUtc,
      ),
    );
  }

  @override
  State<CommanderProfileSheet> createState() => _CommanderProfileSheetState();
}

class _CommanderProfileSheetState extends State<CommanderProfileSheet> {
  late PublicCommanderProfile _profile;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _profile = PublicCommanderProfile.fromTile(widget.tile);
    unawaited(_fetchLiveProfile());
  }

  Future<void> _fetchLiveProfile() async {
    final String? targetId = widget.tile.ownerUserId;
    if (targetId == null || targetId.isEmpty) {
      return;
    }
    setState(() => _isLoading = true);
    try {
      final Object? resp = await Supabase.instance.client.rpc<Object?>(
        'get_player_public_profile',
        params: <String, Object?>{'p_target_user_id': targetId},
      );
      if (resp is Map<Object?, Object?> && mounted) {
        setState(() {
          _profile = PublicCommanderProfile.fromJson(resp, fallback: _profile);
        });
      }
    } on Object {
      // Fallback to tile metadata gracefully (offline / test mode).
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _avatarAsset(String key) {
    switch (key.trim().toLowerCase()) {
      case 'exec_cyber':
        return GameAssets.avatarExecCyber;
      case 'exec_architect':
        return GameAssets.avatarExecArchitect;
      case 'exec_strategist':
        return GameAssets.avatarExecStrategist;
      case 'exec_gold':
      default:
        return GameAssets.avatarExecGold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final bool isShielded = _profile.shieldEndsAt != null &&
        _profile.shieldEndsAt!.isAfter(widget.serverNowUtc);
    final int coordX = _profile.hqX ?? widget.tile.x;
    final int coordY = _profile.hqY ?? widget.tile.y;
    final String coordStr = 'K1 ($coordX, $coordY)';
    final String? royalTitle =
        isArabic ? _profile.royalTitleAr : _profile.royalTitleEn;

    return SafeArea(
      top: false,
      child: Container(
        key: const Key('commander_profile_sheet'),
        margin: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 12),
        padding: const EdgeInsetsDirectional.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF141E2F),
              Color(0xFF0A0F19),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.goldPrimary.withValues(alpha: 0.85),
            width: 1.5,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColors.neonTechAccent.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Top header bar
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic ? 'ملف القائد' : 'Commander Profile',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.goldBright,
                      ),
                    ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.x,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Identity card: Avatar + Name + Alliance + VIP + Shield
              Row(
                children: <Widget>[
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.goldBright,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        _avatarAsset(_profile.avatarKey),
                        fit: BoxFit.cover,
                        errorBuilder: (
                          BuildContext _,
                          Object _,
                          StackTrace? _,
                        ) =>
                            Container(
                          color: const Color(0xFF232A38),
                          child: const Icon(
                            LucideIcons.user,
                            color: AppColors.goldBright,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                _profile.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            if (_profile.vipLevel > 0) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: <Color>[
                                      Color(0xFFC89B3C),
                                      Color(0xFF8C621B),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'VIP ${_profile.vipLevel}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (_profile.allianceTag != null &&
                            _profile.allianceTag!.isNotEmpty)
                          Row(
                            children: <Widget>[
                              if (_profile.allianceRole != null &&
                                  _profile.allianceRole!.isNotEmpty) ...<Widget>[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.asset(
                                    GameAssets.allianceRankAsset(
                                      _profile.allianceRole!,
                                    ),
                                    width: 18,
                                    height: 18,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Flexible(
                                child: Text(
                                  _profile.allianceName != null &&
                                          _profile.allianceName!.isNotEmpty
                                      ? '[${_profile.allianceTag}] ${_profile.allianceName}'
                                      : '[${_profile.allianceTag}]',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: widget.isSameAlliance
                                            ? const Color(0xFF66D9A5)
                                            : AppColors.neonTechAccent,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            isArabic ? 'بدون تحالف' : 'No Alliance',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        if (royalTitle != null &&
                            royalTitle.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            royalTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3-Column Stats Row
              Row(
                children: <Widget>[
                  Expanded(
                    child: _buildStatCard(
                      context,
                      label: isArabic ? 'مستوى المقر' : 'HQ Level',
                      value: 'Lv.${_profile.hqLevel}',
                      accent: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      context,
                      label: isArabic ? 'القوة' : 'Power',
                      value: NumberFormatter.compact(_profile.powerScore),
                      accent: const Color(0xFF5EC2FF),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      context,
                      label: isArabic ? 'القتلى' : 'Kills',
                      value: NumberFormatter.compact(_profile.killCount),
                      accent: const Color(0xFFFF7A7A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Coordinates + Copy button + Peace Shield status
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.goldBright.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.mapPin,
                      size: 16,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        coordStr,
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelMedium!.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                    if (isShielded) ...<Widget>[
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A3A52),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF5EC2FF)),
                        ),
                        child: Text(
                          isArabic ? 'درع سلام' : 'Shielded',
                          style: const TextStyle(
                            color: Color(0xFF90CAF9),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    TextButton.icon(
                      key: const Key('commander_profile_copy_coords_btn'),
                      onPressed: () {
                        unawaited(
                          Clipboard.setData(ClipboardData(text: coordStr)),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isArabic
                                  ? 'تم نسخ الإحداثيات: $coordStr'
                                  : 'Copied coordinates: $coordStr',
                            ),
                            backgroundColor: AppColors.hudPanelDark,
                          ),
                        );
                      },
                      icon: const Icon(LucideIcons.copy, size: 14),
                      label: Text(isArabic ? 'نسخ' : 'Copy'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.goldBright,
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Action buttons
              if (widget.isMyHq)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push('/profile-gear');
                  },
                  icon: const Icon(LucideIcons.shield, size: 18),
                  label: Text(
                    isArabic ? 'إدارة البروفايل والعتاد' : 'Profile & Gear',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB3842D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _buildActionChip(
                      context,
                      buttonKey: const Key('commander_profile_chat_btn'),
                      label: isArabic ? 'رسالة' : 'Message',
                      icon: LucideIcons.messageSquare,
                      color: const Color(0xFF2B6CB0),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.push('/chat');
                      },
                    ),
                    if (widget.isSameAlliance)
                      _buildActionChip(
                        context,
                        buttonKey: const Key('commander_profile_bank_btn'),
                        label: isArabic ? 'حوالة بنكية' : 'Bank Transfer',
                        icon: LucideIcons.landmark,
                        color: const Color(0xFF1F7A4C),
                        onTap: () {
                          Navigator.of(context).pop();
                          context.push('/bank');
                        },
                      )
                    else ...<Widget>[
                      _buildActionChip(
                        context,
                        buttonKey: const Key('commander_profile_spy_btn'),
                        label: isArabic ? 'تجسس' : 'Spy',
                        icon: LucideIcons.eye,
                        color: const Color(0xFF2B7A9E),
                        enabled: !isShielded,
                        onTap: () {
                          Navigator.of(context).pop();
                          unawaited(
                            MarchDispatchSheet.show(
                              context,
                              targetCoord: widget.tile.coord,
                              targetLabel: _profile.displayName,
                              marchType: MarchType.spy,
                            ),
                          );
                        },
                      ),
                      _buildActionChip(
                        context,
                        buttonKey: const Key('commander_profile_attack_btn'),
                        label: isArabic ? 'هجوم' : 'Attack',
                        icon: LucideIcons.swords,
                        color: const Color(0xFFB83232),
                        enabled: !isShielded,
                        onTap: () {
                          Navigator.of(context).pop();
                          unawaited(
                            MarchDispatchSheet.show(
                              context,
                              targetCoord: widget.tile.coord,
                              targetLabel: _profile.displayName,
                              marchType: MarchType.attack,
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF151A25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.titleSmall!.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionChip(
    BuildContext context, {
    required Key buttonKey,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: ElevatedButton.icon(
        key: buttonKey,
        onPressed: enabled ? onTap : null,
        icon: Icon(icon, size: 16),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
