import 'dart:async';

import 'package:flutter/material.dart' hide HeroController;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/gear/presentation/widgets/crystal_forge_sheet.dart';
import 'package:kom/features/gear/presentation/widgets/gear_detail_sheet.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/data/hero_repository.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/heroes/presentation/heroes_hall_screen.dart';
import 'package:kom/features/heroes/presentation/widgets/hero_detail_sheet.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/research/data/science_repository.dart';
import 'package:kom/features/research/domain/science_models.dart';

final DateTime _m4Now = DateTime.utc(2026, 11, 25, 20, 0, 0);

final RegExp _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

const PlayerProfile _m4Profile = PlayerProfile(
  id: 'player-m4-1',
  accountCode: 'KOM-M4001',
  displayName: 'قائد الميدان الرابع',
  hqLevel: 12,
  cash: 500000,
  food: 350000,
  iron: 350000,
  oil: 250000,
  bullion: 250,
  powerScore: 32000,
  vipLevel: 5,
  stamina: 110,
  staminaMax: 120,
  commanderLevel: 8,
  commanderXp: 640,
  maxRebelLevelDefeated: 2,
  activeGearLoadout: 'dev',
);

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-m4-test';
}

class _StubEnvService implements AppEnvironmentService {
  @override
  Future<AppEnvironmentInfo> load() async =>
      const AppEnvironmentInfo(version: '1.0.0', isIos: false);
}

class _StubConfigCache implements ConfigCacheService {
  @override
  Future<String?> readActiveConfigVersion() async => '1.0.0';
  @override
  Future<void> writeActiveConfigVersion(String version) async {}
}

class _StubBootRepo implements BootRepository {
  _StubBootRepo(this.profile);

  final PlayerProfile profile;

  @override
  Future<void> disposeRealtime() async {}
  @override
  Future<String> ensureAuthenticatedUserId() async => profile.id;
  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];
  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      profile;
  @override
  Future<DateTime> fetchServerNowUtc() async => _m4Now;
  @override
  Future<SystemSettings> fetchSystemSettings() async => const SystemSettings(
        isMaintenance: false,
        whitelistedDevices: <String>[],
        androidMinVersion: '1.0.0',
        androidLatestVersion: '1.0.0',
        iosMinVersion: '1.0.0',
        iosLatestVersion: '1.0.0',
        activeConfigVersion: '1.0.0',
      );
  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) =>
      const Stream<PlayerSanction>.empty();
  @override
  Stream<SystemSettings> watchSystemSettings() =>
      const Stream<SystemSettings>.empty();
}

class _FakeM4HeroRepo implements HeroRepository {
  _FakeM4HeroRepo({
    List<PlayerHero>? initialHeroes,
    this.maxMarchHeroes = 3,
    this.busyHeroKeys = const <String>[],
  }) : heroes = initialHeroes ??
            PlayerHero.starterRoster()
                .map(
                  (PlayerHero h) => h.heroKey == 'hero_infantry_layla'
                      ? h.copyWith(shards: 10)
                      : h,
                )
                .toList();

  List<PlayerHero> heroes;
  int maxMarchHeroes;
  int genericShards = 12;
  int xpBooksSmall = 4;
  int xpBooksLarge = 2;
  List<String> busyHeroKeys;
  Completer<HeroesSnapshot>? pendingRecruitCompleter;
  String? lastIdempotencyKey;
  List<String>? lastAssignedGarrison;

  HeroesSnapshot _snapshot() => HeroesSnapshot(
        heroes: List<PlayerHero>.from(heroes),
        maxMarchHeroes: maxMarchHeroes,
        genericShards: genericShards,
        xpBooksSmall: xpBooksSmall,
        xpBooksLarge: xpBooksLarge,
        busyHeroKeys: List<String>.from(busyHeroKeys),
      );

  @override
  Future<HeroesSnapshot> loadHeroes() async => _snapshot();

  @override
  Future<HeroesSnapshot> recruitOrStarUp({
    required String heroKey,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    if (pendingRecruitCompleter != null) {
      return pendingRecruitCompleter!.future;
    }
    heroes = heroes.map((PlayerHero h) {
      if (h.heroKey != heroKey) return h;
      if (!h.isUnlocked) {
        return h.copyWith(isUnlocked: true, stars: 1, shards: 0);
      }
      return h.copyWith(stars: (h.stars + 1).clamp(1, HeroCatalog.maxStars));
    }).toList();
    return _snapshot();
  }

  @override
  Future<HeroesSnapshot> grantHeroXp({
    required String heroKey,
    required String bookItemKey,
    required int quantity,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final bool isLarge = bookItemKey == 'hero_xp_book_large';
    if (isLarge && xpBooksLarge >= quantity) {
      xpBooksLarge -= quantity;
    } else if (!isLarge && xpBooksSmall >= quantity) {
      xpBooksSmall -= quantity;
    }
    final int xpGain = (isLarge ? 2500 : 500) * quantity;
    heroes = heroes.map((PlayerHero h) {
      if (h.heroKey != heroKey) return h;
      int lvl = h.level;
      int xp = h.xp + xpGain;
      while (lvl < HeroCatalog.maxLevel && xp >= HeroCatalog.xpToNextLevel(lvl)) {
        xp -= HeroCatalog.xpToNextLevel(lvl);
        lvl += 1;
      }
      return h.copyWith(level: lvl, xp: xp);
    }).toList();
    return _snapshot();
  }

  @override
  Future<HeroesSnapshot> assignGarrison({
    required List<String> heroKeys,
  }) async {
    lastAssignedGarrison = List<String>.from(heroKeys);
    heroes = heroes.map((PlayerHero h) {
      final int idx = heroKeys.indexOf(h.heroKey);
      if (idx == -1) {
        return h.copyWith(clearGarrisonSlot: true);
      }
      return h.copyWith(garrisonSlot: idx + 1);
    }).toList();
    return _snapshot();
  }
}

ExecutiveGearItem _setSocketLevel(
  ExecutiveGearItem item,
  CrystalColor color,
  int level,
) {
  switch (color) {
    case CrystalColor.red:
      return item.copyWith(socketRedLevel: level);
    case CrystalColor.blue:
      return item.copyWith(socketBlueLevel: level);
    case CrystalColor.green:
      return item.copyWith(socketGreenLevel: level);
    case CrystalColor.purple:
      return item.copyWith(socketPurpleLevel: level);
  }
}

class _FakeM4GearRepo implements GearRepository {
  _FakeM4GearRepo()
      : profile = _m4Profile,
        items = _buildAll16Items(_m4Profile.id),
        crystalInventory = <String, int>{
          'crystal_red_lv1': 2,
          'crystal_blue_lv1': 1,
          'crystal_purple_lv1': 4,
          'crystal_green_lv2': 1,
        };

  PlayerProfile profile;
  List<ExecutiveGearItem> items;
  Map<String, int> crystalInventory;
  Completer<GearSnapshot>? pendingSwitchCompleter;
  String? lastIdempotencyKey;

  static List<ExecutiveGearItem> _buildAll16Items(String userId) {
    return GearCatalog.allSlots.map((GearSlotDefinition def) {
      return ExecutiveGearItem.fromDefinition(
        userId: userId,
        def: def,
        level: 4,
        isEquipped: true,
      );
    }).toList();
  }

  GearLoadout get _activeLoadout => GearLoadout.fromKey(profile.activeGearLoadout);

  GearSnapshot _snapshot() => GearSnapshot(
        profile: profile,
        items: List<ExecutiveGearItem>.from(items),
        activeLoadout: _activeLoadout,
        crystalInventory: Map<String, int>.from(crystalInventory),
      );

  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async => _snapshot();

  @override
  Future<GearSnapshot> refreshGear(String userId) async => _snapshot();

  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async =>
      _snapshot();

  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    return _snapshot();
  }

  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) async {
    items = items
        .map((ExecutiveGearItem i) =>
            i.slot == slot ? i.copyWith(isEquipped: isEquipped) : i)
        .toList();
    return _snapshot();
  }

  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) async {
    if (pendingSwitchCompleter != null) {
      return pendingSwitchCompleter!.future;
    }
    profile = profile.copyWith(activeGearLoadout: loadout.key);
    return _snapshot();
  }

  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final String key = CrystalCatalog.itemKey(color, level);
    final int owned = crystalInventory[key] ?? 0;
    if (owned > 0) {
      if (owned == 1) {
        crystalInventory.remove(key);
      } else {
        crystalInventory[key] = owned - 1;
      }
      items = items.map((ExecutiveGearItem i) {
        if (i.slot != slot) return i;
        final int oldLvl = i.socketLevelOf(color);
        if (oldLvl > 0) {
          final String oldKey = CrystalCatalog.itemKey(color, oldLvl);
          crystalInventory[oldKey] = (crystalInventory[oldKey] ?? 0) + 1;
        }
        return _setSocketLevel(i, color, level);
      }).toList();
    }
    return _snapshot();
  }

  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    items = items.map((ExecutiveGearItem i) {
      if (i.slot != slot) return i;
      final int oldLvl = i.socketLevelOf(color);
      if (oldLvl > 0) {
        final String oldKey = CrystalCatalog.itemKey(color, oldLvl);
        crystalInventory[oldKey] = (crystalInventory[oldKey] ?? 0) + 1;
      }
      return _setSocketLevel(i, color, 0);
    }).toList();
    return _snapshot();
  }

  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    final String fromKey = CrystalCatalog.itemKey(color, fromLevel);
    final String toKey = CrystalCatalog.itemKey(color, fromLevel + 1);
    final int need = mergeCount * CrystalCatalog.mergeRatio;
    final int owned = crystalInventory[fromKey] ?? 0;
    if (owned >= need) {
      final int rem = owned - need;
      if (rem == 0) {
        crystalInventory.remove(fromKey);
      } else {
        crystalInventory[fromKey] = rem;
      }
      crystalInventory[toKey] = (crystalInventory[toKey] ?? 0) + mergeCount;
    }
    return _snapshot();
  }

  @override
  Stream<void> watchGearChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeM4HqRepo implements HqRepository {
  _FakeM4HqRepo(this.profile);

  final PlayerProfile profile;

  List<PlayerBuilding> get _buildings => BuildingCatalog.starterBuildings
      .map(
        (BuildingDefinition def) => PlayerBuilding(
          id: 'b-${def.buildingKey}',
          userId: profile.id,
          buildingKey: def.buildingKey,
          level: 5,
        ),
      )
      .toList();

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: _buildings);
  @override
  Future<CitySnapshot> refreshCity(String userId) async =>
      CitySnapshot(profile: profile, buildings: _buildings);
  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, collectedCash: 0, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, collectedCash: 0, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(userId));
  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(success: true, updatedSnapshot: await refreshCity(building.userId));
  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async =>
      refreshCity(userId);
  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

class _FakeM4ScienceRepo implements ScienceRepository {
  @override
  Future<ScienceHubSnapshot> cancelResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m4Profile.id);
  @override
  Future<ScienceHubSnapshot> speedupResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m4Profile.id);
  @override
  Future<ScienceHubSnapshot> startResearch({
    required String techKey,
    required String idempotencyKey,
  }) async =>
      syncScienceHub(userId: _m4Profile.id);
  @override
  Future<ScienceHubSnapshot> syncScienceHub({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async =>
      ScienceHubSnapshot(
        researchCenterLevel: fallbackCenterLevel,
        progressByKey: const <String, PlayerScienceProgress>{},
        bonuses: const ScienceBonusesSummary(),
        profile: fallbackProfile ?? _m4Profile,
        serverNowUtc: _m4Now,
      );
}

class _FakeM4WorldMapRepo implements WorldMapRepository {
  @override
  Future<WorldMapTile> ensurePlayerMapHq() async => const WorldMapTile(
        x: 100,
        y: 100,
        tileType: WorldTileType.playerHq,
        level: 12,
        ownerUserId: 'player-m4-1',
        ownerName: 'قائد الميدان الرابع',
      );
  @override
  Future<List<WorldMapTile>> fetchViewportTiles(MapViewportBounds bounds) async =>
      const <WorldMapTile>[];
  @override
  Future<List<WorldMapBookmark>> fetchBookmarks(String userId) async =>
      const <WorldMapBookmark>[];
  @override
  Future<WorldMapBookmark> saveBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async =>
      WorldMapBookmark(id: 'b1', x: x, y: y, label: label, category: category);
  @override
  Future<void> deleteBookmark({required int x, required int y}) async {}
  @override
  Stream<WorldMapTile> watchTileUpdates() => const Stream<WorldMapTile>.empty();
  @override
  Future<void> disposeRealtime() async {}
}

class _FakeM4CombatRepo implements CombatRepository {
  List<String>? lastDispatchedHeroKeys;
  String? lastDispatchIdempotencyKey;

  @override
  Future<CombatSnapshot> fetchCombatOverview({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return CombatSnapshot(
      profile: fallbackProfile ?? _m4Profile,
      defense: CityDefenseState(userId: userId, wallLevel: 5),
      units: const <PlayerUnitStack>[
        PlayerUnitStack(
          id: 'u-infantry-3',
          userId: 'player-m4-1',
          unitType: UnitType.infantry,
          tier: 3,
          readyCount: 150,
        ),
      ],
      marches: const <WorldMarch>[],
      rallies: const <WorldRally>[],
      reports: const <BattleReport>[],
      maxMarches: 3,
    );
  }

  @override
  Future<void> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    required String idempotencyKey,
    List<String> heroKeys = const <String>[],
  }) async {
    lastDispatchedHeroKeys = List<String>.from(heroKeys);
    lastDispatchIdempotencyKey = idempotencyKey;
  }

  @override
  Future<void> activatePeaceShield({required int durationHours, required String idempotencyKey}) async {}
  @override
  Future<void> buildTraps({required TrapType trapType, required int quantity, required String idempotencyKey}) async {}
  @override
  Future<void> claimCompletedHealing() async {}
  @override
  Future<void> claimCompletedTraining() async {}
  @override
  Future<void> deleteReport(String reportId) async {}
  @override
  Future<int> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async =>
      0;
  @override
  Future<void> disposeRealtime() async {}
  @override
  Future<void> joinRally({required String rallyId, required List<UnitOrderEntry> units, required String idempotencyKey}) async {}
  @override
  Future<void> launchRally({required int targetX, required int targetY, required int prepMinutes, required List<UnitOrderEntry> units, required String idempotencyKey}) async {}
  @override
  Future<void> markReportRead(String reportId) async {}
  @override
  Future<void> recallMarch({required String marchId, required String idempotencyKey}) async {}
  @override
  Future<void> resolveDueMarches() async {}
  @override
  Future<void> shareReportToChat({required String reportId, required String channel, required String idempotencyKey}) async {}
  @override
  Future<void> speedupUnitHealing({required UnitType unitType, required int tier, required String idempotencyKey}) async {}
  @override
  Future<void> speedupUnitTraining({required UnitType unitType, required int tier, required String idempotencyKey}) async {}
  @override
  Future<void> startHealUnits({required UnitType unitType, required int tier, required int quantity, required String idempotencyKey}) async {}
  @override
  Future<bool> toggleReportFavorite(String reportId) async => false;
  @override
  Future<void> trainUnits({required UnitType unitType, required int tier, required int quantity, required String idempotencyKey}) async {}
  @override
  Future<void> updateHideoutShelter({required UnitType unitType, required int tier, required int shelteredCount}) async {}
  @override
  Future<void> upgradeDefenseStructure({required DefenseStructureType structure, required String idempotencyKey}) async {}
  @override
  Future<void> vaultTransferCash({required bool isDeposit, required int amount, required String idempotencyKey}) async {}
  @override
  Stream<void> watchCombatChanges(String userId) => const Stream<void>.empty();
}

Widget _buildM4Harness({
  required Locale locale,
  required Widget home,
  _FakeM4HeroRepo? heroRepo,
  _FakeM4GearRepo? gearRepo,
  _FakeM4CombatRepo? combatRepo,
  PlayerProfile profile = _m4Profile,
}) {
  final ServerTimeSync timeSync = ServerTimeSync();
  final BootController bootController = BootController(
    repository: _StubBootRepo(profile),
    isBackendConfigured: true,
    deviceIdentityService: _StubDeviceService(),
    appEnvironmentService: _StubEnvService(),
    configCacheService: _StubConfigCache(),
    serverTimeSync: timeSync,
  );
  bootController.state = BootState(
    progress: 1.0,
    stage: BootStage.ready,
    gateStatus: BootGateStatus.ready,
    playerProfile: profile,
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      localeProvider.overrideWith((Ref _) => locale),
      hqRepositoryProvider.overrideWithValue(_FakeM4HqRepo(profile)),
      gearRepositoryProvider.overrideWithValue(gearRepo ?? _FakeM4GearRepo()),
      heroRepositoryProvider.overrideWithValue(heroRepo ?? _FakeM4HeroRepo()),
      combatRepositoryProvider.overrideWithValue(combatRepo ?? _FakeM4CombatRepo()),
      worldMapRepositoryProvider.overrideWithValue(_FakeM4WorldMapRepo()),
      scienceRepositoryProvider.overrideWithValue(_FakeM4ScienceRepo()),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const <Locale>[
        AppConstants.arabicLocale,
        AppConstants.englishLocale,
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.darkTheme,
      home: home,
    ),
  );
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('KOM 2.0 Milestone 4 — 8 Heroes Domain & Controller', () {
    test('catalog defines 16 heroes (4 per class), 4 skills each, and exact scaling', () {
      expect(HeroCatalog.heroes.length, 16);
      for (final UnitType cls in UnitType.values) {
        expect(HeroCatalog.byClass(cls).length, 4);
      }
      for (final HeroDefinition def in HeroCatalog.heroes) {
        expect(def.skills.length, 4);
        expect(def.skills.map((HeroSkillSpec s) => s.unlockStar).toList(), <int>[1, 2, 3, 4]);
      }

      expect(HeroCatalog.xpToNextLevel(1), 250);
      expect(HeroCatalog.starUpShardCost(1), 15);
      expect(HeroCatalog.starUpShardCost(2), 30);
      expect(HeroCatalog.starUpShardCost(3), 50);
      expect(HeroCatalog.starUpShardCost(4), 80);

      // Starter Tariq Lv.1 1-star => Skill 1 only (500 bps infantry_defense_bps).
      const PlayerHero tariqLv1 = PlayerHero(
        heroKey: 'hero_infantry_tariq',
        isUnlocked: true,
        level: 1,
        stars: 1,
      );
      expect(
        HeroBonusesCalculator.aggregateForHeroes(const <PlayerHero>[tariqLv1]),
        const <String, int>{'infantry_defense_bps': 500},
      );

      // Promoted Tariq Lv.10 2-star => Skill 1 (500 + 150 + 9*25 = 875) + Skill 2 (600); Skill 3 locked.
      const PlayerHero tariqLv10S2 = PlayerHero(
        heroKey: 'hero_infantry_tariq',
        isUnlocked: true,
        level: 10,
        stars: 2,
      );
      expect(
        HeroBonusesCalculator.aggregateForHeroes(const <PlayerHero>[tariqLv10S2]),
        const <String, int>{
          'infantry_defense_bps': 875,
          'garrison_defense_bps': 600,
        },
      );
    });

    test('HeroController sends UUID v4 idempotency keys without optimistic unlock', () async {
      final _FakeM4HeroRepo repo = _FakeM4HeroRepo();
      final HeroController controller = HeroController(repository: repo);
      await controller.initializeHeroes();

      expect(controller.state.heroByKey('hero_infantry_layla')?.isUnlocked, isFalse);

      final Completer<HeroesSnapshot> completer = Completer<HeroesSnapshot>();
      repo.pendingRecruitCompleter = completer;

      final Future<bool> op = controller.recruitOrStarUp('hero_infantry_layla');
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.isMutating, isTrue);
      expect(controller.state.heroByKey('hero_infantry_layla')?.isUnlocked, isFalse);
      expect(repo.lastIdempotencyKey, matches(_uuidV4Regex));

      completer.complete(
        HeroesSnapshot(
          heroes: repo.heroes
              .map(
                (PlayerHero h) => h.heroKey == 'hero_infantry_layla'
                    ? h.copyWith(isUnlocked: true, stars: 1, shards: 0)
                    : h,
              )
              .toList(),
          maxMarchHeroes: 3,
          genericShards: 12,
        ),
      );
      final bool ok = await op;
      expect(ok, isTrue);
      expect(controller.state.heroByKey('hero_infantry_layla')?.isUnlocked, isTrue);
    });
  });

  group('KOM 2.0 Milestone 4 — Heroes Hall UI (360x640 AR/EN)', () {
    for (final Locale locale in const <Locale>[
      AppConstants.arabicLocale,
      AppConstants.englishLocale,
    ]) {
      testWidgets('Conquerors HeroesHallScreen 4-column grid, filters, sort & HeroDetailSheet (${locale.languageCode})',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final _FakeM4HeroRepo heroRepo = _FakeM4HeroRepo();
        await tester.pumpWidget(
          _buildM4Harness(
            locale: locale,
            heroRepo: heroRepo,
            home: const HeroesHallScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byKey(const Key('heroes_inventory_bar')), findsOneWidget);
        expect(find.byKey(const Key('garrison_slot_1')), findsOneWidget);
        expect(find.byKey(const Key('garrison_slot_2')), findsOneWidget);
        expect(find.byKey(const Key('heroes_sort_button')), findsOneWidget);

        final Finder listScrollable = find.byType(Scrollable).last;
        for (final HeroDefinition def in HeroCatalog.heroes) {
          final Finder card = find.byKey(Key('hero_card_${def.heroKey}'));
          await tester.scrollUntilVisible(
            card,
            120,
            scrollable: listScrollable,
          );
          expect(card, findsOneWidget);
        }
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('heroes_sort_button')));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('hero_filter_infantry')));
        await tester.pump();
        expect(find.byKey(const Key('hero_card_hero_infantry_tariq')), findsOneWidget);
        expect(find.byKey(const Key('hero_card_hero_infantry_layla')), findsOneWidget);
        expect(find.byKey(const Key('hero_card_hero_snipers_zaid')), findsNothing);

        // Tapping a hero tile in the grid opens HeroDetailSheet directly.
        await tester.tap(find.byKey(const Key('hero_card_hero_infantry_layla')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));
        expect(find.byType(HeroDetailSheet), findsOneWidget);

        // Switch to Promote tab for recruitment & XP books
        await tester.tap(find.byKey(const Key('hero_tab_promote')));
        await tester.pump();
        final Finder recruitBtn = find.byKey(const Key('hero_recruit_or_star_btn'));
        await tester.ensureVisible(recruitBtn);
        await tester.tap(recruitBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(heroRepo.lastIdempotencyKey, matches(_uuidV4Regex));

        final Finder smallBookBtn = find.byKey(const Key('hero_use_small_book_btn'));
        await tester.ensureVisible(smallBookBtn);
        await tester.tap(smallBookBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Confirm bulk XP book dialog cleanly on 360x640 viewport.
        expect(find.byKey(const Key('hero_bulk_xp_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('hero_bulk_xp_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Switch to Skills tab to inspect Hero Skills.
        await tester.tap(find.byKey(const Key('hero_tab_skills')));
        await tester.pump();
        final Finder skill0 = find.byKey(const Key('hero_skill_node_0'));
        await tester.ensureVisible(skill0);
        expect(skill0, findsOneWidget);
        expect(find.byKey(const Key('hero_skill_node_1')), findsOneWidget);
        expect(find.byKey(const Key('hero_skill_node_2')), findsOneWidget);

        // Switch to Garrison tab for Garrison assignment.
        await tester.tap(find.byKey(const Key('hero_tab_garrison')));
        await tester.pump();
        final Finder garrison1Btn = find.byKey(const Key('hero_assign_garrison_1'));
        await tester.ensureVisible(garrison1Btn);
        await tester.tap(garrison1Btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(heroRepo.lastAssignedGarrison, <String>['hero_infantry_layla']);

        // Bottom Conquerors hero switcher switches showcased hero cleanly.
        final Finder tariqSwitcher =
            find.byKey(const Key('hero_switcher_hero_infantry_tariq'));
        expect(tariqSwitcher, findsOneWidget);
        await tester.tap(tariqSwitcher);
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('KOM 2.0 Milestone 4 — Dual Gear (2x8) & 4-Socket Crystals', () {
    test('aggregators count 16 slots per active loadout & stack Crystal bonuses', () {
      expect(GearCatalog.slots.length, 8);
      expect(GearCatalog.warSlots.length, 8);
      expect(GearCatalog.allSlots.length, 16);
      expect(CrystalColor.values.length * CrystalCatalog.maxLevel, 24);
      expect(CrystalCatalog.bonusBps(CrystalColor.red, 2), 300);
      expect(CrystalCatalog.bonusBps(CrystalColor.purple, 3), 350);

      final List<ExecutiveGearItem> items = <ExecutiveGearItem>[
        const ExecutiveGearItem(
          id: 'd1',
          userId: 'u',
          slot: GearSlot.watch,
          level: 1,
          rarity: GearRarity.common,
          buildSpeedBonusBps: 500,
          costReductionBps: 0,
          profitBonusBps: 0,
          powerBonus: 100,
          isEquipped: true,
          socketRedLevel: 1, // +150 atk
        ),
        const ExecutiveGearItem(
          id: 'w1',
          userId: 'u',
          slot: GearSlot.warWeapon,
          level: 1,
          rarity: GearRarity.rare,
          buildSpeedBonusBps: 0,
          costReductionBps: 0,
          profitBonusBps: 0,
          attackBonusBps: 600,
          powerBonus: 200,
          isEquipped: true,
          socketRedLevel: 2, // +300 atk
          socketPurpleLevel: 3, // +350 speed & +350 evasion
        ),
      ];

      final GearBonusSummary devSum = GearBonusCalculator.aggregateEquipped(
        items,
        activeLoadout: GearLoadout.dev,
      );
      expect(devSum.buildSpeedBonusBps, 500);
      expect(devSum.attackBps, 150);
      expect(devSum.speedBps, 0);

      final GearBonusSummary warSum = GearBonusCalculator.aggregateEquipped(
        items,
        activeLoadout: GearLoadout.war,
      );
      expect(warSum.buildSpeedBonusBps, 0);
      expect(warSum.attackBps, 900);
      expect(warSum.speedBps, 350);
      expect(warSum.evasionBps, 350);
    });

    test('GearController switches loadouts without optimistic mutation', () async {
      final _FakeM4GearRepo gearRepo = _FakeM4GearRepo();
      final GearController controller = GearController(repository: gearRepo);
      await controller.initializeGear(userId: _m4Profile.id);

      expect(controller.state.activeLoadout, GearLoadout.dev);

      final Completer<GearSnapshot> completer = Completer<GearSnapshot>();
      gearRepo.pendingSwitchCompleter = completer;

      final Future<bool> op = controller.switchLoadout(GearLoadout.war);
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.isMutating, isTrue);
      expect(controller.state.activeLoadout, GearLoadout.dev);

      final PlayerProfile updatedProfile = _m4Profile.copyWith(activeGearLoadout: 'war');
      completer.complete(
        GearSnapshot(
          profile: updatedProfile,
          items: gearRepo.items,
          activeLoadout: GearLoadout.war,
          crystalInventory: gearRepo.crystalInventory,
        ),
      );
      final bool ok = await op;
      expect(ok, isTrue);
      expect(controller.state.activeLoadout, GearLoadout.war);
    });

    for (final Locale locale in const <Locale>[
      AppConstants.arabicLocale,
      AppConstants.englishLocale,
    ]) {
      testWidgets('Dual gear switch, socket/unsocket, & Crystal Forge merge (${locale.languageCode})',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final _FakeM4GearRepo gearRepo = _FakeM4GearRepo();
        await tester.pumpWidget(
          _buildM4Harness(
            locale: locale,
            gearRepo: gearRepo,
            home: const ProfileGearScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byKey(const Key('gear_loadout_dev_btn')), findsOneWidget);
        expect(find.byKey(const Key('gear_loadout_war_btn')), findsOneWidget);
        expect(find.byKey(const Key('open_crystal_forge_button')), findsOneWidget);
        expect(find.byKey(const Key('commander_xp_bar')), findsOneWidget);
        expect(find.byKey(const Key('commander_stamina_bar')), findsOneWidget);
        expect(find.byKey(const Key('gear_slot_watch')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch to War Loadout.
        final Finder warBtn = find.byKey(const Key('gear_loadout_war_btn'));
        await tester.ensureVisible(warBtn);
        await tester.tap(warBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byKey(const Key('gear_slot_war_weapon')), findsOneWidget);

        // Open War Weapon detail sheet, socket Red Lv.1, then unsocket for free.
        await tester.ensureVisible(find.byKey(const Key('gear_slot_war_weapon')));
        await tester.tap(find.byKey(const Key('gear_slot_war_weapon')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(GearDetailSheet), findsOneWidget);

        final Finder redSocket = find.byKey(const Key('gear_socket_red'));
        await tester.ensureVisible(redSocket);
        await tester.tap(redSocket);
        await tester.pump();

        final Finder sockLv1 = find.byKey(const Key('socket_crystal_red_lv1'));
        await tester.ensureVisible(sockLv1);
        await tester.tap(sockLv1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(gearRepo.lastIdempotencyKey, matches(_uuidV4Regex));
        expect(gearRepo.crystalInventory['crystal_red_lv1'], 1);

        final Finder unsockBtn = find.byKey(const Key('unsocket_crystal_red'));
        await tester.ensureVisible(unsockBtn);
        await tester.tap(unsockBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(gearRepo.lastIdempotencyKey, matches(_uuidV4Regex));
        expect(gearRepo.crystalInventory['crystal_red_lv1'], 2);

        Navigator.of(tester.element(find.byType(GearDetailSheet))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final Finder forgeBtn = find.byKey(const Key('open_crystal_forge_button'));
        await tester.ensureVisible(forgeBtn);
        await tester.tap(forgeBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(CrystalForgeSheet), findsOneWidget);

        await tester.tap(find.byKey(const Key('crystal_tab_purple')));
        await tester.pump();

        final Finder mergePurple = find.byKey(const Key('merge_crystal_purple_lv1'));
        await tester.ensureVisible(mergePurple);
        await tester.tap(mergePurple);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(gearRepo.lastIdempotencyKey, matches(_uuidV4Regex));
        expect(gearRepo.crystalInventory['crystal_purple_lv1'], 1);
        expect(gearRepo.crystalInventory['crystal_purple_lv2'], 1);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('KOM 2.0 Milestone 4 — March Dispatch Hero Picker', () {
    testWidgets('enforces maxMarchHeroes cap, blocks busy heroes, and submits selected heroKeys',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final List<PlayerHero> roster = PlayerHero.starterRoster().map((PlayerHero h) {
        if (h.heroKey == 'hero_infantry_tariq' ||
            h.heroKey == 'hero_snipers_zaid' ||
            h.heroKey == 'hero_cargo_omar' ||
            h.heroKey == 'hero_infantry_layla') {
          return h.copyWith(isUnlocked: true, level: 5);
        }
        return h;
      }).toList();

      final _FakeM4HeroRepo heroRepo = _FakeM4HeroRepo(
        initialHeroes: roster,
        maxMarchHeroes: 2,
        busyHeroKeys: const <String>['hero_snipers_zaid'],
      );
      final _FakeM4CombatRepo combatRepo = _FakeM4CombatRepo();

      await tester.pumpWidget(
        _buildM4Harness(
          locale: AppConstants.arabicLocale,
          heroRepo: heroRepo,
          combatRepo: combatRepo,
          home: const Scaffold(
            body: MarchDispatchSheet(
              marchType: MarchType.gather,
              targetCoord: MapCoord(x: 108, y: 108),
              targetLabel: 'حقل نفط',
              tileLevel: 2,
              targetResourceRemaining: 50000,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.byKey(const Key('march_hero_picker')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final Finder zaidChip = find.byKey(const Key('march_hero_chip_hero_snipers_zaid'));
      await tester.ensureVisible(zaidChip);
      expect(tester.widget<FilterChip>(zaidChip).onSelected, isNull);

      final Finder tariqChip = find.byKey(const Key('march_hero_chip_hero_infantry_tariq'));
      final Finder omarChip = find.byKey(const Key('march_hero_chip_hero_cargo_omar'));
      final Finder laylaChip = find.byKey(const Key('march_hero_chip_hero_infantry_layla'));
      await tester.ensureVisible(tariqChip);
      await tester.tap(tariqChip);
      await tester.pump();
      await tester.ensureVisible(omarChip);
      await tester.tap(omarChip);
      await tester.pump();

      expect(tester.widget<FilterChip>(laylaChip).onSelected, isNull);

      final Finder maxInfantryBtn = find.byKey(const Key('march_max_infantry_3'));
      await tester.ensureVisible(maxInfantryBtn);
      await tester.tap(maxInfantryBtn);
      await tester.pump();

      // Verify preset slot & Fast Pick controls are mounted cleanly.
      expect(find.byKey(const Key('march_fast_pick_button')), findsOneWidget);
      expect(find.byKey(const Key('march_preset_2')), findsOneWidget);
      expect(find.byKey(const Key('dispatch_back_arrow')), findsOneWidget);

      final Finder confirmBtn = find.byKey(const Key('dispatch_march_confirm_button'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(combatRepo.lastDispatchIdempotencyKey, matches(_uuidV4Regex));
      expect(
        combatRepo.lastDispatchedHeroKeys,
        const <String>['hero_infantry_tariq', 'hero_cargo_omar'],
      );
      expect(tester.takeException(), isNull);
    });
  });
}
