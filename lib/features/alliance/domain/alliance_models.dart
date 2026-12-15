import 'package:kom/core/constants/game_assets.dart';

enum AllianceRole {
  r5,
  r4,
  r3,
  r2,
  r1;

  static AllianceRole parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'r5':
      case 'leader':
        return AllianceRole.r5;
      case 'r4':
      case 'officer':
        return AllianceRole.r4;
      case 'r3':
        return AllianceRole.r3;
      case 'r2':
        return AllianceRole.r2;
      case 'r1':
      case 'member':
      default:
        return AllianceRole.r1;
    }
  }

  String get code => name.toUpperCase();

  String get dbValue => name;

  int get weight => switch (this) {
        AllianceRole.r5 => 5,
        AllianceRole.r4 => 4,
        AllianceRole.r3 => 3,
        AllianceRole.r2 => 2,
        AllianceRole.r1 => 1,
      };

  bool get isLeader => this == AllianceRole.r5;

  bool get isOfficerOrAbove => weight >= 4;

  bool canManage(AllianceRole target) => isOfficerOrAbove && weight > target.weight;

  String get badgeAsset => GameAssets.allianceRankAsset(dbValue);

  String shortTitle({required bool isArabic}) {
    return switch (this) {
      AllianceRole.r5 => isArabic ? 'زعيم التحالف' : 'Commander',
      AllianceRole.r4 => isArabic ? 'نواب القادة' : 'Officers',
      AllianceRole.r3 => isArabic ? 'نخبة التحالف' : 'Elites',
      AllianceRole.r2 => isArabic ? 'محاربون مخضرمون' : 'Veterans',
      AllianceRole.r1 => isArabic ? 'مجندون جدد' : 'Recruits',
    };
  }

  String label({required bool isArabic}) {
    return switch (this) {
      AllianceRole.r5 => isArabic ? 'R5 • زعيم التحالف' : 'R5 • Leader',
      AllianceRole.r4 => isArabic ? 'R4 • نائب وقائد' : 'R4 • Officer',
      AllianceRole.r3 => isArabic ? 'R3 • نخبة' : 'R3 • Elite',
      AllianceRole.r2 => isArabic ? 'R2 • محارب' : 'R2 • Veteran',
      AllianceRole.r1 => isArabic ? 'R1 • مجند' : 'R1 • Recruit',
    };
  }
}

class AllianceInfo {
  const AllianceInfo({
    required this.id,
    required this.name,
    required this.tag,
    required this.leaderId,
    this.description = '',
    this.treasuryCash = 0,
    this.treasuryDarkMatter = 0,
    this.memberCount = 1,
    this.maxMembers = 22,
    this.totalPower = 0,
    this.isOpen = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String tag;
  final String description;
  final String leaderId;
  final int treasuryCash;
  final int treasuryDarkMatter;
  final int memberCount;
  final int maxMembers;
  final int totalPower;
  final bool isOpen;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isFull => memberCount >= maxMembers;

  AllianceInfo copyWith({
    String? id,
    String? name,
    String? tag,
    String? description,
    String? leaderId,
    int? treasuryCash,
    int? treasuryDarkMatter,
    int? memberCount,
    int? maxMembers,
    int? totalPower,
    bool? isOpen,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AllianceInfo(
      id: id ?? this.id,
      name: name ?? this.name,
      tag: tag ?? this.tag,
      description: description ?? this.description,
      leaderId: leaderId ?? this.leaderId,
      treasuryCash: treasuryCash ?? this.treasuryCash,
      treasuryDarkMatter: treasuryDarkMatter ?? this.treasuryDarkMatter,
      memberCount: memberCount ?? this.memberCount,
      maxMembers: maxMembers ?? this.maxMembers,
      totalPower: totalPower ?? this.totalPower,
      isOpen: isOpen ?? this.isOpen,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AllianceInfo.fromJson(Map<Object?, Object?> raw) {
    return AllianceInfo(
      id: _readString(raw['id']) ?? '',
      name: _readString(raw['name']) ?? '',
      tag: _readString(raw['tag']) ?? '',
      description: _readString(raw['description']) ?? '',
      leaderId: _readString(raw['leader_id']) ?? '',
      treasuryCash: _readInt(raw['treasury_cash']) ?? 0,
      treasuryDarkMatter: _readInt(raw['treasury_dark_matter']) ?? 0,
      memberCount: _readInt(raw['member_count']) ?? 1,
      maxMembers: _readInt(raw['max_members']) ?? 22,
      totalPower: _readInt(raw['total_power']) ?? 0,
      isOpen: raw['is_open'] is bool ? raw['is_open']! as bool : true,
      createdAt: _readDateTime(raw['created_at']),
      updatedAt: _readDateTime(raw['updated_at']),
    );
  }
}

class AllianceMember {
  const AllianceMember({
    required this.allianceId,
    required this.userId,
    required this.displayName,
    required this.accountCode,
    this.powerScore = 0,
    this.role = AllianceRole.r1,
    this.contributedCash = 0,
    this.contributedDarkMatter = 0,
    this.joinedAt,
  });

  final String allianceId;
  final String userId;
  final String displayName;
  final String accountCode;
  final int powerScore;
  final AllianceRole role;
  final int contributedCash;
  final int contributedDarkMatter;
  final DateTime? joinedAt;

  AllianceMember copyWith({
    String? allianceId,
    String? userId,
    String? displayName,
    String? accountCode,
    int? powerScore,
    AllianceRole? role,
    int? contributedCash,
    int? contributedDarkMatter,
    DateTime? joinedAt,
  }) {
    return AllianceMember(
      allianceId: allianceId ?? this.allianceId,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      accountCode: accountCode ?? this.accountCode,
      powerScore: powerScore ?? this.powerScore,
      role: role ?? this.role,
      contributedCash: contributedCash ?? this.contributedCash,
      contributedDarkMatter:
          contributedDarkMatter ?? this.contributedDarkMatter,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  factory AllianceMember.fromJson(Map<Object?, Object?> raw) {
    return AllianceMember(
      allianceId: _readString(raw['alliance_id']) ?? '',
      userId: _readString(raw['user_id']) ?? '',
      displayName: _readString(raw['display_name']) ?? 'Commander',
      accountCode: _readString(raw['account_code']) ?? '',
      powerScore: _readInt(raw['power_score']) ?? 0,
      role: AllianceRole.parse(_readString(raw['role'])),
      contributedCash: _readInt(raw['contributed_cash']) ?? 0,
      contributedDarkMatter: _readInt(raw['contributed_dark_matter']) ?? 0,
      joinedAt: _readDateTime(raw['joined_at']),
    );
  }
}

class AllianceMutationResult {
  const AllianceMutationResult({
    required this.success,
    this.allianceId,
    this.collectedCash = 0,
    this.collectedBullion = 0,
    this.activated = false,
    this.disbanded = false,
    this.serverNowUtc,
  });

  final bool success;
  final String? allianceId;
  final int collectedCash;
  final int collectedBullion;
  final bool activated;
  final bool disbanded;
  final DateTime? serverNowUtc;

  factory AllianceMutationResult.fromJson(Map<Object?, Object?> raw) {
    return AllianceMutationResult(
      success: raw['success'] is bool ? raw['success']! as bool : true,
      allianceId: _readString(raw['alliance_id']) ??
          _readString(raw['left_alliance_id']),
      collectedCash: _readInt(raw['collected_cash']) ?? 0,
      collectedBullion: _readInt(raw['collected_bullion']) ?? 0,
      activated: raw['activated'] is bool && raw['activated']! as bool,
      disbanded: raw['disbanded'] is bool && raw['disbanded']! as bool,
      serverNowUtc: _readDateTime(raw['server_now_utc']),
    );
  }
}

String? _readString(Object? value) {
  if (value is String) {
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

int? _readInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

DateTime? _readDateTime(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim())?.toUtc();
  }
  return null;
}
