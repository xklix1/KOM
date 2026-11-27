import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/industrial_supply.dart';
import 'package:kom/features/hq/domain/mega_hub.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HqActionException implements Exception {
  const HqActionException({
    required this.message,
    this.isOffline = false,
  });

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

abstract class HqRepository {
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId);
  Future<CitySnapshot> refreshCity(String userId);
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  });
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  });
  Future<CitySnapshot> syncCompletedUpgrades(String userId);
  Stream<void> watchCityChanges(String userId);
  Future<void> disposeRealtime();
}

abstract interface class GuardedSpeedupHqRepository {
  Future<UpgradeRpcResult> speedupBuildingUpgradeWithBudget({
    required PlayerBuilding building,
    required String idempotencyKey,
    int? maxBullionCost,
  });
}

class SupabaseHqRepository
    implements HqRepository, GuardedSpeedupHqRepository {
  SupabaseHqRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _cityChannel;
  StreamController<void>? _cityController;

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    try {
      List<PlayerBuilding> existing = await _fetchBuildings(userId);
      if (existing.isEmpty) {
        await _tryInitializeBuildingsRpc(userId);
        existing = await _fetchBuildings(userId);
      }

      final Set<String> presentKeys = existing
          .map((PlayerBuilding b) => b.buildingKey)
          .toSet();
      final List<Map<String, Object?>> missingRows = <Map<String, Object?>>[];

      for (final BuildingDefinition def in BuildingCatalog.starterBuildings) {
        if (!presentKeys.contains(def.buildingKey)) {
          missingRows.add(<String, Object?>{
            'user_id': userId,
            'building_key': def.buildingKey,
            'level': 1,
          });
        }
      }
      if (!presentKeys.contains('grain_silo')) {
        missingRows.add(<String, Object?>{
          'user_id': userId,
          'building_key': 'grain_silo',
          'level': 1,
        });
      }

      if (missingRows.isNotEmpty) {
        try {
          await _client
              .from('player_buildings')
              .upsert(
                missingRows,
                onConflict: 'user_id,building_key',
                ignoreDuplicates: true,
              );
        } on PostgrestException {
          await _client.from('player_buildings').insert(missingRows);
        }
        existing = await _fetchBuildings(userId);
      }

      final DateTime deviceUtcNow = DateTime.now().toUtc();
      final bool hasExpiredUpgrade = existing.any(
        (PlayerBuilding b) =>
            b.upgradeEndsAt != null &&
            !b.upgradeEndsAt!.toUtc().isAfter(deviceUtcNow),
      );
      if (hasExpiredUpgrade) {
        return await syncCompletedUpgrades(userId);
      }

      return await refreshCity(userId);
    } on HqActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw HqActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) async {
    try {
      final PlayerProfile profile = await _fetchProfile(userId);
      final List<PlayerBuilding> rawBuildings = await _fetchBuildings(userId);
      final Map<String, Map<Object?, Object?>> queueByBuilding =
          await _fetchActiveQueue(userId);
      final EconomyGlobalConfig globalConfig = await _fetchGlobalConfig();
      final Map<String, BuildingEconomyConfig> buildingConfigs =
          await _fetchBuildingConfigs();
      final int worldMineDiscountBps = await _fetchWorldMineDiscountBps(userId);
      final Map<String, IndustrialSectorConfig> industrialConfigs =
          await _fetchIndustrialConfigs();
      final Map<String, PlayerIndustrialSector> industrialSectors =
          await _fetchPlayerIndustrialSectors(userId);
      final Map<String, MegaHubConfig> megaHubConfigs =
          await _fetchMegaHubConfigs();
      final Map<String, PlayerMegaHub> megaHubs =
          await _fetchPlayerMegaHubs(userId);

      final List<PlayerBuilding> merged = rawBuildings.map((PlayerBuilding b) {
        if (b.upgradeEndsAt != null) {
          return b;
        }
        final Map<Object?, Object?>? queueRow =
            queueByBuilding[b.id] ?? queueByBuilding[b.buildingKey];
        if (queueRow == null) {
          return b;
        }
        final PlayerBuilding queueOverlay = PlayerBuilding.fromJson(queueRow);
        return b.copyWith(
          isUpgradingFlag: true,
          targetLevel: queueOverlay.targetLevel ?? b.nextLevel,
          upgradeStartedAt:
              queueOverlay.upgradeStartedAt ?? b.upgradeStartedAt,
          upgradeEndsAt: queueOverlay.upgradeEndsAt ?? b.upgradeEndsAt,
        );
      }).toList();

      merged.sort((PlayerBuilding a, PlayerBuilding b) {
        return BuildingCatalog.orderIndex(a.buildingKey)
            .compareTo(BuildingCatalog.orderIndex(b.buildingKey));
      });

      return CitySnapshot(
        profile: profile,
        buildings: merged,
        economyGlobalConfig: globalConfig,
        economyBuildingConfigs: buildingConfigs,
        worldMineDiscountBps: worldMineDiscountBps,
        industrialConfigs: industrialConfigs,
        industrialSectors: industrialSectors,
        megaHubConfigs: megaHubConfigs,
        megaHubs: megaHubs,
      );
    } on HqActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw HqActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async {
    final List<Map<String, Object?>> candidateParams = <Map<String, Object?>>[
      <String, Object?>{
        'p_building_id': building.id,
        'p_idempotency_key': idempotencyKey,
      },
      <String, Object?>{
        'building_id': building.id,
        'idempotency_key': idempotencyKey,
      },
      <String, Object?>{
        'p_building_key': building.buildingKey,
        'p_idempotency_key': idempotencyKey,
      },
      <String, Object?>{
        'building_key': building.buildingKey,
        'idempotency_key': idempotencyKey,
      },
      <String, Object?>{
        'p_building_id': building.id,
      },
    ];

    try {
      Object? rpcResponse;
      bool invoked = false;
      PostgrestException? lastMissingSignature;

      for (final Map<String, Object?> params in candidateParams) {
        try {
          rpcResponse = await _client.rpc<Object?>(
            'start_building_upgrade',
            params: params,
          );
          invoked = true;
          break;
        } on PostgrestException catch (error) {
          if (error.code == 'PGRST202') {
            lastMissingSignature = error;
            continue;
          }
          throw HqActionException(
            message: _translateError(error.message),
            isOffline: false,
          );
        }
      }

      if (!invoked) {
        throw HqActionException(
          message: _translateError(
            lastMissingSignature?.message ??
                'RPC start_building_upgrade not found',
          ),
          isOffline: false,
        );
      }

      String? serverMessage;
      DateTime? serverNowUtc;
      if (rpcResponse is Map<Object?, Object?>) {
        final Object? ok = rpcResponse['success'] ?? rpcResponse['ok'];
        final Object? msg =
            rpcResponse['message'] ?? rpcResponse['error'] ?? rpcResponse['msg'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          serverMessage = msg.toString().trim();
        }
        final Object? rawNow = rpcResponse['server_now_utc'];
        if (rawNow is String) {
          serverNowUtc = DateTime.tryParse(rawNow.trim())?.toUtc();
        }
        if (ok == false) {
          throw HqActionException(
            message: _translateError(
              serverMessage ?? 'تعذر بدء الترقية من الخادم.',
            ),
            isOffline: false,
          );
        }
      }

      final CitySnapshot snapshot = await refreshCity(building.userId);
      return UpgradeRpcResult(
        success: true,
        message: serverMessage,
        updatedSnapshot: snapshot,
        serverNowUtc: serverNowUtc,
      );
    } on HqActionException {
      rethrow;
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async {
    try {
      final Object? rpcResponse = await _client.rpc<Object?>(
        'construct_player_building',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
      );

      String? serverMessage;
      DateTime? serverNowUtc;
      if (rpcResponse is Map<Object?, Object?>) {
        final Object? ok = rpcResponse['success'] ?? rpcResponse['ok'];
        final Object? msg =
            rpcResponse['message'] ?? rpcResponse['error'] ?? rpcResponse['msg'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          serverMessage = msg.toString().trim();
        }
        final Object? rawNow = rpcResponse['server_now_utc'];
        if (rawNow is String) {
          serverNowUtc = DateTime.tryParse(rawNow.trim())?.toUtc();
        }
        if (ok == false) {
          throw HqActionException(
            message: _translateError(
              serverMessage ?? 'تعذر إنشاء المبنى من الخادم.',
            ),
            isOffline: false,
          );
        }
      }

      final CitySnapshot snapshot = await refreshCity(userId);
      return UpgradeRpcResult(
        success: true,
        message: serverMessage,
        updatedSnapshot: snapshot,
        serverNowUtc: serverNowUtc,
      );
    } on HqActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw HqActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: building.userId,
        rpcName: 'collect_building_income',
        params: <String, Object?>{
          'p_building_id': building.id,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تحصيل أرباح المبنى من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'collect_all_buildings_income',
        params: <String, Object?>{
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تحصيل أرباح المشاريع من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: building.userId,
        rpcName: 'hire_building_workers',
        params: <String, Object?>{
          'p_building_id': building.id,
          'p_count': count,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر توظيف الكوادر من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: building.userId,
        rpcName: 'restock_building_supply',
        params: <String, Object?>{
          'p_building_id': building.id,
          'p_hours': hours,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر شحن التوريد من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: building.userId,
        rpcName: 'unlock_building_franchise',
        params: <String, Object?>{
          'p_building_id': building.id,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تفعيل الامتياز التجاري من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'unlock_industrial_sector',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر فتح ترخيص القطاع الصناعي من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'upgrade_industrial_stage',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_stage_index': stageIndex,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر ترقية مرحلة التصنيع من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'start_industrial_export_batch',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر بدء تجهيز وتصدير الحاوية من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'claim_industrial_export_batch',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تحصيل عوائد شحنة التصدير من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'upgrade_mega_hub_track',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_track_index': trackIndex,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر ترقية مسار المركز الإمبراطوري من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'start_mega_hub_mission',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر إطلاق دورة المركز الإمبراطوري من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'claim_mega_hub_mission',
        params: <String, Object?>{
          'p_building_key': buildingKey,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تحصيل عوائد المركز الإمبراطوري من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) =>
      _invokeOperatingRpc(
        userId: userId,
        rpcName: 'convert_dark_matter',
        params: <String, Object?>{
          'p_amount': amount,
          'p_target': target,
          'p_idempotency_key': idempotencyKey,
        },
        defaultErrorMessage: 'تعذر تحويل المادة المظلمة من الخادم.',
      );

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) =>
      speedupBuildingUpgradeWithBudget(
        building: building,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgradeWithBudget({
    required PlayerBuilding building,
    required String idempotencyKey,
    int? maxBullionCost,
  }) =>
      _invokeOperatingRpc(
        userId: building.userId,
        rpcName: 'speedup_building_upgrade',
        params: <String, Object?>{
          'p_building_id': building.id,
          'p_idempotency_key': idempotencyKey,
          'p_max_bullion_cost': ?maxBullionCost,
        },
        defaultErrorMessage: 'تعذر تسريع الترقية بالسبائك الذهبية من الخادم.',
      );

  Future<UpgradeRpcResult> _invokeOperatingRpc({
    required String userId,
    required String rpcName,
    required Map<String, Object?> params,
    required String defaultErrorMessage,
  }) async {
    try {
      final Object? rpcResponse = await _client.rpc<Object?>(
        rpcName,
        params: params,
      );

      String? serverMessage;
      DateTime? serverNowUtc;
      int? collectedCash;
      int? collectedFood;
      int? collectedIron;
      int? collectedOil;
      int? collectedBullion;
      int? collectedDarkMatter;
      int? buildingsCollectedCount;
      int? bullionSpent;

      if (rpcResponse is Map<Object?, Object?>) {
        final Object? ok = rpcResponse['success'] ?? rpcResponse['ok'];
        final Object? msg =
            rpcResponse['message'] ?? rpcResponse['error'] ?? rpcResponse['msg'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          serverMessage = msg.toString().trim();
        }
        final Object? rawNow = rpcResponse['server_now_utc'];
        if (rawNow is String) {
          serverNowUtc = DateTime.tryParse(rawNow.trim())?.toUtc();
        }
        int? parseInt(Object? v) {
          if (v is num) return v.toInt();
          if (v is String) return int.tryParse(v.trim());
          return null;
        }

        collectedCash = parseInt(rpcResponse['collected_cash']);
        collectedFood = parseInt(rpcResponse['collected_food']);
        collectedIron = parseInt(rpcResponse['collected_iron']);
        collectedOil = parseInt(rpcResponse['collected_oil']);
        collectedBullion = parseInt(rpcResponse['collected_bullion']);
        collectedDarkMatter = parseInt(rpcResponse['collected_dark_matter']);
        bullionSpent = parseInt(rpcResponse['bullion_spent']);
        buildingsCollectedCount = parseInt(
          rpcResponse['buildings_collected_count'] ??
              rpcResponse['buildings_collected'],
        );
        if (ok == false) {
          throw HqActionException(
            message: _translateError(serverMessage ?? defaultErrorMessage),
            isOffline: false,
          );
        }
      }

      final CitySnapshot snapshot = await refreshCity(userId);
      return UpgradeRpcResult(
        success: true,
        message: serverMessage,
        updatedSnapshot: snapshot,
        serverNowUtc: serverNowUtc,
        collectedCash: collectedCash,
        collectedFood: collectedFood,
        collectedIron: collectedIron,
        collectedOil: collectedOil,
        collectedBullion: collectedBullion,
        collectedDarkMatter: collectedDarkMatter,
        buildingsCollectedCount: buildingsCollectedCount,
        bullionSpent: bullionSpent,
      );
    } on HqActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw HqActionException(
        message: _translateError(error.message),
        isOffline: false,
      );
    } on SocketException catch (error) {
      throw HqActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw HqActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw HqActionException(message: error.toString(), isOffline: true);
    }
  }

  Future<EconomyGlobalConfig> _fetchGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('economy_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return EconomyGlobalConfig.fromJson(row);
      }
    } on Object {
      // Pre-migration fallback keeps app operable until step 5.1 is applied.
    }
    return EconomyGlobalConfig.defaults;
  }

  Future<Map<String, BuildingEconomyConfig>> _fetchBuildingConfigs() async {
    try {
      final List<Object?> rows =
          await _client.from('economy_building_configs').select();
      final Map<String, BuildingEconomyConfig> map =
          <String, BuildingEconomyConfig>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final BuildingEconomyConfig cfg = BuildingEconomyConfig.fromJson(item);
          if (cfg.buildingKey.isNotEmpty) {
            map[cfg.buildingKey] = cfg;
          }
        }
      }
      if (map.isNotEmpty) {
        return map;
      }
    } on Object {
      // Pre-migration fallback keeps app operable until step 5.1 is applied.
    }
    return OperatingEconomyCatalog.defaultsByKey;
  }

  Future<int> _fetchWorldMineDiscountBps(String userId) async {
    try {
      final Object? raw = await _client.rpc<Object?>(
        'get_player_world_mine_discount_bps',
        params: <String, Object?>{'p_user_id': userId},
      );
      if (raw is num) {
        return raw.toInt();
      }
      if (raw is String) {
        return int.tryParse(raw.trim()) ?? 0;
      }
    } on Object {
      return 0;
    }
    return 0;
  }

  Future<Map<String, IndustrialSectorConfig>> _fetchIndustrialConfigs() async {
    try {
      final List<Object?> rows =
          await _client.from('industrial_sector_configs').select();
      final Map<String, IndustrialSectorConfig> map =
          <String, IndustrialSectorConfig>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final IndustrialSectorConfig cfg =
              IndustrialSectorConfig.fromJson(item);
          if (cfg.buildingKey.isNotEmpty) {
            map[cfg.buildingKey] = cfg;
          }
        }
      }
      if (map.isNotEmpty) {
        return map;
      }
    } on Object {
      // Pre-migration fallback keeps app operable until step 5.2 is applied.
    }
    return IndustrialSectorCatalog.defaultsByKey;
  }

  Future<Map<String, PlayerIndustrialSector>> _fetchPlayerIndustrialSectors(
    String userId,
  ) async {
    try {
      final List<Object?> rows = await _client
          .from('player_industrial_sectors')
          .select()
          .eq('user_id', userId);
      final Map<String, PlayerIndustrialSector> map =
          <String, PlayerIndustrialSector>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final PlayerIndustrialSector row =
              PlayerIndustrialSector.fromJson(item);
          if (row.buildingKey.isNotEmpty) {
            map[row.buildingKey] = row;
          }
        }
      }
      return map;
    } on Object {
      return const <String, PlayerIndustrialSector>{};
    }
  }

  Future<Map<String, MegaHubConfig>> _fetchMegaHubConfigs() async {
    try {
      final List<Object?> rows =
          await _client.from('mega_hub_configs').select();
      final Map<String, MegaHubConfig> map = <String, MegaHubConfig>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final MegaHubConfig cfg = MegaHubConfig.fromJson(item);
          if (cfg.buildingKey.isNotEmpty) {
            map[cfg.buildingKey] = cfg;
          }
        }
      }
      if (map.isNotEmpty) {
        return map;
      }
    } on Object {
      // Pre-migration fallback keeps app operable until step 5.3 is applied.
    }
    return MegaHubCatalog.defaultsByKey;
  }

  Future<Map<String, PlayerMegaHub>> _fetchPlayerMegaHubs(
    String userId,
  ) async {
    try {
      final List<Object?> rows = await _client
          .from('player_mega_hubs')
          .select()
          .eq('user_id', userId);
      final Map<String, PlayerMegaHub> map = <String, PlayerMegaHub>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final PlayerMegaHub row = PlayerMegaHub.fromJson(item);
          if (row.buildingKey.isNotEmpty) {
            map[row.buildingKey] = row;
          }
        }
      }
      return map;
    } on Object {
      return const <String, PlayerMegaHub>{};
    }
  }

  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async {
    for (final String fn in const <String>[
      'complete_building_upgrades',
      'finalize_building_upgrades',
    ]) {
      try {
        await _client.rpc<Object?>(fn);
        break;
      } on PostgrestException catch (error) {
        if (error.code == 'PGRST202') {
          continue;
        }
        break;
      } on Object {
        break;
      }
    }
    return refreshCity(userId);
  }

  @override
  Stream<void> watchCityChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller =
        StreamController<void>.broadcast();
    _cityController = controller;

    final RealtimeChannel channel = _client.channel('kom_hq_city_$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_buildings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'player_profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_industrial_sectors',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'player_mega_hubs',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .subscribe();

    _cityChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _cityChannel;
    final StreamController<void>? controller = _cityController;

    _cityChannel = null;
    _cityController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  Future<void> _tryInitializeBuildingsRpc(String userId) async {
    for (final Map<String, Object?> params in <Map<String, Object?>>[
      <String, Object?>{'p_user_id': userId},
      <String, Object?>{},
    ]) {
      try {
        await _client.rpc<Object?>(
          'initialize_player_buildings',
          params: params,
        );
        return;
      } on PostgrestException catch (error) {
        if (error.code == 'PGRST202') {
          continue;
        }
        return;
      } on Object {
        return;
      }
    }
  }

  Future<List<PlayerBuilding>> _fetchBuildings(String userId) async {
    List<Object?> rows;
    try {
      rows = await _client
          .from('player_buildings')
          .select()
          .eq('user_id', userId);
    } on PostgrestException {
      rows = await _client
          .from('player_buildings')
          .select()
          .eq('player_id', userId);
    }

    final List<PlayerBuilding> buildings = <PlayerBuilding>[];
    for (final Object? item in rows) {
      if (item is Map<Object?, Object?>) {
        buildings.add(PlayerBuilding.fromJson(item));
      }
    }
    return buildings;
  }

  Future<PlayerProfile> _fetchProfile(String userId) async {
    Map<Object?, Object?>? row;
    try {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    } on PostgrestException {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
    }

    if (row == null) {
      throw const HqActionException(
        message: 'Player profile not found',
        isOffline: false,
      );
    }
    return PlayerProfile.fromJson(row);
  }

  Future<Map<String, Map<Object?, Object?>>> _fetchActiveQueue(
    String userId,
  ) async {
    try {
      final List<Object?> rows = await _client
          .from('build_queue')
          .select()
          .eq('user_id', userId);

      final Map<String, Map<Object?, Object?>> byKey =
          <String, Map<Object?, Object?>>{};
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final Object? buildingId = item['building_id'];
          final Object? buildingKey = item['building_key'];
          if (buildingId != null) {
            byKey[buildingId.toString()] = item;
          }
          if (buildingKey != null) {
            byKey[buildingKey.toString()] = item;
          }
        }
      }
      return byKey;
    } on PostgrestException {
      return const <String, Map<Object?, Object?>>{};
    } on Object {
      return const <String, Map<Object?, Object?>>{};
    }
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي غير كافٍ لإتمام هذه العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_RESOURCES')) {
      return 'مواردك الحالية (غذاء / حديد / بترول) غير كافية لإتمام هذه العملية.';
    }
    if (msg.startsWith('HQ_TOO_LOW')) {
      return 'لا يمكن تجاوز مستوى الشركة الأم — قم بترقية الشركة الأم أولاً.';
    }
    if (msg.startsWith('QUEUE_BUSY')) {
      return 'طابور البناء مشغول حالياً بترقية مبنى آخر.';
    }
    if (msg.startsWith('MAX_LEVEL')) {
      return 'المبنى وصل إلى الحد الأقصى (المستوى 30).';
    }
    if (msg.startsWith('ALREADY_BUILT')) {
      return 'هذا المبنى مشيّد بالفعل في مدينتك.';
    }
    if (msg.startsWith('INVALID_BUILDING_KEY')) {
      return 'معرّف المبنى غير معتمد في الخادم.';
    }
    if (msg.startsWith('MAX_WORKERS_REACHED')) {
      return 'بلغت طاقة الكوادر العاملة حدها الأقصى لهذا المستوى.';
    }
    if (msg.startsWith('SUPPLY_FULL')) {
      return 'مخزون التوريد ممتلئ بالفعل حتى السعة القصوى.';
    }
    if (msg.startsWith('FRANCHISE_NOT_ELIGIBLE')) {
      return 'الامتياز التجاري غير متاح لهذا القطاع.';
    }
    if (msg.startsWith('FRANCHISE_ALREADY_UNLOCKED')) {
      return 'الامتياز التجاري مفعّل بالفعل لهذا المشروع.';
    }
    if (msg.startsWith('FRANCHISE_LEVEL_TOO_LOW')) {
      return 'يتطلب تفعيل الامتياز التجاري وصول المشروع إلى المستوى 10.';
    }
    if (msg.startsWith('NOTHING_TO_COLLECT')) {
      return 'لا توجد أرباح متراكمة جاهزة للتحصيل حالياً.';
    }
    if (msg.startsWith('NOT_REVENUE_BUILDING')) {
      return 'هذه المنشأة لا تعمل بنظام التحصيل والتشغيل الدوري.';
    }
    if (msg.startsWith('SECTOR_ALREADY_UNLOCKED')) {
      return 'تم فتح ترخيص هذا القطاع الصناعي بالفعل.';
    }
    if (msg.startsWith('SECTOR_LOCKED')) {
      return 'يجب فتح ترخيص القطاع الصناعي أولاً.';
    }
    if (msg.startsWith('STAGE_PREREQUISITE_NOT_MET')) {
      return 'يجب ترقية مرحلة التصنيع السابقة للمستوى 1 أولاً.';
    }
    if (msg.startsWith('MAX_STAGE_LEVEL')) {
      return 'وصلت هذه المرحلة الصناعية للحد الأقصى.';
    }
    if (msg.startsWith('STAGES_INCOMPLETE')) {
      return 'يرجى ترقية المراحل الثلاث ووحدة اللوجستيات للمستوى 1 أولاً.';
    }
    if (msg.startsWith('BATCH_ALREADY_ACTIVE')) {
      return 'يوجد شحنة تصدير قيد التجهيز أو جاهزة للتحصيل حالياً.';
    }
    if (msg.startsWith('NO_ACTIVE_BATCH')) {
      return 'لا توجد شحنة تصدير نشطة حالياً.';
    }
    if (msg.startsWith('BATCH_NOT_READY')) {
      return 'شحنة الحاوية لم تكتمل بعد.';
    }
    if (msg.startsWith('BUILDING_NOT_OWNED')) {
      return 'يجب تشييد المصنع في المدينة أولاً.';
    }
    if (msg.startsWith('MAX_TRACK_LEVEL')) {
      return 'وصل هذا المسار الإمبراطوري إلى الحد الأقصى.';
    }
    if (msg.startsWith('MISSION_ALREADY_ACTIVE')) {
      return 'توجد مهمة نشطة أو جاهزة للتحصيل بالفعل في هذا المركز.';
    }
    if (msg.startsWith('NO_ACTIVE_MISSION')) {
      return 'لا توجد مهمة نشطة حالياً في هذا المركز.';
    }
    if (msg.startsWith('MISSION_NOT_READY')) {
      return 'الدورة الإمبراطورية لم تكتمل بعد.';
    }
    if (msg.startsWith('INSUFFICIENT_DARK_MATTER')) {
      return 'رصيد المادة المظلمة غير كافٍ لإتمام التحويل.';
    }
    if (msg.startsWith('DARK_MATTER_DAILY_CAP')) {
      return 'تم بلوغ الحد اليومي الأقصى لتحويل المادة المظلمة.';
    }
    if (msg.startsWith('INVALID_CONVERSION_TARGET')) {
      return 'وجهة التحويل غير معتمدة.';
    }
    if (msg.startsWith('INSUFFICIENT_BULLION')) {
      return 'رصيد السبائك الذهبية غير كافٍ لإتمام الإنهاء الفوري.';
    }
    if (msg.startsWith('FREE_WINDOW_EXPIRED')) {
      return 'انتهت مهلة الإنهاء المجاني على الخادم — يرجى تحديث الشاشة ولم يتم خصم أي سبائك.';
    }
    if (msg.startsWith('BULLION_COST_CHANGED')) {
      return 'تغيّرت تكلفة التسريع على الخادم — يرجى المحاولة مجدداً ولم يتم خصم أي سبائك.';
    }
    if (msg.startsWith('NO_ACTIVE_UPGRADE')) {
      return 'لا توجد ترقية نشطة حالياً لهذا المبنى.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'الخدمة غير محدثة في قاعدة البيانات — يرجى تطبيق أحدث ملف ترقية في Supabase ثم إعادة المحاولة.';
    }
    return msg;
  }
}

final Provider<HqRepository?> hqRepositoryProvider = Provider<HqRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseHqRepository(client);
  },
);
