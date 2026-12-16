import 'dart:math' as math;

import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:kom/features/research/domain/science_models.dart';

class CommanderCityDetails {
  const CommanderCityDetails({
    required this.powerScore,
    required this.commanderPower,
    required this.heroesPower,
    required this.troopsPower,
    required this.buildingsPower,
    required this.sciencePower,
    required this.trapsPower,
    required this.gearPower,
    required this.megaPower,
    required this.totalInCitadel,
    required this.infantryCount,
    required this.snipersCount,
    required this.warMachinesCount,
    required this.cargoCount,
    required this.marchingCount,
    required this.woundedCount,
    required this.killsTotal,
    required this.winsCount,
    required this.spyCount,
    required this.lossesTotal,
    required this.healedTotal,
    required this.strongestHeroPower,
    required this.strongestSquadPower,
    required this.maxMarches,
    required this.maxMarchHeroes,
    required this.marchSpeedBps,
    required this.returnSpeedBps,
    required this.gatherSpeedBps,
    required this.foodUpkeepPerHour,
    required this.wallLevel,
    required this.wallHp,
    required this.hospitalCapacity,
    required this.healSpeedBps,
    required this.staminaMax,
    required this.allAttackBps,
    required this.allDefenseBps,
    required this.allVitalityBps,
    required this.scienceBonuses,
    this.allianceName,
    this.allianceTag,
    this.allianceRole,
  });

  final int powerScore;
  final int commanderPower;
  final int heroesPower;
  final int troopsPower;
  final int buildingsPower;
  final int sciencePower;
  final int trapsPower;
  final int gearPower;
  final int megaPower;

  final int totalInCitadel;
  final int infantryCount;
  final int snipersCount;
  final int warMachinesCount;
  final int cargoCount;
  final int marchingCount;
  final int woundedCount;

  final int killsTotal;
  final int winsCount;
  final int spyCount;
  final int lossesTotal;
  final int healedTotal;
  final int strongestHeroPower;
  final int strongestSquadPower;

  final int maxMarches;
  final int maxMarchHeroes;
  final int marchSpeedBps;
  final int returnSpeedBps;
  final int gatherSpeedBps;
  final int foodUpkeepPerHour;

  final int wallLevel;
  final int wallHp;
  final int hospitalCapacity;
  final int healSpeedBps;
  final int staminaMax;

  final int allAttackBps;
  final int allDefenseBps;
  final int allVitalityBps;
  final ScienceBonusesSummary scienceBonuses;

  final String? allianceName;
  final String? allianceTag;
  final String? allianceRole;

  factory CommanderCityDetails.fromJson(
    Map<Object?, Object?> raw, {
    ScienceBonusesSummary fallbackScience = const ScienceBonusesSummary(),
  }) {
    final Map<String, Object?> pb = _mapOf(raw['power_breakdown']);
    final Map<String, Object?> tr = _mapOf(raw['troops']);
    final Map<String, Object?> br = _mapOf(raw['battle_record']);
    final Map<String, Object?> ms = _mapOf(raw['military_stats']);
    final Map<String, Object?> al = _mapOf(raw['alliance']);
    final Map<String, Object?> sciRaw = _mapOf(raw['science_bonuses']);
    final ScienceBonusesSummary sci = sciRaw.isNotEmpty
        ? ScienceBonusesSummary.fromJson(sciRaw)
        : fallbackScience;

    return CommanderCityDetails(
      powerScore: _asInt(pb['total_power']),
      commanderPower: _asInt(pb['commander_power']),
      heroesPower: _asInt(pb['heroes_power']),
      troopsPower: _asInt(pb['troops_power']),
      buildingsPower: _asInt(pb['buildings_power']),
      sciencePower: _asInt(pb['science_power']),
      trapsPower: _asInt(pb['traps_power']),
      gearPower: _asInt(pb['gear_power']),
      megaPower: _asInt(pb['mega_power']),
      totalInCitadel: _asInt(tr['total_in_citadel']),
      infantryCount: _asInt(tr['infantry']),
      snipersCount: _asInt(tr['snipers']),
      warMachinesCount: _asInt(tr['war_machines']),
      cargoCount: _asInt(tr['cargo']),
      marchingCount: _asInt(tr['marching']),
      woundedCount: _asInt(tr['wounded']),
      killsTotal: _asInt(br['kills_total']),
      winsCount: _asInt(br['wins_count']),
      spyCount: _asInt(br['spy_count']),
      lossesTotal: _asInt(br['losses_total']),
      healedTotal: _asInt(br['healed_total']),
      strongestHeroPower: _asInt(br['strongest_hero_power']),
      strongestSquadPower: _asInt(br['strongest_squad_power']),
      maxMarches: math.max(1, _asInt(ms['max_marches'], fallback: 2)),
      maxMarchHeroes: math.max(1, _asInt(ms['max_march_heroes'], fallback: 2)),
      marchSpeedBps: _asInt(ms['march_speed_bps']),
      returnSpeedBps: _asInt(ms['return_speed_bps']),
      gatherSpeedBps: _asInt(ms['gather_speed_bps']),
      foodUpkeepPerHour: _asInt(ms['food_upkeep_per_hour']),
      wallLevel: math.max(1, _asInt(ms['wall_level'], fallback: 1)),
      wallHp: math.max(2000, _asInt(ms['wall_hp'], fallback: 2000)),
      hospitalCapacity:
          math.max(100, _asInt(ms['hospital_capacity'], fallback: 220)),
      healSpeedBps: _asInt(ms['heal_speed_bps']),
      staminaMax: math.max(100, _asInt(ms['stamina_max'], fallback: 120)),
      allAttackBps: _asInt(ms['all_attack_bps']),
      allDefenseBps: _asInt(ms['all_defense_bps']),
      allVitalityBps: _asInt(ms['all_vitality_bps']),
      scienceBonuses: sci,
      allianceName: _asStr(al['name']),
      allianceTag: _asStr(al['tag']),
      allianceRole: _asStr(al['role']),
    );
  }

  factory CommanderCityDetails.fromLocalState({
    required PlayerProfile profile,
    required List<PlayerBuilding> buildings,
    required GearBonusSummary gearBonuses,
    required List<PlayerUnitStack> units,
    required List<PlayerHero> heroes,
    required ScienceBonusesSummary scienceBonuses,
    CityDefenseState? defense,
    List<BattleReport> reports = const <BattleReport>[],
    int maxMarches = 2,
    int maxMarchHeroes = 2,
    String? allianceName,
    String? allianceTag,
    String? allianceRole,
  }) {
    int buildingPower = 0;
    for (final PlayerBuilding b in buildings) {
      buildingPower +=
          OperatingEconomyCalculator.computeBuildingPower(b.buildingKey, b.level);
    }

    int inf = 0;
    int snp = 0;
    int wm = 0;
    int crg = 0;
    int marching = 0;
    int wounded = 0;
    int troopPower = 0;
    for (final PlayerUnitStack u in units) {
      final int inCity = u.readyCount + u.shelteredCount;
      switch (u.unitType) {
        case UnitType.infantry:
          inf += inCity;
        case UnitType.snipers:
          snp += inCity;
        case UnitType.warMachines:
          wm += inCity;
        case UnitType.cargo:
          crg += inCity;
      }
      marching += u.marchingCount;
      wounded += u.woundedCount;
      final UnitTierStats st = CombatCatalog.statsFor(u.unitType, u.tier);
      troopPower += (inCity + u.marchingCount) * st.power;
    }

    int heroPower = 0;
    int strongestHero = 0;
    for (final PlayerHero h in heroes) {
      if (!h.isUnlocked) {
        continue;
      }
      final int p = h.powerScore;
      heroPower += p;
      strongestHero = math.max(strongestHero, p);
    }

    final int trapsPower = defense == null
        ? 0
        : (defense.antiArmorTraps +
                defense.antiSniperTraps +
                defense.antiInfantryTraps) *
            TrapType.powerEach;
    final int cmdPower = profile.commanderLevel * 2500 + profile.vipLevel * 1500;
    final int gearPower = gearBonuses.totalPowerBonus;
    final int totalInCitadel = inf + snp + wm + crg;
    final int effectiveTotal = math.max(
      profile.powerScore,
      buildingPower + troopPower + heroPower + gearPower,
    );
    final int megaAndScience = math.max(
      0,
      effectiveTotal - buildingPower - troopPower - heroPower - gearPower,
    );

    int kills = 0;
    int wins = 0;
    int spy = 0;
    int losses = 0;
    for (final BattleReport r in reports) {
      if (r.outcome == 'victory') {
        wins++;
      }
      if (r.reportType == 'spy') {
        spy++;
      }
      if (r.reportType == 'defense') {
        kills += r.richDetails?.defenderTotals.kills ?? r.attackerLosses;
        losses += r.defenderLosses;
      } else {
        kills += r.richDetails?.attackerTotals.kills ?? r.defenderLosses;
        losses += r.attackerLosses;
      }
    }

    return CommanderCityDetails(
      powerScore: effectiveTotal,
      commanderPower: cmdPower,
      heroesPower: heroPower,
      troopsPower: troopPower,
      buildingsPower: buildingPower,
      sciencePower: megaAndScience,
      trapsPower: trapsPower,
      gearPower: gearPower,
      megaPower: 0,
      totalInCitadel: totalInCitadel,
      infantryCount: inf,
      snipersCount: snp,
      warMachinesCount: wm,
      cargoCount: crg,
      marchingCount: marching,
      woundedCount: wounded,
      killsTotal: kills,
      winsCount: wins,
      spyCount: spy,
      lossesTotal: losses,
      healedTotal: 0,
      strongestHeroPower: strongestHero,
      strongestSquadPower: troopPower + strongestHero,
      maxMarches: maxMarches,
      maxMarchHeroes: maxMarchHeroes,
      marchSpeedBps: scienceBonuses.bps('sup_march_speed_bps'),
      returnSpeedBps: scienceBonuses.bps('sup_return_speed_bps'),
      gatherSpeedBps: scienceBonuses.bps('sup_gather_speed_bps') +
          gearBonuses.gatherSpeedBps,
      foodUpkeepPerHour: (totalInCitadel * 1.2).round(),
      wallLevel: defense?.wallLevel ?? 1,
      wallHp: defense?.wallHp ?? 2000,
      hospitalCapacity: defense?.hospitalCapacity ?? 220,
      healSpeedBps: scienceBonuses.bps('sup_heal_speed_bps'),
      staminaMax: profile.staminaMax,
      allAttackBps:
          scienceBonuses.bps('mil_all_attack_bps') + gearBonuses.attackBps,
      allDefenseBps: scienceBonuses.bps('mil_all_defense_bps') +
          gearBonuses.defenseBps,
      allVitalityBps: gearBonuses.vitalityBps,
      scienceBonuses: scienceBonuses,
      allianceName: allianceName,
      allianceTag: allianceTag,
      allianceRole: allianceRole,
    );
  }
}

Map<String, Object?> _mapOf(Object? raw) {
  if (raw is Map<Object?, Object?>) {
    final Map<String, Object?> out = <String, Object?>{};
    for (final MapEntry<Object?, Object?> e in raw.entries) {
      if (e.key != null) {
        out[e.key.toString()] = e.value;
      }
    }
    return out;
  }
  return const <String, Object?>{};
}

int _asInt(Object? value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? fallback;
  }
  return fallback;
}

String? _asStr(Object? value) {
  if (value == null) {
    return null;
  }
  final String trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}
