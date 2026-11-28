import 'dart:math' as math;

import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class CombatSideBuffs {
  const CombatSideBuffs({
    this.allAttackBps = 0,
    this.allDefenseBps = 0,
    this.allVitalityBps = 0,
    this.allSpeedBps = 0,
    this.allEvasionBps = 0,
    this.classAttackBps = const <UnitType, int>{},
    this.classDefenseBps = const <UnitType, int>{},
    this.classVitalityBps = const <UnitType, int>{},
    this.enemyDefenseDebuffBps = const <UnitType, int>{},
    this.enemyEvasionDebuffBps = 0,
    this.cityFortressDefenseBps = 0,
    this.wallDurabilityBps = 0,
  });

  final int allAttackBps;
  final int allDefenseBps;
  final int allVitalityBps;
  final int allSpeedBps;
  final int allEvasionBps;
  final Map<UnitType, int> classAttackBps;
  final Map<UnitType, int> classDefenseBps;
  final Map<UnitType, int> classVitalityBps;
  final Map<UnitType, int> enemyDefenseDebuffBps;
  final int enemyEvasionDebuffBps;
  final int cityFortressDefenseBps;
  final int wallDurabilityBps;

  int attackBpsFor(UnitType type) => allAttackBps + (classAttackBps[type] ?? 0);

  int defenseBpsFor(UnitType type, {required bool isDefending}) =>
      allDefenseBps +
      (classDefenseBps[type] ?? 0) +
      (isDefending ? cityFortressDefenseBps : 0);

  int vitalityBpsFor(UnitType type) =>
      allVitalityBps + (classVitalityBps[type] ?? 0);

  BattleBuffProfile toReportBuffProfile({required bool isDefending}) {
    return BattleBuffProfile(
      allAttackBps: allAttackBps,
      allDefenseBps: allDefenseBps + (isDefending ? cityFortressDefenseBps : 0),
      allVitalityBps: allVitalityBps,
      allSpeedBps: allSpeedBps,
      allEvasionBps: allEvasionBps,
      infantryAttackBps: classAttackBps[UnitType.infantry] ?? 0,
      infantryDefenseBps: classDefenseBps[UnitType.infantry] ?? 0,
      infantryVitalityBps: classVitalityBps[UnitType.infantry] ?? 0,
      snipersAttackBps: classAttackBps[UnitType.snipers] ?? 0,
      snipersDefenseBps: classDefenseBps[UnitType.snipers] ?? 0,
      snipersVitalityBps: classVitalityBps[UnitType.snipers] ?? 0,
      warMachinesAttackBps: classAttackBps[UnitType.warMachines] ?? 0,
      warMachinesDefenseBps: classDefenseBps[UnitType.warMachines] ?? 0,
      warMachinesVitalityBps: classVitalityBps[UnitType.warMachines] ?? 0,
      cargoAttackBps: classAttackBps[UnitType.cargo] ?? 0,
      cargoDefenseBps: classDefenseBps[UnitType.cargo] ?? 0,
      cargoVitalityBps: classVitalityBps[UnitType.cargo] ?? 0,
      siegeAttackBps: isDefending ? 0 : allAttackBps,
      siegeDefenseBps: isDefending ? cityFortressDefenseBps : allDefenseBps,
    );
  }
}

class CombatSimulationInput {
  const CombatSimulationInput({
    required this.attackerEntries,
    required this.defenderEntries,
    this.attackerBuffs = const CombatSideBuffs(),
    this.defenderBuffs = const CombatSideBuffs(),
    this.defenderWallLevel = 1,
    this.defenderTrapsCount = 0,
    this.attackerHospitalCap = 220,
    this.attackerHospitalUsed = 0,
    this.defenderHospitalCap = 220,
    this.defenderHospitalUsed = 0,
    this.attackerCoord = const MapCoord(x: 100, y: 100),
    this.defenderCoord = const MapCoord(x: 105, y: 105),
    this.attackerAvatarId = 'exec_gold',
    this.defenderAvatarId = 'exec_gold',
  });

  final List<UnitOrderEntry> attackerEntries;
  final List<UnitOrderEntry> defenderEntries;
  final CombatSideBuffs attackerBuffs;
  final CombatSideBuffs defenderBuffs;
  final int defenderWallLevel;
  final int defenderTrapsCount;
  final int attackerHospitalCap;
  final int attackerHospitalUsed;
  final int defenderHospitalCap;
  final int defenderHospitalUsed;
  final MapCoord attackerCoord;
  final MapCoord defenderCoord;
  final String attackerAvatarId;
  final String defenderAvatarId;
}

class CombatSimulationResult {
  const CombatSimulationResult({
    required this.attackerWon,
    required this.firstStrikeSide,
    required this.attackerAttackVsDefenseMultiplier,
    required this.defenderAttackVsDefenseMultiplier,
    required this.defenderDodgePct,
    required this.attackerDodgePct,
    required this.cargoSiegeReductionPct,
    required this.details,
  });

  final bool attackerWon;
  final String firstStrikeSide;
  final double attackerAttackVsDefenseMultiplier;
  final double defenderAttackVsDefenseMultiplier;
  final double defenderDodgePct;
  final double attackerDodgePct;
  final double cargoSiegeReductionPct;
  final BattleReportDetails details;
}

final class FiveStatCombatEngine {
  const FiveStatCombatEngine._();

  static CombatSimulationResult simulate(CombatSimulationInput input) {
    final _AggregatedSide att = _aggregateSide(
      entries: input.attackerEntries,
      buffs: input.attackerBuffs,
      oppDebuffs: input.defenderBuffs,
      isDefending: false,
    );
    final _AggregatedSide def = _aggregateSide(
      entries: input.defenderEntries,
      buffs: input.defenderBuffs,
      oppDebuffs: input.attackerBuffs,
      isDefending: true,
    );

    final double baseTrapPower = (input.defenderTrapsCount * 18.0) +
        (input.defenderWallLevel *
            95.0 *
            (1.0 + input.defenderBuffs.wallDurabilityBps / 10000.0));

    final double cargoShare =
        att.totalUnits > 0 ? att.cargoUnits / att.totalUnits : 0.0;
    final double cargoSiegeReduction = (cargoShare * 0.35).clamp(0.0, 0.55);
    final double effectiveTrapPower = baseTrapPower * (1.0 - cargoSiegeReduction);

    final double attAtkVsDef =
        ((att.effAttack / math.max(1.0, def.effDefense)) * 0.72)
            .clamp(0.15, 1.85);
    final double defAtkVsDef = ((math.max(120.0, def.effAttack + effectiveTrapPower) /
                math.max(1.0, att.effDefense)) *
            0.72)
        .clamp(0.15, 1.85);

    final String firstStrikeSide =
        att.avgSpeed >= def.avgSpeed ? 'attacker' : 'defender';
    final double attFirstMult = firstStrikeSide == 'attacker' ? 1.08 : 0.94;
    final double defFirstMult = firstStrikeSide == 'defender' ? 1.08 : 0.94;

    final double defDodgePct = ((def.avgEvasion /
                math.max(1.0, def.avgEvasion + att.avgSpeed * 1.45)) *
            0.65)
        .clamp(0.0, 0.45);
    final double attDodgePct = ((att.avgEvasion /
                math.max(1.0, att.avgEvasion + def.avgSpeed * 1.45)) *
            0.65)
        .clamp(0.0, 0.45);

    final double attCounter =
        att.dominantType.counterMultiplierAgainst(def.dominantType);
    final double defCounter =
        def.dominantType.counterMultiplierAgainst(att.dominantType);

    final double attVolley =
        att.effAttack * attCounter * attAtkVsDef * attFirstMult * (1.0 - defDodgePct);
    final double defVolley = (def.effAttack + effectiveTrapPower) *
        defCounter *
        defAtkVsDef *
        defFirstMult *
        (1.0 - attDodgePct);

    final bool attackerWon = attVolley >= defVolley;

    double attLossRatio =
        ((defVolley / math.max(100.0, att.effVitality * 1.35)) * 0.42)
            .clamp(0.05, 0.65);
    double defLossRatio =
        ((attVolley / math.max(100.0, def.effVitality * 1.35)) * 0.42)
            .clamp(0.05, 0.65);

    if (attackerWon) {
      attLossRatio = math.min(attLossRatio, 0.35);
      defLossRatio = math.max(defLossRatio, 0.25);
    } else {
      attLossRatio = math.max(attLossRatio, 0.30);
      defLossRatio = math.min(defLossRatio, 0.30);
    }

    final _CasualtySummary attCas = _applyCasualties(
      entries: input.attackerEntries,
      lossRatio: attLossRatio,
      buffs: input.attackerBuffs,
      hospitalCap: input.attackerHospitalCap,
      hospitalUsed: input.attackerHospitalUsed,
      woundedShare: 0.65,
    );
    final _CasualtySummary defCas = _applyCasualties(
      entries: input.defenderEntries,
      lossRatio: defLossRatio,
      buffs: input.defenderBuffs,
      hospitalCap: input.defenderHospitalCap,
      hospitalUsed: input.defenderHospitalUsed,
      woundedShare: 0.72,
    );

    final List<BattleSquadDetail> attSquads = attCas.squads
        .map(
          (BattleSquadDetail sq) => BattleSquadDetail(
            unitType: sq.unitType,
            tier: sq.tier,
            sent: sq.sent,
            survived: sq.survived,
            wounded: sq.wounded,
            dead: sq.dead,
            kills: att.totalUnits > 0
                ? (defCas.totalLosses * (sq.sent / att.totalUnits)).round()
                : 0,
          ),
        )
        .toList();

    final List<BattleSquadDetail> defSquads = defCas.squads
        .map(
          (BattleSquadDetail sq) => BattleSquadDetail(
            unitType: sq.unitType,
            tier: sq.tier,
            sent: sq.sent,
            survived: sq.survived,
            wounded: sq.wounded,
            dead: sq.dead,
            kills: def.totalUnits > 0
                ? (attCas.totalLosses * (sq.sent / def.totalUnits)).round()
                : 0,
          ),
        )
        .toList();

    final int trapsLost = (input.defenderTrapsCount * 0.20).floor();

    final BattleReportDetails details = BattleReportDetails(
      kingdomCode: 'K1',
      attackerCoord: input.attackerCoord,
      defenderCoord: input.defenderCoord,
      attackerAvatarId: input.attackerAvatarId,
      defenderAvatarId: input.defenderAvatarId,
      attackerPowerBefore: att.totalPower,
      attackerPowerLost: attCas.powerLost,
      defenderPowerBefore: def.totalPower + effectiveTrapPower.round(),
      defenderPowerLost: defCas.powerLost,
      attackerTotals: BattleSideTotals(
        sent: att.totalUnits,
        survived: attCas.survived,
        wounded: attCas.wounded,
        dead: attCas.dead,
        kills: defCas.totalLosses,
      ),
      defenderTotals: BattleSideTotals(
        sent: def.totalUnits,
        survived: defCas.survived,
        wounded: defCas.wounded,
        dead: defCas.dead,
        kills: attCas.totalLosses,
        trapsLost: trapsLost,
        wallLevel: input.defenderWallLevel,
      ),
      attackerBuffs: input.attackerBuffs.toReportBuffProfile(isDefending: false),
      defenderBuffs: input.defenderBuffs.toReportBuffProfile(isDefending: true),
      attackerClasses: attCas.classBreakdowns,
      defenderClasses: defCas.classBreakdowns,
      attackerSquads: attSquads,
      defenderSquads: defSquads,
      combatHighlights: BattleCombatHighlights(
        firstStrikeSide: firstStrikeSide,
        avgAttackerSpeed: double.parse(att.avgSpeed.toStringAsFixed(1)),
        avgDefenderSpeed: double.parse(def.avgSpeed.toStringAsFixed(1)),
        avgAttackerEvasion: double.parse(att.avgEvasion.toStringAsFixed(1)),
        avgDefenderEvasion: double.parse(def.avgEvasion.toStringAsFixed(1)),
        attDodgePct: double.parse((attDodgePct * 100).toStringAsFixed(1)),
        avgDodgePct: double.parse((defDodgePct * 100).toStringAsFixed(1)),
        roundsFought: 3,
      ),
    );

    return CombatSimulationResult(
      attackerWon: attackerWon,
      firstStrikeSide: firstStrikeSide,
      attackerAttackVsDefenseMultiplier: attAtkVsDef,
      defenderAttackVsDefenseMultiplier: defAtkVsDef,
      defenderDodgePct: defDodgePct,
      attackerDodgePct: attDodgePct,
      cargoSiegeReductionPct: cargoSiegeReduction,
      details: details,
    );
  }

  static _AggregatedSide _aggregateSide({
    required List<UnitOrderEntry> entries,
    required CombatSideBuffs buffs,
    required CombatSideBuffs oppDebuffs,
    required bool isDefending,
  }) {
    int totalUnits = 0;
    int cargoUnits = 0;
    int totalPower = 0;
    double effAttack = 0;
    double effDefense = 0;
    double effVitality = 0;
    double spdSum = 0;
    double evaSum = 0;
    UnitType dominantType = UnitType.infantry;
    int maxCount = -1;

    for (final UnitOrderEntry entry in entries) {
      if (entry.count <= 0) continue;
      final UnitTierStats stats =
          CombatCatalog.statsFor(entry.unitType, entry.tier);
      totalUnits += entry.count;
      totalPower += stats.power * entry.count;
      if (entry.unitType == UnitType.cargo) {
        cargoUnits += entry.count;
      }
      if (entry.count > maxCount) {
        maxCount = entry.count;
        dominantType = entry.unitType;
      }
      final double atkB = 1.0 + (buffs.attackBpsFor(entry.unitType) / 10000.0);
      final int debuffDef = oppDebuffs.enemyDefenseDebuffBps[entry.unitType] ?? 0;
      final double defB = math.max(
        0.55,
        1.0 +
            (buffs.defenseBpsFor(entry.unitType, isDefending: isDefending) -
                    debuffDef) /
                10000.0,
      );
      final double vitB =
          1.0 + (buffs.vitalityBpsFor(entry.unitType) / 10000.0);
      final double spdB = 1.0 + (buffs.allSpeedBps / 10000.0);
      final double evaB = math.max(
        0.50,
        1.0 + (buffs.allEvasionBps - oppDebuffs.enemyEvasionDebuffBps) / 10000.0,
      );

      effAttack += (stats.attack * entry.count) * atkB;
      effDefense += (stats.defense * entry.count) * defB;
      effVitality += (stats.vitality * entry.count) * vitB;
      spdSum += (stats.speed * entry.count) * spdB;
      evaSum += (stats.evasion * entry.count) * evaB;
    }

    return _AggregatedSide(
      totalUnits: totalUnits,
      cargoUnits: cargoUnits,
      totalPower: totalPower,
      effAttack: effAttack,
      effDefense: effDefense,
      effVitality: effVitality,
      avgSpeed: totalUnits > 0 ? spdSum / totalUnits : 16.0,
      avgEvasion: totalUnits > 0 ? evaSum / totalUnits : 10.0,
      dominantType: dominantType,
    );
  }

  static _CasualtySummary _applyCasualties({
    required List<UnitOrderEntry> entries,
    required double lossRatio,
    required CombatSideBuffs buffs,
    required int hospitalCap,
    required int hospitalUsed,
    required double woundedShare,
  }) {
    int hospRem = math.max(0, hospitalCap - hospitalUsed);
    int totalSurv = 0;
    int totalWounded = 0;
    int totalDead = 0;
    int powerLost = 0;

    final Map<UnitType, _ClassCounters> cls = <UnitType, _ClassCounters>{
      for (final UnitType t in UnitType.values) t: _ClassCounters(),
    };
    final List<BattleSquadDetail> squads = <BattleSquadDetail>[];

    for (final UnitOrderEntry entry in entries) {
      if (entry.count <= 0) continue;
      final UnitTierStats stats =
          CombatCatalog.statsFor(entry.unitType, entry.tier);
      final double vitMult =
          1.0 + (buffs.vitalityBpsFor(entry.unitType) / 10000.0);
      final double effLoss = (lossRatio / vitMult).clamp(0.0, 0.95);
      final int lost =
          (entry.count * effLoss).floor().clamp(0, entry.count);
      final int surv = math.max(0, entry.count - lost);
      final int wTarget = (lost * woundedShare).floor();
      final int wounded = math.min(wTarget, hospRem);
      hospRem = math.max(0, hospRem - wounded);
      final int dead = math.max(0, lost - wounded);

      totalSurv += surv;
      totalWounded += wounded;
      totalDead += dead;
      powerLost += stats.power * lost;

      final _ClassCounters c = cls[entry.unitType]!;
      c.sent += entry.count;
      c.survived += surv;
      c.wounded += wounded;
      c.dead += dead;

      squads.add(
        BattleSquadDetail(
          unitType: entry.unitType,
          tier: entry.tier,
          sent: entry.count,
          survived: surv,
          wounded: wounded,
          dead: dead,
        ),
      );
    }

    return _CasualtySummary(
      survived: totalSurv,
      wounded: totalWounded,
      dead: totalDead,
      powerLost: powerLost,
      squads: squads,
      classBreakdowns: UnitType.values
          .map(
            (UnitType t) => BattleClassBreakdown(
              unitType: t,
              sent: cls[t]!.sent,
              survived: cls[t]!.survived,
              wounded: cls[t]!.wounded,
              dead: cls[t]!.dead,
            ),
          )
          .toList(),
    );
  }
}

class _AggregatedSide {
  const _AggregatedSide({
    required this.totalUnits,
    required this.cargoUnits,
    required this.totalPower,
    required this.effAttack,
    required this.effDefense,
    required this.effVitality,
    required this.avgSpeed,
    required this.avgEvasion,
    required this.dominantType,
  });

  final int totalUnits;
  final int cargoUnits;
  final int totalPower;
  final double effAttack;
  final double effDefense;
  final double effVitality;
  final double avgSpeed;
  final double avgEvasion;
  final UnitType dominantType;
}

class _CasualtySummary {
  const _CasualtySummary({
    required this.survived,
    required this.wounded,
    required this.dead,
    required this.powerLost,
    required this.squads,
    required this.classBreakdowns,
  });

  final int survived;
  final int wounded;
  final int dead;
  final int powerLost;
  final List<BattleSquadDetail> squads;
  final List<BattleClassBreakdown> classBreakdowns;

  int get totalLosses => wounded + dead;
}

class _ClassCounters {
  int sent = 0;
  int survived = 0;
  int wounded = 0;
  int dead = 0;
}
