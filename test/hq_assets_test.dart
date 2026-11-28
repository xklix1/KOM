import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'All 17 Batch 1 Night Metropolis assets are bundled with valid PNG headers',
    () async {
      expect(GameAssets.batch1All.length, 17);

      for (final String assetPath in GameAssets.batch1All) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }
    },
  );

  test(
    'BuildingCatalog maps all 7 starter buildings to Batch 1 sprites without changing DB keys',
    () {
      expect(BuildingCatalog.starterBuildings.length, 7);
      final Map<String, String> byKey = <String, String>{
        for (final BuildingDefinition def in BuildingCatalog.starterBuildings)
          def.buildingKey: def.assetPath,
      };

      expect(byKey['parent_hq'], GameAssets.buildingParentHq);
      expect(byKey['kiosk'], GameAssets.buildingKiosk);
      expect(byKey['coffee_cart'], GameAssets.buildingCoffeeCart);
      expect(byKey['farm'], GameAssets.buildingFarm);
      expect(byKey['supermarket'], GameAssets.buildingSupermarket);
      expect(byKey['software_company'], GameAssets.buildingSoftwareCo);
      expect(byKey['shipping_company'], GameAssets.buildingShippingCo);
    },
  );

  test(
    'All 11 Batch 2 support building and gear assets are bundled with valid PNG headers',
    () async {
      expect(GameAssets.batch2All.length, 11);
      expect(GameAssets.allVisualAssets.length, 156);

      for (final String assetPath in GameAssets.batch2All) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }
    },
  );

  test(
    'GearCatalog maps 8 dev + 8 war slots and preserves Batch 2 gear PNG assets',
    () {
      expect(GearCatalog.slots.length, 8);
      expect(GearCatalog.warSlots.length, 8);
      final Map<GearSlot, String?> bySlot = <GearSlot, String?>{
        for (final GearSlotDefinition def in GearCatalog.slots)
          def.slot: def.assetPath,
      };

      expect(bySlot[GearSlot.watch], GameAssets.gearWatch);
      expect(bySlot[GearSlot.suit], GameAssets.gearSuit);
      expect(bySlot[GearSlot.phone], GameAssets.gearPhone);
      expect(bySlot[GearSlot.car], GameAssets.gearCar);
      expect(bySlot[GearSlot.office], GameAssets.gearOffice);
      expect(bySlot[GearSlot.ring], GameAssets.gearRing);
    },
  );

  test(
    'BuildingCatalog exposes all 5 support buildings mapped to Batch 2 sprites without altering starterBuildings',
    () {
      expect(BuildingCatalog.starterBuildings.length, 7);
      expect(BuildingCatalog.supportBuildings.length, 5);

      final Map<String, String> byKey = <String, String>{
        for (final SupportBuildingDefinition def
            in BuildingCatalog.supportBuildings)
          def.buildingKey: def.assetPath,
      };

      expect(byKey['research_center'], GameAssets.buildingResearchCenter);
      expect(byKey['hr_office'], GameAssets.buildingHrOffice);
      expect(byKey['storage'], GameAssets.buildingStorage);
      expect(byKey['alliance_hq'], GameAssets.buildingAllianceHq);
      expect(byKey['gear_workshop'], GameAssets.buildingGearWorkshop);
    },
  );

  test(
    'Executive HUD portrait avatar asset is bundled with valid PNG header',
    () async {
      final ByteData data = await rootBundle.load(GameAssets.hudExecAvatar);
      final Uint8List bytes = data.buffer.asUint8List();
      expect(bytes.length, greaterThan(100));
      expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
    },
  );

  test(
    'All 28 Batch 3 expansion, world map, and defense assets are bundled with valid PNG headers',
    () async {
      expect(GameAssets.batch3ExpansionBuildings.length, 14);
      expect(GameAssets.batch3WorldMap.length, 6);
      expect(GameAssets.batch3Defense.length, 8);
      expect(GameAssets.batch3All.length, 28);
      expect(GameAssets.allVisualAssets.length, 156);

      for (final String assetPath in GameAssets.batch3All) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }
    },
  );

  test(
    'BuildingCatalog maps all 14 expansion projects (HQ 11-30) to Batch 3 sprites',
    () async {
      expect(BuildingCatalog.expansionBuildings.length, 14);
      expect(BuildingCatalog.resourceBuildings.length, 3);
      expect(BuildingCatalog.militaryBuildings.length, 4);
      expect(BuildingCatalog.allBuildings.length, 33);

      expect(GameAssets.batch4ResourceBuildings.length, 3);
      for (final String assetPath in GameAssets.batch4ResourceBuildings) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }

      expect(GameAssets.batch5MilitaryBuildings.length, 4);
      for (final String assetPath in GameAssets.batch5MilitaryBuildings) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }

      final Map<String, String> militaryByKey = <String, String>{
        for (final BuildingDefinition def in BuildingCatalog.militaryBuildings)
          def.buildingKey: def.assetPath,
      };
      expect(
        militaryByKey['infantry_barracks'],
        GameAssets.buildingInfantryBarracks,
      );
      expect(
        militaryByKey['snipers_barracks'],
        GameAssets.buildingSnipersBarracks,
      );
      expect(
        militaryByKey['war_machines_barracks'],
        GameAssets.buildingWarMachinesBarracks,
      );
      expect(
        militaryByKey['cargo_barracks'],
        GameAssets.buildingCargoBarracks,
      );

      final Map<String, String> byKey = <String, String>{
        for (final BuildingDefinition def in BuildingCatalog.expansionBuildings)
          def.buildingKey: def.assetPath,
      };

      expect(byKey['import_export'], GameAssets.buildingImportExport);
      expect(byKey['food_factory'], GameAssets.buildingFoodFactory);
      expect(byKey['production_studio'], GameAssets.buildingProductionStudio);
      expect(byKey['solar_power'], GameAssets.buildingSolarPower);
      expect(byKey['hospital'], GameAssets.buildingHospital);
      expect(byKey['corporate_bank'], GameAssets.buildingCorporateBank);
      expect(byKey['car_factory'], GameAssets.buildingCarFactory);
      expect(byKey['chip_factory'], GameAssets.buildingChipFactory);
      expect(byKey['petrochemicals'], GameAssets.buildingPetrochemicals);
      expect(byKey['oil_refinery'], GameAssets.buildingOilRefinery);
      expect(byKey['airport'], GameAssets.buildingAirport);
      expect(byKey['rocket_factory'], GameAssets.buildingRocketFactory);
      expect(byKey['satellites'], GameAssets.buildingSatellites);
      expect(byKey['space_station'], GameAssets.buildingSpaceStation);
    },
  );

  test(
    'WorldTileType and CombatCatalog map all World Map and Defense sprites cleanly',
    () {
      expect(WorldTileType.globalExchange.assetPath, GameAssets.mapGlobalExchange);
      expect(WorldTileType.playerHq.assetPath, GameAssets.buildingParentHq);
      expect(WorldTileType.oilWell.assetPath, GameAssets.mapOilWell);
      expect(WorldTileType.mineralMine.assetPath, GameAssets.mapMineralMine);
      expect(WorldTileType.farmland.assetPath, GameAssets.mapFarmland);
      expect(WorldTileType.powerPlant.assetPath, GameAssets.mapPowerPlant);
      expect(WorldTileType.pveFirm.assetPath, GameAssets.mapPveFirm);
      expect(WorldTileType.rebelCamp.assetPath, GameAssets.mapPveFirm);
      expect(WorldTileType.empty.assetPath, isNull);

      expect(
        DefenseStructureType.securityWall.assetPath,
        GameAssets.defenseSecurityWall,
      );
      expect(
        DefenseStructureType.emergencyCenter.assetPath,
        GameAssets.defenseEmergencyCenter,
      );
      expect(DefenseStructureType.vault.assetPath, GameAssets.defenseVault);
      expect(DefenseStructureType.hideout.assetPath, GameAssets.defenseHideout);

      expect(TrapType.antiArmorTrap.assetPath, GameAssets.defenseAntiArmorTrap);
      expect(TrapType.antiSniperTrap.assetPath, GameAssets.defenseAntiSniperTrap);
      expect(
        TrapType.antiInfantryTrap.assetPath,
        GameAssets.defenseAntiInfantryTrap,
      );
      expect(GameAssets.defensePeaceShield, isNotEmpty);
    },
  );

  test(
    'All 8 Batch 6 Conquerors Hero showcase portraits are bundled with valid PNG headers',
    () async {
      expect(GameAssets.batch6Heroes.length, 8);
      for (final String assetPath in GameAssets.batch6Heroes) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(1000), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }
    },
  );

  test(
    'All 40 Batch 7 unit tier cards are bundled with valid PNG headers and unitTierAsset maps cleanly',
    () async {
      expect(GameAssets.batch7UnitTierCards.length, 40);
      for (final String assetPath in GameAssets.batch7UnitTierCards) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(1000), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must start with PNG magic bytes',
        );
      }
      for (int tier = 1; tier <= 10; tier++) {
        for (final String unitClass in <String>[
          'infantry',
          'snipers',
          'war_machines',
          'cargo',
        ]) {
          expect(
            GameAssets.unitTierAsset(unitClass, tier),
            isNotNull,
            reason: '${unitClass}_t$tier must exist',
          );
        }
      }
      expect(GameAssets.unitTierAsset('infantry', 1), GameAssets.unitInfantryT1);
      expect(GameAssets.unitTierAsset('guards', 1), GameAssets.unitInfantryT1);
      expect(
        GameAssets.unitTierAsset('infantry', 10),
        GameAssets.unitInfantryT10,
      );
      expect(GameAssets.unitTierAsset('snipers', 1), GameAssets.unitSnipersT1);
      expect(GameAssets.unitTierAsset('snipers', 6), GameAssets.unitSnipersT6);
      expect(GameAssets.unitTierAsset('snipers', 10), GameAssets.unitSnipersT10);
      expect(GameAssets.unitTierAsset('hackers', 6), GameAssets.unitSnipersT6);
      expect(
        GameAssets.unitTierAsset('war_machines', 1),
        GameAssets.unitWarMachinesT1,
      );
      expect(
        GameAssets.unitTierAsset('war_machines', 10),
        GameAssets.unitWarMachinesT10,
      );
      expect(
        GameAssets.unitTierAsset('media', 1),
        GameAssets.unitWarMachinesT1,
      );
      expect(GameAssets.unitTierAsset('cargo', 6), GameAssets.unitCargoT6);
      expect(GameAssets.unitTierAsset('cargo', 10), GameAssets.unitCargoT10);
      expect(GameAssets.unitTierAsset('unknown', 1), isNull);
    },
  );

  test(
    'All extended gear, hero skills, profile medals, executive avatars, and HUD emblems are bundled as valid PNGs',
    () async {
      expect(GameAssets.extendedGearAssets.length, 10);
      expect(GameAssets.heroSkillAssets.length, 24);
      expect(GameAssets.profileMedals.length, 6);
      expect(GameAssets.hudExtendedAssets.length, 12);

      for (final GearSlotDefinition slot in GearCatalog.allSlots) {
        expect(slot.assetPath, isNotNull, reason: '${slot.slotKey} needs PNG');
        final ByteData data = await rootBundle.load(slot.assetPath!);
        expect(
          data.buffer.asUint8List().sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '${slot.assetPath} must be PNG',
        );
      }

      for (final ProfileAvatarOption avatar in GearCatalog.avatarOptions) {
        expect(avatar.assetPath, isNotNull, reason: '${avatar.id} needs PNG');
        final ByteData data = await rootBundle.load(avatar.assetPath!);
        expect(
          data.buffer.asUint8List().sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '${avatar.assetPath} must be PNG',
        );
      }

      for (final HeroDefinition hero in HeroCatalog.heroes) {
        for (final HeroSkillSpec skill in hero.skills) {
          final String skillPath = GameAssets.heroSkillAsset(skill.key);
          final ByteData data = await rootBundle.load(skillPath);
          expect(
            data.buffer.asUint8List().sublist(0, 4),
            <int>[0x89, 0x50, 0x4E, 0x47],
            reason: '$skillPath must be PNG',
          );
        }
      }

      for (final String assetPath in <String>[
        ...GameAssets.profileMedals,
        ...GameAssets.hudExtendedAssets,
      ]) {
        final ByteData data = await rootBundle.load(assetPath);
        final Uint8List bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(100), reason: assetPath);
        expect(
          bytes.sublist(0, 4),
          <int>[0x89, 0x50, 0x4E, 0x47],
          reason: '$assetPath must be PNG',
        );
      }
    },
  );
}
