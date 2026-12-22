import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/notifications/local_notification_service.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/research/data/science_repository.dart';
import 'package:kom/features/research/domain/science_models.dart';

class ScienceState {
  const ScienceState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.userId = '',
    this.researchCenterLevel = 1,
    this.progressByKey = const <String, PlayerScienceProgress>{},
    this.bonuses = const ScienceBonusesSummary(),
    this.serverNextDurations = const <String, int>{},
    this.profile,
    this.statusMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String userId;
  final int researchCenterLevel;
  final Map<String, PlayerScienceProgress> progressByKey;
  final ScienceBonusesSummary bonuses;
  final Map<String, int> serverNextDurations;
  final PlayerProfile? profile;
  final String? statusMessage;
  final String? errorMessage;

  PlayerScienceProgress? activeResearchAt(DateTime nowUtc) {
    for (final PlayerScienceProgress p in progressByKey.values) {
      if (p.hasPendingTimer) {
        return p;
      }
    }
    return null;
  }

  int levelOf(String techKey) => progressByKey[techKey]?.level ?? 0;

  ScienceState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? userId,
    int? researchCenterLevel,
    Map<String, PlayerScienceProgress>? progressByKey,
    ScienceBonusesSummary? bonuses,
    Map<String, int>? serverNextDurations,
    PlayerProfile? profile,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ScienceState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      userId: userId ?? this.userId,
      researchCenterLevel: researchCenterLevel ?? this.researchCenterLevel,
      progressByKey: progressByKey ?? this.progressByKey,
      bonuses: bonuses ?? this.bonuses,
      serverNextDurations: serverNextDurations ?? this.serverNextDurations,
      profile: profile ?? this.profile,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ScienceController extends Notifier<ScienceState> {
  @override
  ScienceState build() => const ScienceState();

  ScienceRepository get _repo => ref.read(scienceRepositoryProvider);

  void clearMessages() {
    state = state.copyWith(clearStatus: true, clearError: true);
  }

  Future<void> initializeScience({
    required String userId,
    PlayerProfile? fallbackProfile,
    int fallbackCenterLevel = 1,
  }) async {
    if (userId.isEmpty) {
      return;
    }
    state = state.copyWith(
      isLoading: true,
      userId: userId,
      researchCenterLevel: fallbackCenterLevel,
      profile: fallbackProfile ?? state.profile,
      clearError: true,
    );
    try {
      final ScienceHubSnapshot snap = await _repo.syncScienceHub(
        userId: userId,
        fallbackProfile: fallbackProfile,
        fallbackCenterLevel: fallbackCenterLevel,
      );
      _applySnapshot(snap, fallbackProfile: fallbackProfile);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyError(e),
      );
    }
  }

  Future<void> syncNow() async {
    final String uid = state.userId.isNotEmpty
        ? state.userId
        : (ref.read(hqControllerProvider).profile?.id ??
            ref.read(bootControllerProvider).playerProfile?.id ??
            '');
    if (uid.isEmpty || state.isSubmitting) {
      return;
    }
    state = state.copyWith(isSubmitting: true, clearError: true, clearStatus: true);
    try {
      final ScienceHubSnapshot snap = await _repo.syncScienceHub(
        userId: uid,
        fallbackProfile: state.profile,
        fallbackCenterLevel: state.researchCenterLevel,
      );
      _applySnapshot(snap);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _friendlyError(e),
      );
    }
  }

  Future<bool> startResearch(String techKey) => _mutate(
        () => _repo.startResearch(
          techKey: techKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم بدء البحث العلمي في المختبر!',
      );

  Future<bool> speedupResearch(String techKey) => _mutate(
        () => _repo.speedupResearch(
          techKey: techKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم إكمال البحث العلمي فورياً بالسبيكة!',
      );

  Future<bool> cancelResearch(String techKey) => _mutate(
        () => _repo.cancelResearch(
          techKey: techKey,
          idempotencyKey: UuidGenerator.v4(),
        ),
        'تم إلغاء البحث واسترداد 50% من الموارد!',
      );

  Future<bool> _mutate(
    Future<ScienceHubSnapshot> Function() fn,
    String successMessage,
  ) async {
    if (state.isSubmitting) {
      return false;
    }
    state = state.copyWith(isSubmitting: true, clearError: true, clearStatus: true);
    try {
      final ScienceHubSnapshot snap = await fn();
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
    ScienceHubSnapshot snap, {
    PlayerProfile? fallbackProfile,
    String? statusMessage,
  }) {
    ref.read(serverTimeProvider.notifier).syncWithServerUtc(snap.serverNowUtc);
    final PlayerProfile? mergedProfile =
        snap.profile ?? state.profile ?? fallbackProfile;
    if (mergedProfile != null) {
      ref.read(hqControllerProvider.notifier).applyServerProfile(mergedProfile);
    }
    state = state.copyWith(
      isLoading: false,
      isSubmitting: false,
      researchCenterLevel: snap.researchCenterLevel,
      progressByKey: snap.progressByKey,
      bonuses: snap.bonuses,
      serverNextDurations: snap.serverNextDurations.isNotEmpty
          ? snap.serverNextDurations
          : state.serverNextDurations,
      profile: mergedProfile,
      statusMessage: statusMessage,
      clearStatus: statusMessage == null,
      clearError: true,
    );
    for (final PlayerScienceProgress p in snap.progressByKey.values) {
      if (p.upgradingEndsAt != null &&
          p.upgradingEndsAt!.isAfter(snap.serverNowUtc)) {
        final ScienceTechNode? node = ScienceCatalog.byKey(p.techKey);
        LocalNotificationService.scheduleResearchComplete(
          techKey: p.techKey,
          techNameAr: node?.nameAr ?? p.techKey,
          endsAtUtc: p.upgradingEndsAt,
          nowUtc: snap.serverNowUtc,
        );
      }
    }
  }

  String _friendlyError(Object err) {
    final String raw = err.toString();
    if (raw.contains('INSUFFICIENT_CASH')) {
      return 'الرصيد النقدي غير كافٍ لبدء هذا البحث';
    }
    if (raw.contains('INSUFFICIENT_RESOURCES')) {
      return 'الموارد المتاحة (غذاء / حديد / بترول) غير كافية لبدء هذا البحث';
    }
    if (raw.contains('INSUFFICIENT_BULLION')) {
      return 'السبائك الذهبية غير كافية للإنهاء الفوري';
    }
    if (raw.contains('SCIENCE_QUEUE_BUSY')) {
      return 'يوجد بحث علمي نشط بالفعل! انتظر انتهاءه أو سرّعه بالسبيكة';
    }
    if (raw.contains('PREREQ_NOT_MET')) {
      return 'يجب استيفاء مستوى البحث السابق أولاً';
    }
    if (raw.contains('CENTER_LEVEL_TOO_LOW')) {
      return 'مستوى مبنى مركز الأبحاث غير كافٍ لفتح هذا العلم';
    }
    if (raw.contains('TECH_MAX_LEVEL')) {
      return 'وصل هذا العلم إلى الحد الأقصى (المستوى 10)';
    }
    if (raw.contains('Could not find the function') ||
        raw.contains('PGRST202') ||
        raw.contains('42883') ||
        raw.contains('42P01')) {
      return 'الخدمة غير محدثة في قاعدة البيانات — يرجى تطبيق ملفات ترقية الأبحاث (Step 5.11 ثم Step 6.3 وStep 6.5) في Supabase';
    }
    if (raw.contains('PostgrestException')) {
      final Match? msgMatch =
          RegExp(r'message:\s*([^,\)]+)').firstMatch(raw);
      if (msgMatch != null) {
        return msgMatch.group(1)!.trim();
      }
    }
    return raw.replaceFirst('Exception: ', '');
  }
}

final NotifierProvider<ScienceController, ScienceState>
    scienceControllerProvider =
    NotifierProvider<ScienceController, ScienceState>(ScienceController.new);

final Provider<ScienceBonusesSummary> activeScienceBonusesProvider =
    Provider<ScienceBonusesSummary>(
  (Ref ref) => ref.watch(scienceControllerProvider).bonuses,
);
