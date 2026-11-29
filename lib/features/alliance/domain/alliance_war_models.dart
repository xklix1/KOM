class AllianceBaseInfo {
  const AllianceBaseInfo({
    required this.allianceId,
    required this.x,
    required this.y,
    this.allianceName = '',
    this.allianceTag = '',
    this.level = 1,
    this.hp = 10000,
    this.maxHp = 10000,
  });

  final String allianceId;
  final int x;
  final int y;
  final String allianceName;
  final String allianceTag;
  final int level;
  final int hp;
  final int maxHp;

  double get hpRatio => maxHp <= 0 ? 0.0 : (hp / maxHp).clamp(0.0, 1.0);

  factory AllianceBaseInfo.fromJson(Map<Object?, Object?> raw) {
    return AllianceBaseInfo(
      allianceId: (raw['alliance_id'] ?? '').toString().trim(),
      x: _toInt(raw['x']),
      y: _toInt(raw['y']),
      allianceName: (raw['alliance_name'] ?? '').toString().trim(),
      allianceTag: (raw['alliance_tag'] ?? '').toString().trim(),
      level: _toInt(raw['level'], fallback: 1),
      hp: _toInt(raw['hp'], fallback: 10000),
      maxHp: _toInt(raw['max_hp'], fallback: 10000),
    );
  }
}

class AllianceWarInfo {
  const AllianceWarInfo({
    required this.id,
    required this.attackerAllianceId,
    required this.defenderAllianceId,
    this.attackerName = '',
    this.attackerTag = '',
    this.defenderName = '',
    this.defenderTag = '',
    this.attackerPoints = 0,
    this.defenderPoints = 0,
    this.status = 'active',
    this.endsAt,
  });

  final String id;
  final String attackerAllianceId;
  final String defenderAllianceId;
  final String attackerName;
  final String attackerTag;
  final String defenderName;
  final String defenderTag;
  final int attackerPoints;
  final int defenderPoints;
  final String status;
  final DateTime? endsAt;

  factory AllianceWarInfo.fromJson(Map<Object?, Object?> raw) {
    return AllianceWarInfo(
      id: (raw['id'] ?? '').toString().trim(),
      attackerAllianceId:
          (raw['attacker_alliance_id'] ?? '').toString().trim(),
      defenderAllianceId:
          (raw['defender_alliance_id'] ?? '').toString().trim(),
      attackerName: (raw['attacker_name'] ?? '').toString().trim(),
      attackerTag: (raw['attacker_tag'] ?? '').toString().trim(),
      defenderName: (raw['defender_name'] ?? '').toString().trim(),
      defenderTag: (raw['defender_tag'] ?? '').toString().trim(),
      attackerPoints: _toInt(raw['attacker_points']),
      defenderPoints: _toInt(raw['defender_points']),
      status: (raw['status'] ?? 'active').toString().trim(),
      endsAt: DateTime.tryParse((raw['ends_at'] ?? '').toString()),
    );
  }
}

class AllianceWarHubSnapshot {
  const AllianceWarHubSnapshot({
    this.myBase,
    this.activeWars = const <AllianceWarInfo>[],
    this.allBases = const <AllianceBaseInfo>[],
  });

  final AllianceBaseInfo? myBase;
  final List<AllianceWarInfo> activeWars;
  final List<AllianceBaseInfo> allBases;

  factory AllianceWarHubSnapshot.fromJson(Map<Object?, Object?> raw) {
    final Object? myBaseObj = raw['my_base'];
    final AllianceBaseInfo? myBase = myBaseObj is Map<Object?, Object?>
        ? AllianceBaseInfo.fromJson(myBaseObj)
        : null;

    final List<AllianceWarInfo> wars = <AllianceWarInfo>[];
    final Object? warsObj = raw['active_wars'];
    if (warsObj is List<Object?>) {
      for (final Object? entry in warsObj) {
        if (entry is Map<Object?, Object?>) {
          wars.add(AllianceWarInfo.fromJson(entry));
        }
      }
    }

    final List<AllianceBaseInfo> bases = <AllianceBaseInfo>[];
    final Object? basesObj = raw['all_bases'];
    if (basesObj is List<Object?>) {
      for (final Object? entry in basesObj) {
        if (entry is Map<Object?, Object?>) {
          bases.add(AllianceBaseInfo.fromJson(entry));
        }
      }
    }

    return AllianceWarHubSnapshot(
      myBase: myBase,
      activeWars: wars,
      allBases: bases,
    );
  }
}

int _toInt(Object? val, {int fallback = 0}) {
  if (val is int) return val;
  if (val is num) return val.toInt();
  if (val is String) return int.tryParse(val.trim()) ?? fallback;
  return fallback;
}
