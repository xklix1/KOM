import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/building_specialty_repository.dart';
import 'package:kom/features/hq/domain/building_specialty.dart';

class BuildingSpecialtyState {
  const BuildingSpecialtyState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.userId = '',
    this.specialty,
    this.research = const <PlayerResearchTrack>[],
    this.cairoDate = '',
    this.statusMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String userId;
  final PlayerBuildingSpecialties? specialty;
  final List<PlayerResearchTrack> research;
  final String cairoDate;
  final String? statusMessage;
  final String? errorMessage;

  PlayerResearchTrack trackByKey(String key) {
    for (final PlayerResearchTrack t in research) {
      if (t.trackKey == key) {
        return t;
      }
    }
    return PlayerResearchTrack(trackKey: key, level: 0);
  }

  BuildingSpecialtyState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? userId,
    PlayerBuildingSpecialties? specialty,
    List<PlayerResearchTrack>? research,
    String? cairoDate,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BuildingSpecialtyState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      userId: userId ?? this.userId,
      specialty: specialty ?? this.specialty,
      research: research ?? this.research,
      cairoDate: cairoDate ?? this.cairoDate,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class BuildingSpecialtyController extends Notifier<BuildingSpecialtyState> {
  @override
  BuildingSpecialtyState build() => const BuildingSpecialtyState();

  BuildingSpecialtyRepository get _repo =>
      ref.read(buildingSpecialtyRepositoryProvider);

  void clearMessages() {
    state = state.copyWith(clearStatus: true, clearError: true);
  }

  Future<void> syncIfNeeded({String? userId}) async {
    final String uid = (userId != null && userId.isNotEmpty)
        ? userId
        : (state.userId.isNotEmpty
            ? state.userId
            : (ref.read(hqControllerProvider).profile?.id ??
                ref.read(bootControllerProvider).playerProfile?.id ??
                ''));
    if (uid.isEmpty || state.isLoading) {
      return;
    }
    state = state.copyWith(
      isLoading: true,
      userId: uid,
      clearError: true,
    );
    try {
      final BuildingSpecialtySnapshot snap = await _repo.syncSpecialties(
        userId: uid,
        fallbackProfile: ref.read(hqControllerProvider).profile,
      );
      _applySnapshot(snap);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        specialty: state.specialty ?? PlayerBuildingSpecialties.empty(uid),
        errorMessage: _friendlyError(e),
      );
    }
  }

  Future<bool> claimHqDailyTax() => _mutate(
        () => _repo.claimHqDailyTax(idempotencyKey: UuidGenerator.v4()),
        'تم تحصيل الضريبة الإمبراطورية اليومية!',
      );

  Future<bool> activateHqDecree(String decreeKey) => _mutate(
        () => _repo.activateHqDecree(
          decreeKey: decreeKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم إصدار المرسوم الإمبراطوري بنجاح!',
      );

  Future<bool> startResearch(String trackKey) => _mutate(
        () => _repo.startResearch(
          trackKey: trackKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'بدأ البحث التقني بنجاح!',
      );

  Future<bool> speedupResearch(String trackKey) => _mutate(
        () => _repo.speedupResearch(
          trackKey: trackKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم إنهاء البحث فورياً بالسبيكة!',
      );

  Future<bool> manageVault({
    required String action,
    required int amount,
  }) =>
      _mutate(
        () => _repo.manageStorageVault(
          action: action,
          amount: amount,
          idempotencyKey: UuidGenerator.v4(),
        ),
        action == 'deposit'
            ? 'تم إيداع النقد في الخزنة المحصّنة!'
            : 'تم سحب النقد من الخزنة إلى الخزينة!',
      );

  Future<bool> startBankDeposit({
    required int termHours,
    required int amount,
  }) =>
      _mutate(
        () => _repo.startBankDeposit(
          termHours: termHours,
          amount: amount,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم ربط الوديعة الاستثمارية بنجاح!',
      );

  Future<bool> claimBankDeposit() => _mutate(
        () => _repo.claimBankDeposit(idempotencyKey: UuidGenerator.v4()),
        'تم تحصيل أصل الوديعة والعائد الاستثماري!',
      );

  Future<bool> triggerSurge(String buildingKey) => _mutate(
        () => _repo.triggerBuildingSurge(
          buildingKey: buildingKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم تفعيل حملة الذروة والتعزيز بنجاح!',
      );

  Future<bool> startContract({
    required String buildingKey,
    required String contractKey,
  }) =>
      _mutate(
        () => _repo.startSpecialtyContract(
          buildingKey: buildingKey,
          contractKey: contractKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'بدأ تنفيذ العقد المخصص بنجاح!',
      );

  Future<bool> claimContract(String buildingKey) => _mutate(
        () => _repo.claimSpecialtyContract(
          buildingKey: buildingKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم استلام عوائد العقد المخصص بنجاح!',
      );

  Future<bool> _mutate(
    Future<BuildingSpecialtySnapshot> Function() fn,
    String successMessage,
  ) async {
    if (state.isSubmitting) {
      return false;
    }
    state = state.copyWith(isSubmitting: true, clearError: true, clearStatus: true);
    try {
      final BuildingSpecialtySnapshot snap = await fn();
      _applySnapshot(snap, statusMessage: successMessage);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _friendlyError(e),
      );
      return false;
    }
  }

  void _applySnapshot(
    BuildingSpecialtySnapshot snap, {
    String? statusMessage,
  }) {
    ref.read(serverTimeProvider.notifier).syncWithServerUtc(snap.serverNowUtc);
    final PlayerProfile? profile = snap.profile;
    if (profile != null) {
      ref.read(hqControllerProvider.notifier).applyServerProfile(profile);
    }
    state = state.copyWith(
      isLoading: false,
      isSubmitting: false,
      specialty: snap.specialty,
      research: snap.research,
      cairoDate: snap.cairoDate,
      statusMessage: statusMessage,
      clearStatus: statusMessage == null,
      clearError: true,
    );
  }

  String _friendlyError(Object err) {
    final String raw = err.toString();
    if (raw.contains('INSUFFICIENT_CASH')) {
      return 'الرصيد النقدي غير كافٍ لإتمام هذه العملية';
    }
    if (raw.contains('INSUFFICIENT_BULLION')) {
      return 'السبائك الذهبية غير كافية';
    }
    if (raw.contains('DAILY_TAX_ALREADY_CLAIMED')) {
      return 'تم تحصيل الضريبة اليومية بالفعل اليوم';
    }
    if (raw.contains('RESEARCH_QUEUE_BUSY')) {
      return 'يوجد مشروع بحثي نشط حالياً! انتظر انتهاءه أو سرّعه بالسبيكة';
    }
    if (raw.contains('VAULT_FULL')) {
      return 'سعة الخزنة المحصّنة ممتلئة! قم بترقية المخزن الرئيسي';
    }
    if (raw.contains('INSUFFICIENT_VAULT_CASH')) {
      return 'المبلغ المطلوب أكبر من الرصيد المودع في الخزنة';
    }
    if (raw.contains('DEPOSIT_ALREADY_ACTIVE')) {
      return 'يوجد وديعة نشطة حالياً! حصّلها أولاً';
    }
    if (raw.contains('CONTRACT_ALREADY_ACTIVE')) {
      return 'يوجد عقد قيد التنفيذ بالفعل لهذا المبنى';
    }
    if (raw.contains('PostgrestException') || raw.contains('Could not find the function')) {
      return 'الخدمة غير محدثة في قاعدة البيانات — يرجى تطبيق أحدث ملف ترقية في Supabase ثم إعادة المحاولة';
    }
    return raw.replaceFirst('Exception: ', '');
  }
}

final NotifierProvider<BuildingSpecialtyController, BuildingSpecialtyState>
    buildingSpecialtyControllerProvider =
    NotifierProvider<BuildingSpecialtyController, BuildingSpecialtyState>(
  BuildingSpecialtyController.new,
);
