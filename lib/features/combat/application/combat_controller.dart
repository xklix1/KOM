import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/notifications/local_notification_service.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/data/combat_repository.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class CombatController extends StateNotifier<CombatState> {
  CombatController({
    required this._repository,
    required this._serverTimeSync,
    this._onProfileUpdated,
    this._myHqCoordGetter,
  }) : super(const CombatState());

  final CombatRepository? _repository;
  final ServerTimeSync _serverTimeSync;
  final ValueChanged<PlayerProfile>? _onProfileUpdated;
  final MapCoord? Function()? _myHqCoordGetter;

  StreamSubscription<void>? _realtimeSub;
  String? _activeUserId;
  PlayerProfile? _fallbackProfile;
  bool _isInitializing = false;
  bool _isResolvingTimers = false;

  Future<void> initializeCombat({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _activeUserId = userId;
    _fallbackProfile = fallbackProfile;

    final CombatRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        profile: fallbackProfile ?? state.profile,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل مركز العمليات.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isOffline: false,
      currentUserId: userId,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final CombatSnapshot snapshot = await repo.fetchCombatOverview(
        userId: userId,
        fallbackProfile: fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, isLoading: false);
      _attachRealtime(repo, userId);
    } on CombatActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> refreshCombat() async {
    final CombatRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final CombatSnapshot snapshot = await repo.fetchCombatOverview(
        userId: userId,
        fallbackProfile: state.profile ?? _fallbackProfile,
      );
      if (!mounted) {
        return;
      }
      _applySnapshot(snapshot, isLoading: false);
      if (_realtimeSub == null) {
        _attachRealtime(repo, userId);
      }
    } on CombatActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  Future<void> syncCompletedTimersIfDue() async {
    if (_isResolvingTimers) {
      return;
    }
    final CombatRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    final DateTime nowUtc = _serverTimeSync.nowUtc;
    final bool hasDueTraining = state.units.any(
      (PlayerUnitStack s) => s.isTrainingReadyToClaimAt(nowUtc),
    );
    final bool hasDueHealing = state.units.any(
      (PlayerUnitStack s) => s.isHealingReadyToClaimAt(nowUtc),
    );
    final bool hasDueMarches = state.worldActiveMarches.any(
      (WorldMarch m) => m.isReadyToResolveAt(nowUtc),
    );
    final bool hasDueRallies = state.rallies.any(
      (WorldRally r) =>
          r.status == 'preparing' && r.prepRemainingAt(nowUtc) == Duration.zero,
    );

    if (!hasDueTraining &&
        !hasDueHealing &&
        !hasDueMarches &&
        !hasDueRallies) {
      return;
    }

    _isResolvingTimers = true;
    try {
      if (hasDueTraining) {
        await repo.claimCompletedTraining();
      }
      if (hasDueHealing) {
        await repo.claimCompletedHealing();
      }
      if (hasDueMarches || hasDueRallies) {
        await repo.resolveDueMarches();
      }
      final CombatSnapshot refreshed = await repo.fetchCombatOverview(
        userId: userId,
        fallbackProfile: state.profile ?? _fallbackProfile,
      );
      if (mounted) {
        _applySnapshot(refreshed);
      }
    } on Object {
      // Keep last confirmed snapshot on transient network issue.
    } finally {
      _isResolvingTimers = false;
    }
  }

  Future<bool> trainUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
  }) async {
    return _runMutation(
      successMessage: 'تم بدء تدريب $quantity من ${unitType.label(isArabic: true)}.',
      action: (CombatRepository repo) async {
        await repo.trainUnits(
          unitType: unitType,
          tier: tier,
          quantity: quantity,
          idempotencyKey: UuidGenerator.v4(),
        );
        unawaited(SoundService.play(KomSfx.train));
      },
    );
  }

  Future<bool> trainUnitsInstant({
    required UnitType unitType,
    required int tier,
    required int quantity,
    int? maxBullionCost,
  }) async {
    return _runMutation(
      successMessage:
          'تم التجنيد الفوري لـ $quantity من ${unitType.label(isArabic: true)} T$tier بنجاح!',
      action: (CombatRepository repo) async {
        if (repo is InstantTrainingCombatRepository) {
          await (repo as InstantTrainingCombatRepository).trainUnitsInstant(
            unitType: unitType,
            tier: tier,
            quantity: quantity,
            idempotencyKey: UuidGenerator.v4(),
            maxBullionCost: maxBullionCost,
          );
          return;
        }
        final String key = UuidGenerator.v4();
        await repo.trainUnits(
          unitType: unitType,
          tier: tier,
          quantity: quantity,
          idempotencyKey: key,
        );
        await repo.speedupUnitTraining(
          unitType: unitType,
          tier: tier,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> healWoundedUnits({
    required UnitType unitType,
    required int tier,
    required int quantity,
  }) async {
    return _runMutation(
      successMessage: 'بدأ علاج $quantity من الجرحى في مركز الطوارئ.',
      action: (CombatRepository repo) async {
        await repo.startHealUnits(
          unitType: unitType,
          tier: tier,
          quantity: quantity,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> promoteUnits({
    required UnitType unitType,
    required int fromTier,
    required int toTier,
    required int quantity,
  }) async {
    return _runMutation(
      successMessage:
          'بدأت ترقية $quantity من ${unitType.label(isArabic: true)} (T$fromTier -> T$toTier).',
      action: (CombatRepository repo) async {
        if (repo is Phase1CombatRepository) {
          await (repo as Phase1CombatRepository).promoteUnits(
            unitType: unitType,
            fromTier: fromTier,
            toTier: toTier,
            quantity: quantity,
            idempotencyKey: UuidGenerator.v4(),
          );
          return;
        }
        throw const CombatActionException(
          message: 'يرجى تحديث الخادم لتفعيل ترقية الجنود.',
        );
      },
    );
  }

  Future<bool> activateCityBuff(String buffKey) async {
    return _runMutation(
      successMessage: 'تم تفعيل معزّز المدينة بنجاح.',
      action: (CombatRepository repo) async {
        if (repo is Phase1CombatRepository) {
          await (repo as Phase1CombatRepository).activateCityBuff(
            buffKey: buffKey,
            idempotencyKey: UuidGenerator.v4(),
          );
          return;
        }
        throw const CombatActionException(
          message: 'يرجى تحديث الخادم لتفعيل معزّزات المدينة.',
        );
      },
    );
  }

  Future<bool> speedupUnitTraining({
    required UnitType unitType,
    required int tier,
  }) async {
    return _runMutation(
      successMessage: 'تم إنهاء تدريب ${unitType.label(isArabic: true)} T$tier فورا.',
      action: (CombatRepository repo) async {
        await repo.speedupUnitTraining(
          unitType: unitType,
          tier: tier,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> speedupUnitHealing({
    required UnitType unitType,
    required int tier,
  }) async {
    return _runMutation(
      successMessage: 'تم إنهاء علاج ${unitType.label(isArabic: true)} T$tier فورا.',
      action: (CombatRepository repo) async {
        await repo.speedupUnitHealing(
          unitType: unitType,
          tier: tier,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> upgradeDefenseStructure(DefenseStructureType structure) async {
    return _runMutation(
      successMessage: 'تمت ترقية ${structure.label(isArabic: true)} بنجاح.',
      action: (CombatRepository repo) async {
        await repo.upgradeDefenseStructure(
          structure: structure,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> buildTraps({
    required TrapType trapType,
    required int quantity,
  }) async {
    return _runMutation(
      successMessage:
          'تم نشر $quantity من ${trapType.label(isArabic: true)} على السور.',
      action: (CombatRepository repo) async {
        await repo.buildTraps(
          trapType: trapType,
          quantity: quantity,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> vaultTransfer({
    required bool isDeposit,
    required int amount,
  }) async {
    return _runMutation(
      successMessage: isDeposit
          ? 'تم إيداع الكاش في الخزنة المحمية.'
          : 'تم سحب الكاش من الخزنة إلى الرصيد.',
      action: (CombatRepository repo) async {
        await repo.vaultTransferCash(
          isDeposit: isDeposit,
          amount: amount,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> updateHideoutShelter({
    required UnitType unitType,
    required int tier,
    required int shelteredCount,
  }) async {
    return _runMutation(
      successMessage: 'تم تحديث حماية القوات داخل المخبأ.',
      action: (CombatRepository repo) async {
        await repo.updateHideoutShelter(
          unitType: unitType,
          tier: tier,
          shelteredCount: shelteredCount,
        );
      },
    );
  }

  Future<bool> activatePeaceShield(int durationHours) async {
    return _runMutation(
      successMessage: 'تم تفعيل درع الحماية لمدة $durationHours ساعة.',
      action: (CombatRepository repo) async {
        await repo.activatePeaceShield(
          durationHours: durationHours,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> dispatchMarch({
    required MarchType marchType,
    required int targetX,
    required int targetY,
    required List<UnitOrderEntry> units,
    List<String> heroKeys = const <String>[],
  }) async {
    return _runMutation(
      successMessage:
          'تم إرسال الحملة (${marchType.label(isArabic: true)}) نحو ($targetX, $targetY).',
      action: (CombatRepository repo) async {
        await repo.dispatchMarch(
          marchType: marchType,
          targetX: targetX,
          targetY: targetY,
          units: units,
          idempotencyKey: UuidGenerator.v4(),
          heroKeys: heroKeys,
        );
      },
    );
  }

  Future<bool> launchRally({
    required int targetX,
    required int targetY,
    required int prepMinutes,
    required List<UnitOrderEntry> units,
  }) async {
    return _runMutation(
      successMessage: 'تم إطلاق حشد نحو ($targetX, $targetY).',
      action: (CombatRepository repo) async {
        await repo.launchRally(
          targetX: targetX,
          targetY: targetY,
          prepMinutes: prepMinutes,
          units: units,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> joinRally({
    required String rallyId,
    required List<UnitOrderEntry> units,
  }) async {
    return _runMutation(
      successMessage: 'تم الانضمام إلى الحشد بنجاح.',
      action: (CombatRepository repo) async {
        await repo.joinRally(
          rallyId: rallyId,
          units: units,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> recallMarch(String marchId) async {
    return _runMutation(
      successMessage: 'تم سحب المسيرة وإعادتها إلى مقرك.',
      action: (CombatRepository repo) async {
        await repo.recallMarch(
          marchId: marchId,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> speedupMarch({
    required String marchId,
    required String itemKey,
    bool buyWithBullion = false,
  }) async {
    final String pctLabel = itemKey == 'march_speedup_50' ? '50%' : '25%';
    return _runMutation(
      successMessage: 'تم تسريع المسيرة بنسبة $pctLabel بنجاح.',
      action: (CombatRepository repo) async {
        if (repo is! MarchSpeedupCombatRepository) {
          throw const CombatActionException(
            message: 'ميزة تسريع المسيرة غير مفعّلة في هذا الوضع.',
          );
        }
        final MarchSpeedupCombatRepository speedRepo =
            repo as MarchSpeedupCombatRepository;
        await speedRepo.speedupMarch(
          marchId: marchId,
          itemKey: itemKey,
          buyWithBullion: buyWithBullion,
          idempotencyKey: UuidGenerator.v4(),
        );
      },
    );
  }

  Future<bool> resolveDueMarchesNow() async {
    return _runMutation(
      successMessage: 'تمت مزامنة نتائج العمليات والتقارير.',
      action: (CombatRepository repo) => repo.resolveDueMarches(),
    );
  }

  Future<void> resolveDueMarchesSilently() async {
    if (_isResolvingTimers) {
      return;
    }
    final CombatRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }
    _isResolvingTimers = true;
    try {
      await repo.resolveDueMarches();
      final CombatSnapshot refreshed = await repo.fetchCombatOverview(
        userId: userId,
        fallbackProfile: state.profile ?? _fallbackProfile,
      );
      if (mounted) {
        _applySnapshot(refreshed);
      }
    } on Object {
      // Non-fatal silent refresh.
    } finally {
      _isResolvingTimers = false;
    }
  }

  Future<void> markReportRead(String reportId) async {
    final CombatRepository? repo = _repository;
    if (repo == null) {
      return;
    }
    try {
      await repo.markReportRead(reportId);
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        reports: state.reports
            .map(
              (BattleReport r) =>
                  r.id == reportId ? r.copyWith(isRead: true) : r,
            )
            .toList(),
      );
    } on Object {
      // Non-critical read receipt update.
    }
  }

  Future<bool?> toggleReportFavorite(String reportId) async {
    final CombatRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return null;
    }
    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    try {
      final bool isFav = await repo.toggleReportFavorite(reportId);
      if (!mounted) return isFav;
      state = state.copyWith(
        isMutating: false,
        reports: state.reports
            .map(
              (BattleReport r) =>
                  r.id == reportId ? r.copyWith(isFavorite: isFav) : r,
            )
            .toList(),
        feedbackMessage: isFav
            ? 'تمت إضافة التقرير إلى المفضلة.'
            : 'تمت إزالة التقرير من المفضلة.',
      );
      return isFav;
    } on CombatActionException catch (error) {
      if (!mounted) return null;
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return null;
    } on Object catch (error) {
      if (!mounted) return null;
      state = state.copyWith(
        isMutating: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return null;
    }
  }

  Future<bool> deleteReport(String reportId) async {
    final CombatRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    try {
      await repo.deleteReport(reportId);
      if (!mounted) return true;
      state = state.copyWith(
        isMutating: false,
        reports: state.reports
            .where((BattleReport r) => r.id != reportId)
            .toList(),
        feedbackMessage: 'تم حذف التقرير من السجل.',
      );
      return true;
    } on CombatActionException catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<int?> deleteReportsBulk({
    required String filter,
    bool includeFavorites = false,
  }) async {
    final CombatRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return null;
    }
    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    try {
      final int deletedCount = await repo.deleteReportsBulk(
        filter: filter,
        includeFavorites: includeFavorites,
      );
      if (!mounted) {
        return deletedCount;
      }
      final List<BattleReport> remaining = state.reports.where((BattleReport r) {
        final bool matchesTab = switch (filter) {
          'battles' => r.isBattleReport,
          'recon' => r.reportType == 'spy' || r.reportType == 'gather',
          'favorites' => r.isFavorite,
          _ => true,
        };
        if (!matchesTab) {
          return true;
        }
        if (filter != 'favorites' && !includeFavorites && r.isFavorite) {
          return true;
        }
        return false;
      }).toList();

      state = state.copyWith(
        isMutating: false,
        reports: remaining,
        feedbackMessage: deletedCount > 0
            ? (filter == 'favorites'
                ? 'تم حذف $deletedCount من التقارير المفضلة.'
                : 'تم حذف $deletedCount من التقارير بنجاح.')
            : 'لا توجد تقارير قابلة للحذف في هذا التصنيف.',
      );
      return deletedCount;
    } on CombatActionException catch (error) {
      if (!mounted) return null;
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return null;
    } on Object catch (error) {
      if (!mounted) return null;
      state = state.copyWith(
        isMutating: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return null;
    }
  }

  Future<bool> shareReportToChat({
    required String reportId,
    required String channel,
  }) async {
    final CombatRepository? repo = _repository;
    if (repo == null || state.isMutating) {
      return false;
    }
    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    try {
      await repo.shareReportToChat(
        reportId: reportId,
        channel: channel,
        idempotencyKey: UuidGenerator.v4(),
      );
      if (!mounted) return true;
      state = state.copyWith(
        isMutating: false,
        feedbackMessage: channel == 'alliance'
            ? 'تمت مشاركة التقرير في دردشة التحالف.'
            : 'تمت مشاركة التقرير في الدردشة العامة.',
      );
      return true;
    } on CombatActionException catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        isMutating: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  Future<bool> _runMutation({
    required String successMessage,
    required Future<void> Function(CombatRepository repo) action,
  }) async {
    final CombatRepository? repo = _repository;
    final String? userId = _activeUserId ?? state.profile?.id;
    if (repo == null || userId == null || userId.isEmpty || state.isMutating) {
      return false;
    }

    state = state.copyWith(
      isMutating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await action(repo);
      final CombatSnapshot snapshot = await repo.fetchCombatOverview(
        userId: userId,
        fallbackProfile: state.profile ?? _fallbackProfile,
      );
      if (!mounted) {
        return false;
      }
      _applySnapshot(
        snapshot,
        isMutating: false,
        feedbackMessage: successMessage,
      );
      return true;
    } on CombatActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutating: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void _applySnapshot(
    CombatSnapshot snapshot, {
    bool? isLoading,
    bool? isMutating,
    String? feedbackMessage,
  }) {
    state = state.copyWith(
      isLoading: isLoading ?? state.isLoading,
      isMutating: isMutating ?? state.isMutating,
      isOffline: false,
      currentUserId: snapshot.ownerUserId ?? _activeUserId ?? state.currentUserId,
      profile: snapshot.profile,
      defense: snapshot.defense,
      units: snapshot.units,
      marches: snapshot.marches,
      rallies: snapshot.rallies,
      reports: snapshot.reports,
      maxMarches: snapshot.maxMarches,
      feedbackMessage: feedbackMessage,
      clearFeedbackMessage: feedbackMessage == null,
      clearErrorMessage: true,
    );
    _onProfileUpdated?.call(snapshot.profile);
    final String uid =
        snapshot.ownerUserId ?? _activeUserId ?? state.currentUserId ?? '';
    final DateTime nowUtc = _serverTimeSync.nowUtc;
    for (final PlayerUnitStack u in snapshot.units) {
      LocalNotificationService.scheduleTrainingComplete(
        unitKey: '${u.unitType.key}_${u.tier}',
        unitNameAr: u.unitType.label(isArabic: true),
        endsAtUtc: u.trainingCount > 0 ? u.trainingEndsAtUtc : null,
        nowUtc: nowUtc,
      );
    }
    for (final WorldMarch m in snapshot.marches) {
      if (uid.isNotEmpty &&
          m.ownerUserId == uid &&
          m.marchType == MarchType.gather) {
        final String label =
            m.targetLabel.isEmpty ? 'حقل الموارد' : m.targetLabel;
        if (m.status == 'gathering' && m.gatheringEndsAtUtc != null) {
          LocalNotificationService.scheduleGatheringComplete(
            marchId: m.id,
            targetLabel: label,
            endsAtUtc: m.gatheringEndsAtUtc,
            nowUtc: nowUtc,
          );
        } else if (m.status == 'marching') {
          // Schedule immediately at dispatch time so closing the app before
          // arrival still delivers a reliable gathering-complete notification.
          final DateTime estimatedEndsAt;
          if (m.gatheringEndsAtUtc != null) {
            estimatedEndsAt = m.gatheringEndsAtUtc!;
          } else if (m.gatherRatePerSec > 0 && m.targetResourceCap > 0) {
            final int gatherSecs =
                (m.targetResourceCap / m.gatherRatePerSec).ceil().clamp(60, 86400);
            estimatedEndsAt = m.arrivesAtUtc.add(Duration(seconds: gatherSecs));
          } else {
            estimatedEndsAt = m.arrivesAtUtc.add(const Duration(minutes: 30));
          }
          LocalNotificationService.scheduleGatheringComplete(
            marchId: m.id,
            targetLabel: label,
            endsAtUtc: estimatedEndsAt,
            nowUtc: nowUtc,
          );
        } else if (m.status == 'returning' || m.status == 'completed') {
          LocalNotificationService.cancelGatheringComplete(m.id);
        }
      } else if (uid.isNotEmpty &&
          m.ownerUserId != uid &&
          m.status == 'marching' &&
          (m.marchType == MarchType.attack || m.marchType == MarchType.rally)) {
        final MapCoord? myCoord = _myHqCoordGetter?.call();
        if (myCoord != null && m.target == myCoord) {
          LocalNotificationService.alertIncomingAttack(
            marchId: m.id,
            attackerName: m.ownerName,
          );
        }
      }
    }
  }

  void _attachRealtime(CombatRepository repo, String userId) {
    _detachRealtime();
    _realtimeSub = repo.watchCombatChanges(userId).listen(
      (void _) {
        unawaited(refreshCombat());
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<void>? sub = _realtimeSub;
    _realtimeSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final CombatRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  @override
  void dispose() {
    _detachRealtime();
    super.dispose();
  }
}

final StateNotifierProvider<CombatController, CombatState>
    combatControllerProvider =
    StateNotifierProvider<CombatController, CombatState>(
  (Ref ref) {
    return CombatController(
      repository: ref.watch(combatRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
      onProfileUpdated: (PlayerProfile profile) {
        ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
      },
      myHqCoordGetter: () => ref.read(worldMapControllerProvider).myHqCoord,
    );
  },
);

final Provider<List<WorldMarch>> activeWorldMarchesProvider =
    Provider<List<WorldMarch>>(
  (Ref ref) => ref.watch(combatControllerProvider).activeMarches,
);

final Provider<List<WorldMarch>> continentActiveMarchesProvider =
    Provider<List<WorldMarch>>(
  (Ref ref) => ref.watch(combatControllerProvider).worldActiveMarches,
);

final Provider<int> unreadBattleReportsCountProvider = Provider<int>(
  (Ref ref) => ref.watch(combatControllerProvider).unreadReportsCount,
);
