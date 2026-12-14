import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class UnitOrderEntry {
  const UnitOrderEntry({
    required this.unitType,
    required this.tier,
    required this.count,
  });

  final UnitType unitType;
  final int tier;
  final int count;

  Map<String, Object?> toJson() => <String, Object?>{
        'unit_type': unitType.key,
        'tier': tier,
        'count': count,
      };

  factory UnitOrderEntry.fromJson(Map<Object?, Object?> raw) {
    return UnitOrderEntry(
      unitType: UnitType.fromKey(_readString(raw, const <String>['unit_type'])),
      tier: (_readInt(raw, const <String>['tier']) ?? 1).clamp(1, 10),
      count: _readInt(raw, const <String>['count']) ?? 0,
    );
  }
}

class PlayerUnitStack {
  const PlayerUnitStack({
    required this.id,
    required this.userId,
    required this.unitType,
    required this.tier,
    this.readyCount = 0,
    this.woundedCount = 0,
    this.shelteredCount = 0,
    this.marchingCount = 0,
    this.trainingCount = 0,
    this.trainingEndsAtUtc,
    this.healingCount = 0,
    this.healingEndsAtUtc,
  });

  final String id;
  final String userId;
  final UnitType unitType;
  final int tier;
  final int readyCount;
  final int woundedCount;
  final int shelteredCount;
  final int marchingCount;
  final int trainingCount;
  final DateTime? trainingEndsAtUtc;
  final int healingCount;
  final DateTime? healingEndsAtUtc;

  UnitTierStats get stats => CombatCatalog.statsFor(unitType, tier);

  bool isTrainingActiveAt(DateTime nowUtc) {
    final DateTime? ends = trainingEndsAtUtc;
    return trainingCount > 0 &&
        ends != null &&
        ends.toUtc().isAfter(nowUtc.toUtc());
  }

  bool isTrainingReadyToClaimAt(DateTime nowUtc) {
    final DateTime? ends = trainingEndsAtUtc;
    return trainingCount > 0 &&
        (ends == null || !ends.toUtc().isAfter(nowUtc.toUtc()));
  }

  bool isHealingActiveAt(DateTime nowUtc) {
    final DateTime? ends = healingEndsAtUtc;
    return healingCount > 0 &&
        ends != null &&
        ends.toUtc().isAfter(nowUtc.toUtc());
  }

  bool isHealingReadyToClaimAt(DateTime nowUtc) {
    final DateTime? ends = healingEndsAtUtc;
    return healingCount > 0 &&
        (ends == null || !ends.toUtc().isAfter(nowUtc.toUtc()));
  }

  PlayerUnitStack copyWith({
    int? readyCount,
    int? woundedCount,
    int? shelteredCount,
    int? marchingCount,
    int? trainingCount,
    DateTime? trainingEndsAtUtc,
    bool clearTrainingEnds = false,
    int? healingCount,
    DateTime? healingEndsAtUtc,
    bool clearHealingEnds = false,
  }) {
    return PlayerUnitStack(
      id: id,
      userId: userId,
      unitType: unitType,
      tier: tier,
      readyCount: readyCount ?? this.readyCount,
      woundedCount: woundedCount ?? this.woundedCount,
      shelteredCount: shelteredCount ?? this.shelteredCount,
      marchingCount: marchingCount ?? this.marchingCount,
      trainingCount: trainingCount ?? this.trainingCount,
      trainingEndsAtUtc: clearTrainingEnds
          ? null
          : (trainingEndsAtUtc ?? this.trainingEndsAtUtc),
      healingCount: healingCount ?? this.healingCount,
      healingEndsAtUtc: clearHealingEnds
          ? null
          : (healingEndsAtUtc ?? this.healingEndsAtUtc),
    );
  }

  factory PlayerUnitStack.fromJson(Map<Object?, Object?> raw) {
    return PlayerUnitStack(
      id: _readString(raw, const <String>['id']) ?? '',
      userId: _readString(raw, const <String>['user_id']) ?? '',
      unitType: UnitType.fromKey(_readString(raw, const <String>['unit_type'])),
      tier: (_readInt(raw, const <String>['tier']) ?? 1).clamp(1, 10),
      readyCount: _readInt(raw, const <String>['ready_count']) ?? 0,
      woundedCount: _readInt(raw, const <String>['wounded_count']) ?? 0,
      shelteredCount: _readInt(raw, const <String>['sheltered_count']) ?? 0,
      marchingCount: _readInt(raw, const <String>['marching_count']) ?? 0,
      trainingCount: _readInt(raw, const <String>['training_count']) ?? 0,
      trainingEndsAtUtc:
          _readDateTime(raw, const <String>['training_ends_at']),
      healingCount: _readInt(raw, const <String>['healing_count']) ?? 0,
      healingEndsAtUtc:
          _readDateTime(raw, const <String>['healing_ends_at']),
    );
  }
}

class CityDefenseState {
  const CityDefenseState({
    required this.userId,
    this.wallLevel = 1,
    this.wallHp = 2000,
    this.emergencyCenterLevel = 1,
    this.vaultLevel = 1,
    this.vaultCash = 0,
    this.hideoutLevel = 1,
    this.antiArmorTraps = 0,
    this.antiSniperTraps = 0,
    this.antiInfantryTraps = 0,
    this.shieldEndsAtUtc,
  });

  final String userId;
  final int wallLevel;
  final int wallHp;
  final int emergencyCenterLevel;
  final int vaultLevel;
  final int vaultCash;
  final int hideoutLevel;
  final int antiArmorTraps;
  final int antiSniperTraps;
  final int antiInfantryTraps;
  final DateTime? shieldEndsAtUtc;

  int get trapCapacity => 50 + wallLevel * 40;
  int get totalTraps => antiArmorTraps + antiSniperTraps + antiInfantryTraps;
  int get hospitalCapacity => 100 + emergencyCenterLevel * 120;
  int get vaultCapacity => 25000 + vaultLevel * 25000;
  int get hideoutCapacity => 40 + hideoutLevel * 35;

  int trapCount(TrapType type) {
    switch (type) {
      case TrapType.antiArmorTrap:
        return antiArmorTraps;
      case TrapType.antiSniperTrap:
        return antiSniperTraps;
      case TrapType.antiInfantryTrap:
        return antiInfantryTraps;
    }
  }

  int levelOf(DefenseStructureType type) {
    switch (type) {
      case DefenseStructureType.securityWall:
        return wallLevel;
      case DefenseStructureType.emergencyCenter:
        return emergencyCenterLevel;
      case DefenseStructureType.vault:
        return vaultLevel;
      case DefenseStructureType.hideout:
        return hideoutLevel;
    }
  }

  Duration shieldRemainingAt(DateTime nowUtc) {
    final DateTime? ends = shieldEndsAtUtc;
    if (ends == null) {
      return Duration.zero;
    }
    final Duration diff = ends.toUtc().difference(nowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isShieldActiveAt(DateTime nowUtc) =>
      shieldRemainingAt(nowUtc) > Duration.zero;

  CityDefenseState copyWith({
    int? wallLevel,
    int? wallHp,
    int? emergencyCenterLevel,
    int? vaultLevel,
    int? vaultCash,
    int? hideoutLevel,
    int? antiArmorTraps,
    int? antiSniperTraps,
    int? antiInfantryTraps,
    DateTime? shieldEndsAtUtc,
    bool clearShield = false,
  }) {
    return CityDefenseState(
      userId: userId,
      wallLevel: wallLevel ?? this.wallLevel,
      wallHp: wallHp ?? this.wallHp,
      emergencyCenterLevel: emergencyCenterLevel ?? this.emergencyCenterLevel,
      vaultLevel: vaultLevel ?? this.vaultLevel,
      vaultCash: vaultCash ?? this.vaultCash,
      hideoutLevel: hideoutLevel ?? this.hideoutLevel,
      antiArmorTraps: antiArmorTraps ?? this.antiArmorTraps,
      antiSniperTraps: antiSniperTraps ?? this.antiSniperTraps,
      antiInfantryTraps: antiInfantryTraps ?? this.antiInfantryTraps,
      shieldEndsAtUtc:
          clearShield ? null : (shieldEndsAtUtc ?? this.shieldEndsAtUtc),
    );
  }

  factory CityDefenseState.fromJson(
    Map<Object?, Object?> raw, {
    DateTime? shieldEndsAtUtc,
  }) {
    return CityDefenseState(
      userId: _readString(raw, const <String>['user_id']) ?? '',
      wallLevel: (_readInt(raw, const <String>['wall_level']) ?? 1).clamp(1, 30),
      wallHp: _readInt(raw, const <String>['wall_hp']) ?? 2000,
      emergencyCenterLevel:
          (_readInt(raw, const <String>['emergency_center_level']) ?? 1)
              .clamp(1, 30),
      vaultLevel:
          (_readInt(raw, const <String>['vault_level']) ?? 1).clamp(1, 30),
      vaultCash: _readInt(raw, const <String>['vault_cash']) ?? 0,
      hideoutLevel:
          (_readInt(raw, const <String>['hideout_level']) ?? 1).clamp(1, 30),
      antiArmorTraps: _readInt(
            raw,
            const <String>['anti_armor_traps', 'legal_traps'],
          ) ??
          0,
      antiSniperTraps: _readInt(
            raw,
            const <String>['anti_sniper_traps', 'media_traps'],
          ) ??
          0,
      antiInfantryTraps: _readInt(
            raw,
            const <String>['anti_infantry_traps', 'financial_traps'],
          ) ??
          0,
      shieldEndsAtUtc: shieldEndsAtUtc,
    );
  }
}

class WorldMarch {
  const WorldMarch({
    required this.id,
    required this.ownerUserId,
    required this.ownerName,
    required this.marchType,
    required this.origin,
    required this.target,
    required this.targetLabel,
    required this.units,
    required this.departedAtUtc,
    required this.arrivesAtUtc,
    required this.returnsAtUtc,
    required this.status,
    this.lootCash = 0,
    this.lootFood = 0,
    this.lootIron = 0,
    this.lootOil = 0,
    this.rallyId,
    this.gatheringStartedAtUtc,
    this.gatheringEndsAtUtc,
    this.gatherRatePerSec = 0.0,
    this.targetResourceCap = 0,
    this.heroKeys = const <String>[],
  });

  final String id;
  final String ownerUserId;
  final String ownerName;
  final MarchType marchType;
  final MapCoord origin;
  final MapCoord target;
  final String targetLabel;
  final List<UnitOrderEntry> units;
  final DateTime departedAtUtc;
  final DateTime arrivesAtUtc;
  final DateTime returnsAtUtc;
  final String status;
  final int lootCash;
  final int lootFood;
  final int lootIron;
  final int lootOil;
  final String? rallyId;
  final DateTime? gatheringStartedAtUtc;
  final DateTime? gatheringEndsAtUtc;
  final double gatherRatePerSec;
  final int targetResourceCap;
  final List<String> heroKeys;

  ResourceBundle get lootBundle => ResourceBundle(
        cash: lootCash,
        food: lootFood,
        iron: lootIron,
        oil: lootOil,
      );

  bool get isMarching => status == 'marching';

  bool get isReturning => status == 'returning';

  bool get isGathering => status == 'gathering';

  bool get isCamping => status == 'camping';

  bool get canRecall =>
      status == 'marching' || status == 'gathering' || status == 'camping';

  bool get isActive =>
      status == 'marching' ||
      status == 'gathering' ||
      status == 'camping' ||
      status == 'returning';

  int estimatedGatheredAt(DateTime nowUtc) {
    if (status != 'gathering' || targetResourceCap <= 0) {
      return lootBundle.total;
    }
    final DateTime? started = gatheringStartedAtUtc;
    if (started == null) {
      return 0;
    }
    final int elapsedSecs = nowUtc.toUtc().difference(started.toUtc()).inSeconds;
    if (elapsedSecs <= 0) {
      return 0;
    }
    if (gatherRatePerSec > 0) {
      return (elapsedSecs * gatherRatePerSec)
          .floor()
          .clamp(0, targetResourceCap);
    }
    final DateTime? ends = gatheringEndsAtUtc;
    if (ends != null) {
      final int totalSecs = ends.toUtc().difference(started.toUtc()).inSeconds;
      if (totalSecs > 0) {
        return ((elapsedSecs / totalSecs) * targetResourceCap)
            .floor()
            .clamp(0, targetResourceCap);
      }
    }
    return 0;
  }

  double progressAt(DateTime nowUtc) {
    final DateTime now = nowUtc.toUtc();
    if (status == 'gathering') {
      final DateTime? start = gatheringStartedAtUtc;
      final DateTime? end = gatheringEndsAtUtc;
      if (start == null || end == null) {
        return 0.0;
      }
      final int totalMs = end.toUtc().difference(start.toUtc()).inMilliseconds;
      if (totalMs <= 0) {
        return 1.0;
      }
      final int elapsedMs = now.difference(start.toUtc()).inMilliseconds;
      return (elapsedMs / totalMs).clamp(0.0, 1.0);
    }
    if (status == 'returning') {
      final int totalMs = returnsAtUtc.difference(arrivesAtUtc).inMilliseconds;
      if (totalMs <= 0) {
        return 1.0;
      }
      final int elapsedMs = now.difference(arrivesAtUtc).inMilliseconds;
      return (elapsedMs / totalMs).clamp(0.0, 1.0);
    }
    final int totalMs = arrivesAtUtc.difference(departedAtUtc).inMilliseconds;
    if (totalMs <= 0) {
      return 1.0;
    }
    final int elapsedMs = now.difference(departedAtUtc).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0.0, 1.0);
  }

  Duration remainingAt(DateTime nowUtc) {
    final DateTime targetTime = status == 'returning'
        ? returnsAtUtc
        : (status == 'gathering' && gatheringEndsAtUtc != null
            ? gatheringEndsAtUtc!
            : arrivesAtUtc);
    final Duration diff = targetTime.toUtc().difference(nowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isReadyToResolveAt(DateTime nowUtc) {
    final DateTime now = nowUtc.toUtc();
    if (status == 'marching') {
      return !arrivesAtUtc.toUtc().isAfter(now);
    }
    if (status == 'gathering' && gatheringEndsAtUtc != null) {
      return !gatheringEndsAtUtc!.toUtc().isAfter(now);
    }
    if (status == 'returning') {
      return !returnsAtUtc.toUtc().isAfter(now);
    }
    return false;
  }

  factory WorldMarch.fromJson(Map<Object?, Object?> raw) {
    final List<UnitOrderEntry> parsedUnits = <UnitOrderEntry>[];
    final Object? unitsObj = raw['units'];
    if (unitsObj is List<Object?>) {
      for (final Object? entry in unitsObj) {
        if (entry is Map<Object?, Object?>) {
          parsedUnits.add(UnitOrderEntry.fromJson(entry));
        }
      }
    }

    return WorldMarch(
      id: _readString(raw, const <String>['id']) ?? '',
      ownerUserId: _readString(raw, const <String>['owner_user_id']) ?? '',
      ownerName: _readString(raw, const <String>['owner_name']) ?? 'قائد',
      marchType: MarchType.fromKey(_readString(raw, const <String>['march_type'])),
      origin: MapCoord(
        x: _readInt(raw, const <String>['origin_x']) ?? 100,
        y: _readInt(raw, const <String>['origin_y']) ?? 100,
      ),
      target: MapCoord(
        x: _readInt(raw, const <String>['target_x']) ?? 100,
        y: _readInt(raw, const <String>['target_y']) ?? 100,
      ),
      targetLabel: _readString(raw, const <String>['target_label']) ?? '',
      units: parsedUnits,
      departedAtUtc: _readDateTime(raw, const <String>['departed_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      arrivesAtUtc: _readDateTime(raw, const <String>['arrives_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      returnsAtUtc: _readDateTime(raw, const <String>['returns_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      status: _readString(raw, const <String>['status']) ?? 'marching',
      lootCash: _readInt(raw, const <String>['loot_cash']) ?? 0,
      lootFood: _readInt(raw, const <String>['loot_food']) ?? 0,
      lootIron: _readInt(raw, const <String>['loot_iron']) ?? 0,
      lootOil: _readInt(raw, const <String>['loot_oil']) ?? 0,
      rallyId: _readString(raw, const <String>['rally_id']),
      gatheringStartedAtUtc:
          _readDateTime(raw, const <String>['gathering_started_at']),
      gatheringEndsAtUtc:
          _readDateTime(raw, const <String>['gathering_ends_at']),
      gatherRatePerSec: _readDouble(raw, const <String>['gather_rate_per_sec']),
      targetResourceCap:
          _readInt(raw, const <String>['target_resource_cap']) ?? 0,
      heroKeys: _readHeroKeys(raw['hero_keys']),
    );
  }
}

List<String> _readHeroKeys(Object? obj) {
  if (obj is! List<Object?>) {
    return const <String>[];
  }
  final List<String> out = <String>[];
  for (final Object? entry in obj) {
    if (entry != null) {
      final String clean = entry.toString().trim().toLowerCase();
      if (clean.isNotEmpty) {
        out.add(clean);
      }
    }
  }
  return out;
}

class WorldRallyMember {
  const WorldRallyMember({
    required this.rallyId,
    required this.userId,
    required this.playerName,
    required this.units,
  });

  final String rallyId;
  final String userId;
  final String playerName;
  final List<UnitOrderEntry> units;

  factory WorldRallyMember.fromJson(Map<Object?, Object?> raw) {
    final List<UnitOrderEntry> parsedUnits = <UnitOrderEntry>[];
    final Object? unitsObj = raw['units'];
    if (unitsObj is List<Object?>) {
      for (final Object? entry in unitsObj) {
        if (entry is Map<Object?, Object?>) {
          parsedUnits.add(UnitOrderEntry.fromJson(entry));
        }
      }
    }
    return WorldRallyMember(
      rallyId: _readString(raw, const <String>['rally_id']) ?? '',
      userId: _readString(raw, const <String>['user_id']) ?? '',
      playerName: _readString(raw, const <String>['player_name']) ?? 'عضو',
      units: parsedUnits,
    );
  }
}

class WorldRally {
  const WorldRally({
    required this.id,
    required this.leaderUserId,
    required this.leaderName,
    required this.target,
    required this.targetLabel,
    required this.prepEndsAtUtc,
    required this.status,
    required this.members,
  });

  final String id;
  final String leaderUserId;
  final String leaderName;
  final MapCoord target;
  final String targetLabel;
  final DateTime prepEndsAtUtc;
  final String status;
  final List<WorldRallyMember> members;

  bool hasMember(String userId) {
    for (final WorldRallyMember m in members) {
      if (m.userId == userId) {
        return true;
      }
    }
    return false;
  }

  Duration prepRemainingAt(DateTime nowUtc) {
    final Duration diff = prepEndsAtUtc.toUtc().difference(nowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  factory WorldRally.fromJson(Map<Object?, Object?> raw) {
    final List<WorldRallyMember> parsedMembers = <WorldRallyMember>[];
    final Object? membersObj = raw['members'];
    if (membersObj is List<Object?>) {
      for (final Object? entry in membersObj) {
        if (entry is Map<Object?, Object?>) {
          parsedMembers.add(WorldRallyMember.fromJson(entry));
        }
      }
    }
    return WorldRally(
      id: _readString(raw, const <String>['id']) ?? '',
      leaderUserId: _readString(raw, const <String>['leader_user_id']) ?? '',
      leaderName: _readString(raw, const <String>['leader_name']) ?? 'قائد',
      target: MapCoord(
        x: _readInt(raw, const <String>['target_x']) ?? 100,
        y: _readInt(raw, const <String>['target_y']) ?? 100,
      ),
      targetLabel: _readString(raw, const <String>['target_label']) ?? '',
      prepEndsAtUtc: _readDateTime(raw, const <String>['prep_ends_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      status: _readString(raw, const <String>['status']) ?? 'preparing',
      members: parsedMembers,
    );
  }
}

class BattleSideTotals {
  const BattleSideTotals({
    this.sent = 0,
    this.survived = 0,
    this.wounded = 0,
    this.dead = 0,
    this.kills = 0,
    this.trapsLost = 0,
    this.wallLevel = 0,
  });

  final int sent;
  final int survived;
  final int wounded;
  final int dead;
  final int kills;
  final int trapsLost;
  final int wallLevel;

  int get totalLosses => wounded + dead;

  factory BattleSideTotals.fromJson(Map<Object?, Object?> raw) {
    return BattleSideTotals(
      sent: _readInt(raw, const <String>['sent']) ?? 0,
      survived: _readInt(raw, const <String>['survived']) ?? 0,
      wounded: _readInt(raw, const <String>['wounded']) ?? 0,
      dead: _readInt(raw, const <String>['dead']) ?? 0,
      kills: _readInt(raw, const <String>['kills']) ?? 0,
      trapsLost: _readInt(raw, const <String>['traps_lost']) ?? 0,
      wallLevel: _readInt(raw, const <String>['wall_level']) ?? 0,
    );
  }
}

class BattleBuffProfile {
  const BattleBuffProfile({
    this.allAttackBps = 0,
    this.allDefenseBps = 0,
    this.allVitalityBps = 0,
    this.allSpeedBps = 0,
    this.allEvasionBps = 0,
    this.infantryAttackBps = 0,
    this.infantryDefenseBps = 0,
    this.infantryVitalityBps = 0,
    this.infantrySpeedBps = 0,
    this.infantryEvasionBps = 0,
    this.snipersAttackBps = 0,
    this.snipersDefenseBps = 0,
    this.snipersVitalityBps = 0,
    this.snipersSpeedBps = 0,
    this.snipersEvasionBps = 0,
    this.warMachinesAttackBps = 0,
    this.warMachinesDefenseBps = 0,
    this.warMachinesVitalityBps = 0,
    this.warMachinesSpeedBps = 0,
    this.warMachinesEvasionBps = 0,
    this.cargoAttackBps = 0,
    this.cargoDefenseBps = 0,
    this.cargoVitalityBps = 0,
    this.cargoSpeedBps = 0,
    this.cargoEvasionBps = 0,
    this.siegeAttackBps = 0,
    this.siegeDefenseBps = 0,
  });

  final int allAttackBps;
  final int allDefenseBps;
  final int allVitalityBps;
  final int allSpeedBps;
  final int allEvasionBps;
  final int infantryAttackBps;
  final int infantryDefenseBps;
  final int infantryVitalityBps;
  final int infantrySpeedBps;
  final int infantryEvasionBps;
  final int snipersAttackBps;
  final int snipersDefenseBps;
  final int snipersVitalityBps;
  final int snipersSpeedBps;
  final int snipersEvasionBps;
  final int warMachinesAttackBps;
  final int warMachinesDefenseBps;
  final int warMachinesVitalityBps;
  final int warMachinesSpeedBps;
  final int warMachinesEvasionBps;
  final int cargoAttackBps;
  final int cargoDefenseBps;
  final int cargoVitalityBps;
  final int cargoSpeedBps;
  final int cargoEvasionBps;
  final int siegeAttackBps;
  final int siegeDefenseBps;

  factory BattleBuffProfile.fromJson(Map<Object?, Object?> raw) {
    return BattleBuffProfile(
      allAttackBps: _readInt(raw, const <String>['all_attack_bps']) ?? 0,
      allDefenseBps: _readInt(raw, const <String>['all_defense_bps']) ?? 0,
      allVitalityBps: _readInt(raw, const <String>['all_vitality_bps']) ?? 0,
      allSpeedBps: _readInt(raw, const <String>['all_speed_bps']) ?? 0,
      allEvasionBps: _readInt(raw, const <String>['all_evasion_bps']) ?? 0,
      infantryAttackBps: _readInt(
            raw,
            const <String>['infantry_attack_bps', 'guards_attack_bps'],
          ) ??
          0,
      infantryDefenseBps: _readInt(
            raw,
            const <String>['infantry_defense_bps', 'guards_defense_bps'],
          ) ??
          0,
      infantryVitalityBps: _readInt(
            raw,
            const <String>['infantry_vitality_bps', 'guards_vitality_bps'],
          ) ??
          0,
      infantrySpeedBps: _readInt(
            raw,
            const <String>['infantry_speed_bps', 'guards_speed_bps'],
          ) ??
          0,
      infantryEvasionBps: _readInt(
            raw,
            const <String>['infantry_evasion_bps', 'guards_evasion_bps'],
          ) ??
          0,
      snipersAttackBps: _readInt(
            raw,
            const <String>['snipers_attack_bps', 'hackers_attack_bps'],
          ) ??
          0,
      snipersDefenseBps: _readInt(
            raw,
            const <String>['snipers_defense_bps', 'hackers_defense_bps'],
          ) ??
          0,
      snipersVitalityBps: _readInt(
            raw,
            const <String>['snipers_vitality_bps', 'hackers_vitality_bps'],
          ) ??
          0,
      snipersSpeedBps: _readInt(
            raw,
            const <String>['snipers_speed_bps', 'hackers_speed_bps'],
          ) ??
          0,
      snipersEvasionBps: _readInt(
            raw,
            const <String>['snipers_evasion_bps', 'hackers_evasion_bps'],
          ) ??
          0,
      warMachinesAttackBps: _readInt(
            raw,
            const <String>['war_machines_attack_bps', 'media_attack_bps'],
          ) ??
          0,
      warMachinesDefenseBps: _readInt(
            raw,
            const <String>['war_machines_defense_bps', 'media_defense_bps'],
          ) ??
          0,
      warMachinesVitalityBps: _readInt(
            raw,
            const <String>['war_machines_vitality_bps', 'media_vitality_bps'],
          ) ??
          0,
      warMachinesSpeedBps: _readInt(
            raw,
            const <String>['war_machines_speed_bps', 'media_speed_bps'],
          ) ??
          0,
      warMachinesEvasionBps: _readInt(
            raw,
            const <String>['war_machines_evasion_bps', 'media_evasion_bps'],
          ) ??
          0,
      cargoAttackBps: _readInt(raw, const <String>['cargo_attack_bps']) ?? 0,
      cargoDefenseBps: _readInt(raw, const <String>['cargo_defense_bps']) ?? 0,
      cargoVitalityBps:
          _readInt(raw, const <String>['cargo_vitality_bps']) ?? 0,
      cargoSpeedBps: _readInt(raw, const <String>['cargo_speed_bps']) ?? 0,
      cargoEvasionBps: _readInt(raw, const <String>['cargo_evasion_bps']) ?? 0,
      siegeAttackBps: _readInt(raw, const <String>['siege_attack_bps']) ?? 0,
      siegeDefenseBps: _readInt(raw, const <String>['siege_defense_bps']) ?? 0,
    );
  }
}

class BattleClassBreakdown {
  const BattleClassBreakdown({
    required this.unitType,
    this.sent = 0,
    this.survived = 0,
    this.wounded = 0,
    this.dead = 0,
  });

  final UnitType unitType;
  final int sent;
  final int survived;
  final int wounded;
  final int dead;

  double get survivalRatio => sent > 0 ? survived / sent : 0.0;

  factory BattleClassBreakdown.fromJson(Map<Object?, Object?> raw) {
    return BattleClassBreakdown(
      unitType: UnitType.fromKey(_readString(raw, const <String>['unit_type'])),
      sent: _readInt(raw, const <String>['sent']) ?? 0,
      survived: _readInt(raw, const <String>['survived']) ?? 0,
      wounded: _readInt(raw, const <String>['wounded']) ?? 0,
      dead: _readInt(raw, const <String>['dead']) ?? 0,
    );
  }
}

class BattleSquadDetail {
  const BattleSquadDetail({
    required this.unitType,
    required this.tier,
    this.sent = 0,
    this.survived = 0,
    this.wounded = 0,
    this.dead = 0,
    this.kills = 0,
    this.heroName,
    this.heroLevel,
    this.heroKey,
    this.heroStars,
  });

  final UnitType unitType;
  final int tier;
  final int sent;
  final int survived;
  final int wounded;
  final int dead;
  final int kills;
  final String? heroName;
  final int? heroLevel;
  final String? heroKey;
  final int? heroStars;

  factory BattleSquadDetail.fromJson(Map<Object?, Object?> raw) {
    return BattleSquadDetail(
      unitType: UnitType.fromKey(_readString(raw, const <String>['unit_type'])),
      tier: (_readInt(raw, const <String>['tier']) ?? 1).clamp(1, 10),
      sent: _readInt(raw, const <String>['sent']) ?? 0,
      survived: _readInt(raw, const <String>['survived']) ?? 0,
      wounded: _readInt(raw, const <String>['wounded']) ?? 0,
      dead: _readInt(raw, const <String>['dead']) ?? 0,
      kills: _readInt(raw, const <String>['kills']) ?? 0,
      heroName: _readString(raw, const <String>['hero_name']),
      heroLevel: _readInt(raw, const <String>['hero_level']),
      heroKey: _readString(raw, const <String>['hero_key']),
      heroStars: _readInt(raw, const <String>['hero_stars']),
    );
  }
}

class BattleCombatHighlights {
  const BattleCombatHighlights({
    this.firstStrikeSide = 'attacker',
    this.avgAttackerSpeed = 0.0,
    this.avgDefenderSpeed = 0.0,
    this.avgAttackerEvasion = 0.0,
    this.avgDefenderEvasion = 0.0,
    this.attDodgePct = 0.0,
    this.avgDodgePct = 0.0,
    this.roundsFought = 3,
  });

  final String firstStrikeSide;
  final double avgAttackerSpeed;
  final double avgDefenderSpeed;
  final double avgAttackerEvasion;
  final double avgDefenderEvasion;
  final double attDodgePct;
  final double avgDodgePct;
  final int roundsFought;

  factory BattleCombatHighlights.fromJson(Map<Object?, Object?> raw) {
    double? tryReadDouble(String k) {
      final Object? v = raw[k];
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.trim());
      return null;
    }

    double readDouble(String k) => tryReadDouble(k) ?? 0.0;

    final double attEva = readDouble('avg_attacker_evasion');
    final double defSpd = readDouble('avg_defender_speed');
    final double? explicitAttDodge =
        tryReadDouble('att_dodge_pct') ?? tryReadDouble('avg_attacker_dodge_pct');
    // Fallback for historical battle_reports stored before step6_13 persisted att_dodge_pct.
    final double resolvedAttDodge = explicitAttDodge ??
        (attEva > 0.0
            ? ((attEva / (attEva + defSpd * 1.45)) * 65.0).clamp(0.0, 45.0)
            : 0.0);

    return BattleCombatHighlights(
      firstStrikeSide:
          _readString(raw, const <String>['first_strike_side']) ?? 'attacker',
      avgAttackerSpeed: readDouble('avg_attacker_speed'),
      avgDefenderSpeed: defSpd,
      avgAttackerEvasion: attEva,
      avgDefenderEvasion: readDouble('avg_defender_evasion'),
      attDodgePct: double.parse(resolvedAttDodge.toStringAsFixed(1)),
      avgDodgePct: readDouble('avg_dodge_pct'),
      roundsFought: _readInt(raw, const <String>['rounds_fought']) ?? 3,
    );
  }
}

class BattleReportDetails {
  const BattleReportDetails({
    this.kingdomCode = 'K1',
    this.viewerSide = 'attacker',
    this.attackerCoord = const MapCoord(x: 100, y: 100),
    this.defenderCoord = const MapCoord(x: 100, y: 100),
    this.attackerAvatarId = 'exec_gold',
    this.defenderAvatarId = 'exec_gold',
    this.attackerPowerBefore = 0,
    this.attackerPowerLost = 0,
    this.defenderPowerBefore = 0,
    this.defenderPowerLost = 0,
    this.attackerTotals = const BattleSideTotals(),
    this.defenderTotals = const BattleSideTotals(),
    this.attackerBuffs = const BattleBuffProfile(),
    this.defenderBuffs = const BattleBuffProfile(),
    this.attackerClasses = const <BattleClassBreakdown>[],
    this.defenderClasses = const <BattleClassBreakdown>[],
    this.attackerSquads = const <BattleSquadDetail>[],
    this.defenderSquads = const <BattleSquadDetail>[],
    this.combatHighlights = const BattleCombatHighlights(),
    this.rebelRewards,
  });

  final String kingdomCode;
  final String viewerSide;
  final MapCoord attackerCoord;
  final MapCoord defenderCoord;
  final String attackerAvatarId;
  final String defenderAvatarId;
  final int attackerPowerBefore;
  final int attackerPowerLost;
  final int defenderPowerBefore;
  final int defenderPowerLost;
  final BattleSideTotals attackerTotals;
  final BattleSideTotals defenderTotals;
  final BattleBuffProfile attackerBuffs;
  final BattleBuffProfile defenderBuffs;
  final List<BattleClassBreakdown> attackerClasses;
  final List<BattleClassBreakdown> defenderClasses;
  final List<BattleSquadDetail> attackerSquads;
  final List<BattleSquadDetail> defenderSquads;
  final BattleCombatHighlights combatHighlights;
  final Map<String, Object?>? rebelRewards;

  factory BattleReportDetails.fromJson(Map<Object?, Object?> raw) {
    Map<Object?, Object?> asMap(Object? obj) =>
        obj is Map<Object?, Object?> ? obj : const <Object?, Object?>{};

    List<T> parseList<T>(
      Object? obj,
      T Function(Map<Object?, Object?> item) builder,
    ) {
      if (obj is! List<Object?>) {
        return <T>[];
      }
      final List<T> out = <T>[];
      for (final Object? entry in obj) {
        if (entry is Map<Object?, Object?>) {
          out.add(builder(entry));
        }
      }
      return out;
    }

    final Map<Object?, Object?> attCoord = asMap(raw['attacker_coord']);
    final Map<Object?, Object?> defCoord = asMap(raw['defender_coord']);

    return BattleReportDetails(
      kingdomCode: _readString(raw, const <String>['kingdom_code']) ?? 'K1',
      viewerSide: _readString(raw, const <String>['viewer_side']) ?? 'attacker',
      attackerCoord: MapCoord(
        x: _readInt(attCoord, const <String>['x']) ?? 100,
        y: _readInt(attCoord, const <String>['y']) ?? 100,
      ),
      defenderCoord: MapCoord(
        x: _readInt(defCoord, const <String>['x']) ?? 100,
        y: _readInt(defCoord, const <String>['y']) ?? 100,
      ),
      attackerAvatarId:
          _readString(raw, const <String>['attacker_avatar_id']) ?? 'exec_gold',
      defenderAvatarId:
          _readString(raw, const <String>['defender_avatar_id']) ?? 'exec_gold',
      attackerPowerBefore:
          _readInt(raw, const <String>['attacker_power_before']) ?? 0,
      attackerPowerLost:
          _readInt(raw, const <String>['attacker_power_lost']) ?? 0,
      defenderPowerBefore:
          _readInt(raw, const <String>['defender_power_before']) ?? 0,
      defenderPowerLost:
          _readInt(raw, const <String>['defender_power_lost']) ?? 0,
      attackerTotals: BattleSideTotals.fromJson(asMap(raw['attacker_totals'])),
      defenderTotals: BattleSideTotals.fromJson(asMap(raw['defender_totals'])),
      attackerBuffs: BattleBuffProfile.fromJson(asMap(raw['attacker_buffs'])),
      defenderBuffs: BattleBuffProfile.fromJson(asMap(raw['defender_buffs'])),
      attackerClasses: parseList(
        raw['attacker_classes'],
        BattleClassBreakdown.fromJson,
      ),
      defenderClasses: parseList(
        raw['defender_classes'],
        BattleClassBreakdown.fromJson,
      ),
      attackerSquads: parseList(
        raw['attacker_squads'],
        BattleSquadDetail.fromJson,
      ),
      defenderSquads: parseList(
        raw['defender_squads'],
        BattleSquadDetail.fromJson,
      ),
      combatHighlights:
          BattleCombatHighlights.fromJson(asMap(raw['combat_highlights'])),
      rebelRewards: raw['rebel_rewards'] is Map<Object?, Object?>
          ? Map<String, Object?>.fromEntries(
              (raw['rebel_rewards']! as Map<Object?, Object?>)
                  .entries
                  .where((MapEntry<Object?, Object?> e) => e.key != null)
                  .map(
                    (MapEntry<Object?, Object?> e) =>
                        MapEntry<String, Object?>(e.key.toString(), e.value),
                  ),
            )
          : null,
    );
  }
}

class SpyTroopIntelEntry {
  const SpyTroopIntelEntry({
    required this.unitType,
    required this.tier,
    required this.count,
    this.power = 0,
  });

  final UnitType unitType;
  final int tier;
  final int count;
  final int power;

  factory SpyTroopIntelEntry.fromJson(Map<Object?, Object?> raw) {
    return SpyTroopIntelEntry(
      unitType: UnitType.fromKey(_readString(raw, const <String>['unit_type'])),
      tier: (_readInt(raw, const <String>['tier']) ?? 1).clamp(1, 10),
      count: _readInt(raw, const <String>['count']) ?? 0,
      power: _readInt(raw, const <String>['power']) ?? 0,
    );
  }
}

class BattleReport {
  const BattleReport({
    required this.id,
    required this.userId,
    required this.reportType,
    required this.title,
    required this.target,
    required this.attackerName,
    required this.defenderName,
    required this.outcome,
    required this.lootCash,
    required this.attackerLosses,
    required this.defenderLosses,
    required this.trapsTriggered,
    required this.isRead,
    required this.createdAtUtc,
    this.isFavorite = false,
    this.richDetails,
    this.lootFood = 0,
    this.lootIron = 0,
    this.lootOil = 0,
    this.unvaultedCashIntel,
    this.exposedFoodIntel,
    this.exposedIronIntel,
    this.exposedOilIntel,
    this.vaultCashIntel,
    this.wallLevelIntel,
    this.antiSpyBlocked = false,
    this.spyTroops = const <SpyTroopIntelEntry>[],
    this.spyTotalTroops = 0,
    this.spyTotalPower = 0,
  });

  final String id;
  final String userId;
  final String reportType;
  final String title;
  final MapCoord target;
  final String attackerName;
  final String defenderName;
  final String outcome;
  final int lootCash;
  final int lootFood;
  final int lootIron;
  final int lootOil;
  final int attackerLosses;
  final int defenderLosses;
  final int trapsTriggered;
  final bool isRead;
  final bool isFavorite;
  final DateTime createdAtUtc;
  final BattleReportDetails? richDetails;
  final int? unvaultedCashIntel;
  final int? exposedFoodIntel;
  final int? exposedIronIntel;
  final int? exposedOilIntel;
  final int? vaultCashIntel;
  final int? wallLevelIntel;
  final bool antiSpyBlocked;
  final List<SpyTroopIntelEntry> spyTroops;
  final int spyTotalTroops;
  final int spyTotalPower;

  bool get isBattleReport =>
      reportType == 'attack' ||
      reportType == 'defense' ||
      reportType == 'rally';

  ResourceBundle get lootBundle => ResourceBundle(
        cash: lootCash,
        food: lootFood,
        iron: lootIron,
        oil: lootOil,
      );

  BattleReport copyWith({
    bool? isRead,
    bool? isFavorite,
  }) {
    return BattleReport(
      id: id,
      userId: userId,
      reportType: reportType,
      title: title,
      target: target,
      attackerName: attackerName,
      defenderName: defenderName,
      outcome: outcome,
      lootCash: lootCash,
      lootFood: lootFood,
      lootIron: lootIron,
      lootOil: lootOil,
      attackerLosses: attackerLosses,
      defenderLosses: defenderLosses,
      trapsTriggered: trapsTriggered,
      isRead: isRead ?? this.isRead,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAtUtc: createdAtUtc,
      richDetails: richDetails,
      unvaultedCashIntel: unvaultedCashIntel,
      exposedFoodIntel: exposedFoodIntel,
      exposedIronIntel: exposedIronIntel,
      exposedOilIntel: exposedOilIntel,
      vaultCashIntel: vaultCashIntel,
      wallLevelIntel: wallLevelIntel,
      antiSpyBlocked: antiSpyBlocked,
      spyTroops: spyTroops,
      spyTotalTroops: spyTotalTroops,
      spyTotalPower: spyTotalPower,
    );
  }

  factory BattleReport.fromJson(Map<Object?, Object?> raw) {
    final Object? detailsObj = raw['details'];
    final Map<Object?, Object?> details =
        detailsObj is Map<Object?, Object?> ? detailsObj : const <Object?, Object?>{};

    final bool hasBattleDetails = details.containsKey('attacker_totals') ||
        details.containsKey('attacker_power_before') ||
        details.containsKey('combat_highlights');

    final List<SpyTroopIntelEntry> parsedSpyTroops = <SpyTroopIntelEntry>[];
    final Object? troopsObj = details['troops'];
    if (troopsObj is List<Object?>) {
      for (final Object? entry in troopsObj) {
        if (entry is Map<Object?, Object?>) {
          parsedSpyTroops.add(SpyTroopIntelEntry.fromJson(entry));
        }
      }
    }

    return BattleReport(
      id: _readString(raw, const <String>['id']) ?? '',
      userId: _readString(raw, const <String>['user_id']) ?? '',
      reportType: _readString(raw, const <String>['report_type']) ?? 'attack',
      title: _readString(raw, const <String>['title']) ?? '',
      target: MapCoord(
        x: _readInt(raw, const <String>['target_x']) ?? 100,
        y: _readInt(raw, const <String>['target_y']) ?? 100,
      ),
      attackerName: _readString(raw, const <String>['attacker_name']) ?? '',
      defenderName: _readString(raw, const <String>['defender_name']) ?? '',
      outcome: _readString(raw, const <String>['outcome']) ?? 'victory',
      lootCash: _readInt(raw, const <String>['loot_cash']) ?? 0,
      lootFood: _readInt(raw, const <String>['loot_food']) ?? 0,
      lootIron: _readInt(raw, const <String>['loot_iron']) ?? 0,
      lootOil: _readInt(raw, const <String>['loot_oil']) ?? 0,
      attackerLosses: _readInt(raw, const <String>['attacker_losses']) ?? 0,
      defenderLosses: _readInt(raw, const <String>['defender_losses']) ?? 0,
      trapsTriggered: _readInt(raw, const <String>['traps_triggered']) ?? 0,
      isRead: _readBool(raw, const <String>['is_read']) ?? false,
      isFavorite: _readBool(raw, const <String>['is_favorite']) ?? false,
      createdAtUtc: _readDateTime(raw, const <String>['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      richDetails:
          hasBattleDetails ? BattleReportDetails.fromJson(details) : null,
      unvaultedCashIntel:
          _readInt(details, const <String>['unvaulted_cash']),
      exposedFoodIntel: _readInt(details, const <String>['exposed_food']),
      exposedIronIntel: _readInt(details, const <String>['exposed_iron']),
      exposedOilIntel: _readInt(details, const <String>['exposed_oil']),
      vaultCashIntel: _readInt(details, const <String>['vault_cash']),
      wallLevelIntel: _readInt(details, const <String>['wall_level']),
      antiSpyBlocked: _readBool(details, const <String>['anti_spy_blocked']) ??
          false,
      spyTroops: parsedSpyTroops,
      spyTotalTroops: _readInt(details, const <String>['total_troops']) ?? 0,
      spyTotalPower: _readInt(details, const <String>['total_power']) ?? 0,
    );
  }
}

class CombatSnapshot {
  const CombatSnapshot({
    required this.profile,
    required this.defense,
    required this.units,
    required this.marches,
    required this.rallies,
    required this.reports,
    this.maxMarches = 2,
    this.ownerUserId,
  });

  final PlayerProfile profile;
  final CityDefenseState defense;
  final List<PlayerUnitStack> units;
  final List<WorldMarch> marches;
  final List<WorldRally> rallies;
  final List<BattleReport> reports;
  final int maxMarches;
  final String? ownerUserId;

  factory CombatSnapshot.fromJson(
    Map<Object?, Object?> raw, {
    PlayerProfile? fallbackProfile,
  }) {
    final Object? profileObj = raw['profile'];
    final Map<Object?, Object?> profileMap = profileObj is Map<Object?, Object?>
        ? profileObj
        : const <Object?, Object?>{};
    final String? ownerUserId =
        _readString(profileMap, const <String>['user_id', 'id']) ??
            fallbackProfile?.id;
    final PlayerProfile profile = profileMap.isNotEmpty
        ? PlayerProfile.fromJson(profileMap)
        : (fallbackProfile ??
            const PlayerProfile(
              id: '',
              accountCode: 'KOM-0000',
              displayName: 'شركة ناشئة',
              hqLevel: 1,
              cash: 0,
              bullion: 0,
              powerScore: 0,
            ));

    final DateTime? shieldEndsAt =
        _readDateTime(profileMap, const <String>['shield_ends_at']);

    final Object? defenseObj = raw['defense'];
    final CityDefenseState defense = defenseObj is Map<Object?, Object?>
        ? CityDefenseState.fromJson(defenseObj, shieldEndsAtUtc: shieldEndsAt)
        : CityDefenseState(userId: profile.id, shieldEndsAtUtc: shieldEndsAt);

    final List<PlayerUnitStack> units = <PlayerUnitStack>[];
    final Object? unitsObj = raw['units'];
    if (unitsObj is List<Object?>) {
      for (final Object? item in unitsObj) {
        if (item is Map<Object?, Object?>) {
          units.add(PlayerUnitStack.fromJson(item));
        }
      }
    }

    final List<WorldMarch> marches = <WorldMarch>[];
    final Object? marchesObj = raw['marches'];
    if (marchesObj is List<Object?>) {
      for (final Object? item in marchesObj) {
        if (item is Map<Object?, Object?>) {
          marches.add(WorldMarch.fromJson(item));
        }
      }
    }

    final List<WorldRally> rallies = <WorldRally>[];
    final Object? ralliesObj = raw['rallies'];
    if (ralliesObj is List<Object?>) {
      for (final Object? item in ralliesObj) {
        if (item is Map<Object?, Object?>) {
          rallies.add(WorldRally.fromJson(item));
        }
      }
    }

    final List<BattleReport> reports = <BattleReport>[];
    final Object? reportsObj = raw['reports'];
    if (reportsObj is List<Object?>) {
      for (final Object? item in reportsObj) {
        if (item is Map<Object?, Object?>) {
          reports.add(BattleReport.fromJson(item));
        }
      }
    }

    return CombatSnapshot(
      profile: profile,
      defense: defense,
      units: units,
      marches: marches,
      rallies: rallies,
      reports: reports,
      maxMarches: (_readInt(raw, const <String>['max_marches']) ?? 2).clamp(2, 7),
      ownerUserId: ownerUserId,
    );
  }
}

class CombatState {
  const CombatState({
    this.isLoading = false,
    this.isMutating = false,
    this.isOffline = false,
    this.currentUserId,
    this.profile,
    this.defense,
    this.units = const <PlayerUnitStack>[],
    this.marches = const <WorldMarch>[],
    this.rallies = const <WorldRally>[],
    this.reports = const <BattleReport>[],
    this.maxMarches = 2,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final bool isOffline;
  final String? currentUserId;
  final PlayerProfile? profile;
  final CityDefenseState? defense;
  final List<PlayerUnitStack> units;
  final List<WorldMarch> marches;
  final List<WorldRally> rallies;
  final List<BattleReport> reports;
  final int maxMarches;
  final String? errorMessage;
  final String? feedbackMessage;

  String? get resolvedUserId {
    final String? uid = currentUserId;
    if (uid != null && uid.isNotEmpty) {
      return uid;
    }
    final String? pid = profile?.id;
    if (pid != null && pid.isNotEmpty) {
      return pid;
    }
    return null;
  }

  bool isOwnMarch(WorldMarch march) {
    final String? uid = resolvedUserId;
    if (uid == null) {
      return true;
    }
    if (march.ownerUserId == uid) {
      return true;
    }
    final String? pid = profile?.id;
    if (pid != null && pid.isNotEmpty && march.ownerUserId == pid) {
      return true;
    }
    return false;
  }

  /// All active field marches across the continent (including allies/enemies).
  List<WorldMarch> get worldActiveMarches =>
      marches.where((WorldMarch m) => m.isActive).toList();

  /// Active field marches owned by the current commander.
  List<WorldMarch> get activeMarches =>
      marches.where((WorldMarch m) => m.isActive && isOwnMarch(m)).toList();

  int get unreadReportsCount =>
      reports.where((BattleReport r) => !r.isRead).length;

  int get totalReadyUnits =>
      units.fold<int>(0, (int sum, PlayerUnitStack s) => sum + s.readyCount);

  int get totalTrainingUnits =>
      units.fold<int>(0, (int sum, PlayerUnitStack s) => sum + s.trainingCount);

  int get totalWoundedUnits =>
      units.fold<int>(0, (int sum, PlayerUnitStack s) => sum + s.woundedCount);

  int get totalShelteredUnits =>
      units.fold<int>(0, (int sum, PlayerUnitStack s) => sum + s.shelteredCount);

  PlayerUnitStack? stackFor(UnitType type, int tier) {
    for (final PlayerUnitStack s in units) {
      if (s.unitType == type && s.tier == tier) {
        return s;
      }
    }
    return null;
  }

  CombatState copyWith({
    bool? isLoading,
    bool? isMutating,
    bool? isOffline,
    String? currentUserId,
    PlayerProfile? profile,
    CityDefenseState? defense,
    List<PlayerUnitStack>? units,
    List<WorldMarch>? marches,
    List<WorldRally>? rallies,
    List<BattleReport>? reports,
    int? maxMarches,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return CombatState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      isOffline: isOffline ?? this.isOffline,
      currentUserId: currentUserId ?? this.currentUserId,
      profile: profile ?? this.profile,
      defense: defense ?? this.defense,
      units: units ?? this.units,
      marches: marches ?? this.marches,
      rallies: rallies ?? this.rallies,
      reports: reports ?? this.reports,
      maxMarches: maxMarches ?? this.maxMarches,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.toInt();
  }
  return null;
}

DateTime? _readDateTime(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value.trim())?.toUtc();
  }
  return null;
}

double _readDouble(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim()) ?? 0.0;
  }
  return 0.0;
}
