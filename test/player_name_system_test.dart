import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/auth/application/auth_controller.dart';
import 'package:kom/features/auth/data/auth_repository.dart';
import 'package:kom/features/auth/domain/auth_models.dart';
import 'package:kom/features/auth/presentation/auth_screen.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/data/gear_repository.dart';
import 'package:kom/features/gear/data/player_name_repository.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:kom/features/gear/presentation/profile_gear_screen.dart';
import 'package:kom/features/gear/presentation/widgets/profile_customization_sheet.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-name-test';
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
  Future<DateTime> fetchServerNowUtc() async => DateTime.now().toUtc();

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

class _FakePlayerNameRepository implements PlayerNameRepository {
  _FakePlayerNameRepository({
    required this.profile,
    Set<String>? takenNormalizedNames,
  }) : takenNames = takenNormalizedNames ?? <String>{'sultantaken'};

  PlayerProfile profile;
  final Set<String> takenNames;
  String? lastIdempotencyKey;
  int updateCallCount = 0;

  @override
  Future<NameAvailabilityResult> checkAvailability(String rawName) async {
    final String clean = PlayerNameValidator.normalizeWhitespace(rawName);
    final String? err = PlayerNameValidator.validate(clean, isArabic: true);
    if (err != null) {
      return NameAvailabilityResult(
        available: false,
        reason: 'INVALID',
        message: err,
        cleanName: clean,
      );
    }
    final String norm = PlayerNameValidator.normalizedKey(clean);
    if (takenNames.contains(norm) &&
        norm != PlayerNameValidator.normalizedKey(profile.displayName)) {
      return NameAvailabilityResult(
        available: false,
        reason: 'NAME_TAKEN',
        message: 'هذا الاسم مستخدم بالفعل من لاعب آخر.',
        cleanName: clean,
      );
    }
    return NameAvailabilityResult(
      available: true,
      message: 'الاسم متاح ويمكنك استخدامه.',
      cleanName: clean,
    );
  }

  @override
  Future<PlayerNameUpdateResult> updatePlayerName({
    required String newName,
    required String idempotencyKey,
  }) async {
    updateCallCount++;
    lastIdempotencyKey = idempotencyKey;
    final String clean = PlayerNameValidator.normalizeWhitespace(newName);
    final String? err = PlayerNameValidator.validate(clean, isArabic: true);
    if (err != null) {
      throw PlayerNameActionException(message: err, code: 'INVALID');
    }
    final String norm = PlayerNameValidator.normalizedKey(clean);
    if (takenNames.contains(norm)) {
      throw const PlayerNameActionException(
        message: 'هذا الاسم مستخدم بالفعل من لاعب آخر. اختر اسماً مختلفاً.',
        code: 'NAME_TAKEN',
      );
    }

    final bool isFirst = profile.needsInitialNameSelection;
    final int cost = isFirst ? 0 : PlayerNameValidator.renameBullionCost;
    if (profile.bullion < cost) {
      throw const PlayerNameActionException(
        message: 'رصيد السبائك الذهبية غير كافٍ.',
        code: 'INSUFFICIENT_BULLION',
      );
    }

    final DateTime nowUtc = DateTime.now().toUtc();
    profile = profile.copyWith(
      displayName: clean,
      bullion: profile.bullion - cost,
      nameChosenAt: profile.nameChosenAt ?? nowUtc,
      nameChangeCount:
          isFirst ? profile.nameChangeCount : profile.nameChangeCount + 1,
    );

    return PlayerNameUpdateResult(
      displayName: clean,
      bullionSpent: cost,
      isFirstChoice: isFirst,
      nameChangeCount: profile.nameChangeCount,
      profile: profile,
      serverNowUtc: nowUtc,
    );
  }
}

class _FakeGearRepository implements GearRepository {
  _FakeGearRepository(this._nameRepo) {
    items = GearCatalog.slots
        .map(
          (GearSlotDefinition def) => ExecutiveGearItem.fromDefinition(
            userId: _nameRepo.profile.id,
            def: def,
          ),
        )
        .toList();
  }

  final _FakePlayerNameRepository _nameRepo;
  late List<ExecutiveGearItem> items;

  @override
  Future<GearSnapshot> loadAndEnsureInitialGear(String userId) async =>
      GearSnapshot(profile: _nameRepo.profile, items: items);

  @override
  Future<GearSnapshot> refreshGear(String userId) async =>
      GearSnapshot(profile: _nameRepo.profile, items: items);

  @override
  Future<GearSnapshot> toggleGearEquipped({
    required String userId,
    required GearSlot slot,
    required bool isEquipped,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> updateProfileCosmetics({
    required String userId,
    required String avatarId,
    required String titleKey,
    required String frameKey,
  }) async {
    _nameRepo.profile = _nameRepo.profile.copyWith(
      avatarId: avatarId,
      titleKey: titleKey,
      frameKey: frameKey,
    );
    return refreshGear(userId);
  }

  @override
  Future<GearSnapshot> upgradeGear({
    required String userId,
    required GearSlot slot,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> switchLoadout({
    required String userId,
    required GearLoadout loadout,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> socketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required int level,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> unsocketCrystal({
    required String userId,
    required GearSlot slot,
    required CrystalColor color,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Future<GearSnapshot> mergeCrystals({
    required String userId,
    required CrystalColor color,
    required int fromLevel,
    required int mergeCount,
    required String idempotencyKey,
  }) async =>
      refreshGear(userId);

  @override
  Stream<void> watchGearChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeCityHqRepository implements HqRepository {
  _FakeCityHqRepository(this._nameRepo);

  final _FakePlayerNameRepository _nameRepo;

  List<PlayerBuilding> get _buildings => BuildingCatalog.starterBuildings
      .map(
        (BuildingDefinition def) => PlayerBuilding(
          id: 'b-${def.buildingKey}',
          userId: _nameRepo.profile.id,
          buildingKey: def.buildingKey,
          level: 1,
        ),
      )
      .toList();

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async =>
      CitySnapshot(profile: _nameRepo.profile, buildings: _buildings);

  @override
  Future<CitySnapshot> refreshCity(String userId) async =>
      CitySnapshot(profile: _nameRepo.profile, buildings: _buildings);

  @override
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> constructBuilding({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> collectBuildingIncome({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> collectAllBuildingsIncome({
    required String userId,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> hireBuildingWorkers({
    required PlayerBuilding building,
    required int count,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> restockBuildingSupply({
    required PlayerBuilding building,
    required int hours,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockBuildingFranchise({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<UpgradeRpcResult> unlockIndustrialSector({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeIndustrialStage({
    required String userId,
    required String buildingKey,
    required int stageIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimIndustrialExportBatch({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> upgradeMegaHubTrack({
    required String userId,
    required String buildingKey,
    required int trackIndex,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> startMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> claimMegaHubMission({
    required String userId,
    required String buildingKey,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> convertDarkMatter({
    required String userId,
    required int amount,
    required String target,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(userId),
      );

  @override
  Future<UpgradeRpcResult> speedupBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
      );

  @override
  Future<CitySnapshot> syncCompletedUpgrades(String userId) async =>
      refreshCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _StubAuthRepository implements AuthRepository {
  bool signUpCalled = false;

  @override
  AuthSessionInfo? getCurrentSession() => null;

  @override
  Future<AuthActionResult> linkGuestAccount({
    required String email,
    required String password,
  }) async =>
      const AuthActionResult(userId: 'u1');

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<AuthActionResult> signInAsGuest() async =>
      const AuthActionResult(userId: 'u1', isAnonymous: true);

  @override
  Future<AuthActionResult> signInWithEmail({
    required String email,
    required String password,
  }) async =>
      const AuthActionResult(userId: 'u1');

  @override
  Future<void> signOut() async {}

  @override
  Future<AuthActionResult> signUpWithEmail({
    required String email,
    required String password,
    required String companyName,
  }) async {
    signUpCalled = true;
    return const AuthActionResult(userId: 'u1');
  }
}

Widget _buildNameHarness({
  required _FakePlayerNameRepository nameRepo,
  required Widget home,
}) {
  final ServerTimeSync timeSync = ServerTimeSync();
  final BootController bootController = BootController(
    repository: _StubBootRepo(nameRepo.profile),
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
    playerProfile: nameRepo.profile,
  );

  final _FakeCityHqRepository hqRepo = _FakeCityHqRepository(nameRepo);
  final _FakeGearRepository gearRepo = _FakeGearRepository(nameRepo);

  return ProviderScope(
    key: UniqueKey(),
    overrides: <Override>[
      serverTimeProvider.overrideWith((Ref _) => timeSync),
      bootControllerProvider.overrideWith((Ref _) => bootController),
      hqRepositoryProvider.overrideWithValue(hqRepo),
      gearRepositoryProvider.overrideWithValue(gearRepo),
      playerNameRepositoryProvider.overrideWithValue(nameRepo),
      hqControllerProvider.overrideWith(
        (Ref _) => HqController(repository: hqRepo, serverTimeSync: timeSync),
      ),
      gearControllerProvider.overrideWith(
        (Ref ref) => GearController(
          repository: gearRepo,
          onProfileUpdated: (PlayerProfile p) {
            ref.read(hqControllerProvider.notifier).applyServerProfile(p);
          },
        ),
      ),
    ],
    child: Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        final Locale locale = ref.watch(localeProvider);
        return MaterialApp(
          theme: AppTheme.darkTheme,
          locale: locale,
          supportedLocales: AppConstants.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        );
      },
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PlayerNameValidator & PlayerProfile onboarding detection', () {
    test('enforces length, allowed chars, profanity, reserved and default rules', () {
      expect(PlayerNameValidator.validate('', isArabic: true), isNotNull);
      expect(PlayerNameValidator.validate('AB', isArabic: true), isNotNull);
      expect(
        PlayerNameValidator.validate('A' * 21, isArabic: true),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('123456', isArabic: true),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('Commander@1', isArabic: true),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('نصاب كبير', isArabic: true),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('Admin', isArabic: false),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('ملوك المال', isArabic: true),
        isNotNull,
      );
      expect(
        PlayerNameValidator.validate('شركة ناشئة', isArabic: true),
        isNotNull,
      );

      expect(
        PlayerNameValidator.validate('السلطان سيف 99', isArabic: true),
        isNull,
      );
      expect(
        PlayerNameValidator.validate('Apex_Titan-1', isArabic: false),
        isNull,
      );
      expect(
        PlayerNameValidator.normalizeWhitespace('  صقر   المجد  '),
        'صقر المجد',
      );

      for (int i = 0; i < 10; i++) {
        final String ar = PlayerNameValidator.suggestRandomName(isArabic: true);
        final String en =
            PlayerNameValidator.suggestRandomName(isArabic: false);
        expect(PlayerNameValidator.validate(ar, isArabic: true), isNull);
        expect(PlayerNameValidator.validate(en, isArabic: false), isNull);
      }
    });

    test('computes needsInitialNameSelection & Bullion cost accurately', () {
      const PlayerProfile guestDefault = PlayerProfile(
        id: 'u1',
        accountCode: 'KOM-1',
        displayName: 'رائد أعمال',
        hqLevel: 1,
        cash: 1000,
        bullion: 50,
        powerScore: 100,
      );
      expect(guestDefault.needsInitialNameSelection, isTrue);
      expect(guestDefault.nextNameChangeBullionCost, 0);

      final PlayerProfile chosen = PlayerProfile(
        id: 'u2',
        accountCode: 'KOM-2',
        displayName: 'صقر المجد',
        hqLevel: 5,
        cash: 1000,
        bullion: 150,
        powerScore: 500,
        nameChosenAt: DateTime.utc(2026, 11, 24),
      );
      expect(chosen.needsInitialNameSelection, isFalse);
      expect(chosen.nextNameChangeBullionCost, 100);
    });
  });

  group('Step 5.12 — Onboarding, Rename Dialog & Auth Integration', () {
    testWidgets(
      'HqCityScreen auto-opens mandatory PlayerNameDialog for default guest, checks availability, suggests random name, and saves free',
      (WidgetTester tester) async {
        final _FakePlayerNameRepository nameRepo = _FakePlayerNameRepository(
          profile: const PlayerProfile(
            id: 'guest-1',
            accountCode: 'KOM-G1',
            displayName: 'رائد أعمال',
            hqLevel: 1,
            cash: 25000,
            bullion: 50,
            powerScore: 100,
          ),
        );

        await tester.pumpWidget(
          _buildNameHarness(nameRepo: nameRepo, home: const HqCityScreen()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('player_name_dialog')), findsOneWidget);
        expect(find.textContaining('مجاني'), findsWidgets);

        await tester.tap(find.byKey(const Key('player_name_random_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final TextField field = tester.widget<TextField>(
          find.byKey(const Key('player_name_input_field')),
        );
        expect(field.controller?.text.trim().isNotEmpty, isTrue);

        await tester.enterText(
          find.byKey(const Key('player_name_input_field')),
          'SultanTaken',
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.textContaining('مستخدم بالفعل'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('player_name_input_field')),
          'صقر السيادة',
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.text('الاسم متاح ويمكنك استخدامه.'), findsOneWidget);

        await tester.tap(find.byKey(const Key('player_name_confirm_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('player_name_dialog')), findsNothing);
        expect(nameRepo.updateCallCount, 1);
        expect(nameRepo.lastIdempotencyKey, isNotNull);
        expect(nameRepo.profile.displayName, 'صقر السيادة');
        expect(nameRepo.profile.bullion, 50);
        expect(find.byKey(const Key('hud_power_crest')), findsOneWidget);
        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(HqCityScreen)),
        );
        expect(
          container.read(hqControllerProvider).profile?.displayName,
          'صقر السيادة',
        );
      },
    );

    testWidgets(
      'ProfileGearScreen & ProfileCustomizationSheet rename for 100 Bullion and enforce insufficient Bullion check',
      (WidgetTester tester) async {
        final _FakePlayerNameRepository nameRepo = _FakePlayerNameRepository(
          profile: PlayerProfile(
            id: 'cmd-1',
            accountCode: 'KOM-C1',
            displayName: 'السلطان الأوحد',
            hqLevel: 10,
            cash: 100000,
            bullion: 150,
            powerScore: 5000,
            nameChosenAt: DateTime.utc(2026, 11, 20),
          ),
        );

        await tester.pumpWidget(
          _buildNameHarness(
            nameRepo: nameRepo,
            home: const ProfileGearScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('edit_player_name_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('edit_player_name_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('player_name_dialog')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('player_name_input_field')),
          'قائد الذهب',
        );
        await tester.pump(const Duration(milliseconds: 450));

        await tester.tap(find.byKey(const Key('player_name_confirm_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('player_name_dialog')), findsNothing);
        expect(nameRepo.profile.displayName, 'قائد الذهب');
        expect(nameRepo.profile.bullion, 50);
        expect(nameRepo.profile.nameChangeCount, 1);
        expect(find.text('قائد الذهب'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('customize_profile_button')),
        );
        await tester.tap(find.byKey(const Key('customize_profile_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(ProfileCustomizationSheet), findsOneWidget);
        expect(
          find.byKey(const Key('customize_edit_name_button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('customize_edit_name_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.enterText(
          find.byKey(const Key('player_name_input_field')),
          'النسر الذهبي',
        );
        await tester.pump(const Duration(milliseconds: 450));

        await tester.tap(find.byKey(const Key('player_name_confirm_button')));
        await tester.pump();
        expect(find.byKey(const Key('player_name_dialog')), findsOneWidget);
        expect(nameRepo.updateCallCount, 1);
      },
    );

    testWidgets(
      'AuthScreen Sign-Up suggests random name and blocks duplicate names before signUp RPC',
      (WidgetTester tester) async {
        final _StubAuthRepository authRepo = _StubAuthRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              authControllerProvider.overrideWith(
                (Ref _) => AuthController(
                  repository: authRepo,
                  onAuthenticated: () async {},
                  onSignedOut: () {},
                  onCheckNameAvailable: (String name) async {
                    if (PlayerNameValidator.normalizedKey(name) ==
                        'takencommander') {
                      return NameAvailabilityResult(
                        available: false,
                        reason: 'NAME_TAKEN',
                        message: 'هذا الاسم مستخدم بالفعل من لاعب آخر.',
                        cleanName: name,
                      );
                    }
                    return NameAvailabilityResult(
                      available: true,
                      message: 'الاسم متاح',
                      cleanName: name,
                    );
                  },
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const AuthScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('auth_tab_sign_up')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('auth_random_name_button')));
        await tester.pump();

        final TextField nameField = tester.widget<TextField>(
          find.byKey(const Key('auth_company_field')),
        );
        expect(nameField.controller?.text.trim().isNotEmpty, isTrue);

        await tester.enterText(
          find.byKey(const Key('auth_company_field')),
          'TakenCommander',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'player2@kom.game',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'secret123',
        );
        await tester.enterText(
          find.byKey(const Key('auth_confirm_password_field')),
          'secret123',
        );
        await tester.ensureVisible(
          find.byKey(const Key('auth_sign_up_button')),
        );
        await tester.tap(find.byKey(const Key('auth_sign_up_button')));
        await tester.pumpAndSettle();

        expect(authRepo.signUpCalled, isFalse);
        expect(find.textContaining('مستخدم بالفعل'), findsOneWidget);
      },
    );
  });
}
