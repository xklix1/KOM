import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/space/data/space_repository.dart';
import 'package:kom/features/space/domain/space_models.dart';

class SpaceState {
  const SpaceState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.userId = '',
    this.station,
    this.fleet = const <PlayerSpacecraft>[],
    this.inventory = const <String, int>{},
    this.exchangeQuotes = const <SpaceExchangeQuote>[],
    this.profile,
    this.statusMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isSubmitting;
  final String userId;
  final PlayerSpaceStation? station;
  final List<PlayerSpacecraft> fleet;
  final Map<String, int> inventory;
  final List<SpaceExchangeQuote> exchangeQuotes;
  final PlayerProfile? profile;
  final String? statusMessage;
  final String? errorMessage;

  SpaceState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? userId,
    PlayerSpaceStation? station,
    List<PlayerSpacecraft>? fleet,
    Map<String, int>? inventory,
    List<SpaceExchangeQuote>? exchangeQuotes,
    PlayerProfile? profile,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SpaceState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      userId: userId ?? this.userId,
      station: station ?? this.station,
      fleet: fleet ?? this.fleet,
      inventory: inventory ?? this.inventory,
      exchangeQuotes: exchangeQuotes ?? this.exchangeQuotes,
      profile: profile ?? this.profile,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SpaceController extends Notifier<SpaceState> {
  @override
  SpaceState build() => const SpaceState();

  SpaceRepository get _repo => ref.read(spaceRepositoryProvider);

  void clearMessages() {
    state = state.copyWith(clearStatus: true, clearError: true);
  }

  Future<void> initializeSpace({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    if (userId.isEmpty) {
      return;
    }
    state = state.copyWith(
      isLoading: true,
      userId: userId,
      profile: fallbackProfile ?? state.profile,
      clearError: true,
    );
    try {
      final SpaceHubSnapshot snap = await _repo.syncSpaceHub(
        userId: userId,
        fallbackProfile: fallbackProfile,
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
      final SpaceHubSnapshot snap = await _repo.syncSpaceHub(
        userId: uid,
        fallbackProfile: state.profile,
      );
      String? msg;
      if (snap.autopilotClaimedMissions > 0) {
        msg = snap.autopilotDarkMatter > 0
            ? 'الطيار الآلي تفريغ ${snap.autopilotClaimedMissions} بعثات + ${snap.autopilotDarkMatter} مادة مظلمة'
            : 'الطيار الآلي أنجز ${snap.autopilotClaimedMissions} بعثات';
      }
      _applySnapshot(snap, statusMessage: msg);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _friendlyError(e),
      );
    }
  }

  Future<bool> activateLicense(String stationName) async {
    final String uid = state.userId.isNotEmpty
        ? state.userId
        : (ref.read(hqControllerProvider).profile?.id ??
            ref.read(bootControllerProvider).playerProfile?.id ??
            '');
    if (uid.isEmpty || state.isSubmitting) {
      return false;
    }
    return _runMutation(
      action: () => _repo.activateSpaceHub(
        userId: uid,
        stationName: stationName,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم تفعيل رخصة الفضاء ومنحك مركبة أوريون-1 مجاناً!',
    );
  }

  Future<bool> upgradeFacility(String facilityKey) async {
    return _runMutation(
      action: () => _repo.upgradeFacility(
        facilityKey: facilityKey,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تمت ترقية المرفق الفضائي بنجاح',
    );
  }

  Future<bool> buySpacecraft(String craftKey) async {
    return _runMutation(
      action: () => _repo.buySpacecraft(
        craftKey: craftKey,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم شراء المركبة الفضائية وضمها للأسطول!',
    );
  }

  Future<bool> launchMission({
    required String craftId,
    required String planetKey,
  }) async {
    return _runMutation(
      action: () => _repo.launchMission(
        craftId: craftId,
        planetKey: planetKey,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم إطلاق البعثة الفضائية!',
    );
  }

  Future<bool> speedupMission(String craftId) async {
    return _runMutation(
      action: () => _repo.speedupMission(
        craftId: craftId,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم إنهاء البعثة فورياً بالسبيكة!',
    );
  }

  Future<bool> claimMission(String craftId) async {
    return _runMutation(
      action: () => _repo.claimMission(
        craftId: craftId,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم تفريغ الشحنة الفضائية بنجاح!',
    );
  }

  Future<bool> sellResource({
    required String resourceKey,
    required int quantity,
  }) async {
    return _runMutation(
      action: () => _repo.sellResource(
        resourceKey: resourceKey,
        quantity: quantity,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم بيع المعادن الكونية في البورصة!',
    );
  }

  Future<bool> hireManager(String managerKey) async {
    return _runMutation(
      action: () => _repo.hireManager(
        managerKey: managerKey,
        idempotencyKey: UuidGenerator.v4(),
      ),
      successMessage: 'تم تعيين القائد الفضائي بنجاح!',
    );
  }

  Future<bool> _runMutation({
    required Future<SpaceHubSnapshot> Function() action,
    required String successMessage,
  }) async {
    if (state.isSubmitting) {
      return false;
    }
    state = state.copyWith(isSubmitting: true, clearError: true, clearStatus: true);
    try {
      final SpaceHubSnapshot snap = await action();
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
    SpaceHubSnapshot snap, {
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
      station: snap.station,
      fleet: snap.fleet,
      inventory: snap.inventory,
      exchangeQuotes: snap.exchangeQuotes,
      profile: mergedProfile,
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
    if (raw.contains('ORE_WAREHOUSE_FULL')) {
      return 'مستودع الخامات الفضائية ممتلئ! بع بعض المعادن أو قم بترقية المستودع';
    }
    if (raw.contains('SPACE_HANGAR_FULL')) {
      return 'حظيرة المركبات ممتلئة! قم بترقية منصات الإطلاق لزيادة السعة';
    }
    if (raw.contains('NO_FREE_LAUNCH_PAD')) {
      return 'كل منصات الإطلاق مشغولة حالياً! قم بترقية المنصات أو انتظر عودة مركبة';
    }
    if (raw.contains('CRAFT_TIER_TOO_LOW')) {
      return 'فئة المركبة أقل من الحد الأدنى المطلوب لهذا الكوكب';
    }
    if (raw.contains('FACILITY_MAX_LEVEL')) {
      return 'هذا المرفق وصل إلى أقصى مستوى متاح';
    }
    if (raw.contains('INSUFFICIENT_ORE')) {
      return 'الكمية المتاحة في المستودع لا تكفي للبيع';
    }
    if (raw.contains('PostgrestException') || raw.contains('Could not find the function')) {
      return 'الخدمة غير محدثة في قاعدة البيانات — يرجى تطبيق أحدث ملف ترقية في Supabase ثم إعادة المحاولة';
    }
    return raw.replaceFirst('Exception: ', '');
  }
}

final NotifierProvider<SpaceController, SpaceState> spaceControllerProvider =
    NotifierProvider<SpaceController, SpaceState>(SpaceController.new);
