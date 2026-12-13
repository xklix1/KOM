import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/app.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/auth/application/auth_controller.dart';
import 'package:kom/features/auth/data/auth_repository.dart';
import 'package:kom/features/auth/domain/auth_models.dart';
import 'package:kom/features/auth/presentation/auth_screen.dart';
import 'package:kom/features/auth/presentation/widgets/account_security_card.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/data/hq_repository.dart';
import 'package:kom/features/hq/domain/building_catalog.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/hq_city_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-auth-test';
}

class _StubEnvService implements AppEnvironmentService {
  @override
  Future<AppEnvironmentInfo> load() async =>
      const AppEnvironmentInfo(version: '1.0.0', isIos: false);
}

class _StubConfigCache implements ConfigCacheService {
  String? _version = '1.0.0';

  @override
  Future<String?> readActiveConfigVersion() async => _version;

  @override
  Future<void> writeActiveConfigVersion(String version) async {
    _version = version;
  }
}

class _FakeAuthBootRepository implements BootRepository {
  bool isAuthenticated = false;
  String? activeCompanyName;
  final String _userId = 'auth-user-uuid-1234';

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
  Future<String> ensureAuthenticatedUserId() async {
    if (!isAuthenticated) {
      throw const BootAuthRequiredException();
    }
    return _userId;
  }

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<DateTime> fetchServerNowUtc() async => DateTime.utc(2026, 11, 23, 18);

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      PlayerProfile(
        id: userId,
        accountCode: 'KOM-AUTH01',
        displayName: activeCompanyName ?? 'شركة الريادة',
        hqLevel: 1,
        cash: 15000,
        bullion: 10,
        powerScore: 200,
      );

  @override
  Stream<SystemSettings> watchSystemSettings() =>
      const Stream<SystemSettings>.empty();

  @override
  Stream<PlayerSanction> watchPlayerSanctions({
    required String userId,
    required String deviceId,
  }) =>
      const Stream<PlayerSanction>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({
    this.bootRepo,
    this.initialSession,
    this.requireEmailConfirmationOnSignUp = false,
  }) : _session = initialSession;

  final _FakeAuthBootRepository? bootRepo;
  final AuthSessionInfo? initialSession;
  final bool requireEmailConfirmationOnSignUp;

  AuthSessionInfo? _session;
  int resetCalls = 0;
  int signOutCalls = 0;

  @override
  AuthSessionInfo? getCurrentSession() => _session;

  @override
  Future<AuthActionResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _session = AuthSessionInfo(
      userId: 'auth-user-uuid-1234',
      email: email.trim(),
      isAnonymous: false,
    );
    bootRepo?.isAuthenticated = true;
    return AuthActionResult(
      userId: _session!.userId,
      email: _session!.email,
      isAnonymous: false,
    );
  }

  @override
  Future<AuthActionResult> signUpWithEmail({
    required String email,
    required String password,
    required String companyName,
  }) async {
    bootRepo?.activeCompanyName = companyName.trim();
    if (requireEmailConfirmationOnSignUp) {
      return AuthActionResult(
        userId: 'auth-user-uuid-1234',
        email: email.trim(),
        isAnonymous: false,
        requiresEmailConfirmation: true,
      );
    }
    _session = AuthSessionInfo(
      userId: 'auth-user-uuid-1234',
      email: email.trim(),
      isAnonymous: false,
      companyName: companyName.trim(),
    );
    bootRepo?.isAuthenticated = true;
    return AuthActionResult(
      userId: _session!.userId,
      email: _session!.email,
      isAnonymous: false,
    );
  }

  @override
  Future<AuthActionResult> signInAsGuest() async {
    _session = const AuthSessionInfo(
      userId: 'guest-user-uuid-1234',
      isAnonymous: true,
    );
    bootRepo?.isAuthenticated = true;
    return const AuthActionResult(
      userId: 'guest-user-uuid-1234',
      isAnonymous: true,
    );
  }

  @override
  Future<AuthActionResult> linkGuestAccount({
    required String email,
    required String password,
  }) async {
    _session = AuthSessionInfo(
      userId: _session?.userId ?? 'guest-user-uuid-1234',
      email: email.trim(),
      isAnonymous: false,
    );
    return AuthActionResult(
      userId: _session!.userId,
      email: _session!.email,
      isAnonymous: false,
    );
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    resetCalls++;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _session = null;
    bootRepo?.isAuthenticated = false;
  }
}

class _StubHqRepo implements HqRepository {
  static const PlayerProfile _profile = PlayerProfile(
    id: 'auth-user-uuid-1234',
    accountCode: 'KOM-AUTH01',
    displayName: 'شركة الريادة',
    hqLevel: 1,
    cash: 15000,
    bullion: 10,
    powerScore: 200,
  );

  @override
  Future<CitySnapshot> loadAndEnsureInitialCity(String userId) async {
    return CitySnapshot(
      profile: _profile,
      buildings: BuildingCatalog.starterBuildings
          .map(
            (BuildingDefinition d) => PlayerBuilding(
              id: 'b-${d.buildingKey}',
              userId: userId,
              buildingKey: d.buildingKey,
              level: 1,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<CitySnapshot> refreshCity(String userId) =>
      loadAndEnsureInitialCity(userId);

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
  Future<UpgradeRpcResult> startBuildingUpgrade({
    required PlayerBuilding building,
    required String idempotencyKey,
  }) async =>
      UpgradeRpcResult(
        success: true,
        updatedSnapshot: await refreshCity(building.userId),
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
  Future<CitySnapshot> syncCompletedUpgrades(String userId) =>
      refreshCity(userId);

  @override
  Stream<void> watchCityChanges(String userId) => const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AuthValidators', () {
    test('validates email, password, confirm password, and company name', () {
      expect(AuthValidators.validateEmail('', isArabic: true), isNotNull);
      expect(
        AuthValidators.validateEmail('bad-email', isArabic: true),
        isNotNull,
      );
      expect(
        AuthValidators.validateEmail('ceo@kom.game', isArabic: true),
        isNull,
      );

      expect(
        AuthValidators.validatePassword('12345', isArabic: true),
        isNotNull,
      );
      expect(
        AuthValidators.validatePassword('secret12', isArabic: true),
        isNull,
      );
      expect(
        AuthValidators.validateConfirmPassword(
          'secret12',
          'mismatch',
          isArabic: true,
        ),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword(
          'secret12',
          'secret12',
          isArabic: true,
        ),
        isNull,
      );

      expect(
        AuthValidators.validateCompanyName('AB', isArabic: true),
        isNotNull,
      );
      expect(
        AuthValidators.validateCompanyName('شركة المجد', isArabic: true),
        isNull,
      );
    });
  });

  group('Boot + Auth Integration Flows', () {
    testWidgets(
      'routes unauthenticated boot to AuthScreen, registers new account, and enters HqCityScreen',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final _FakeAuthBootRepository bootRepo = _FakeAuthBootRepository();
        final _FakeAuthRepository authRepo =
            _FakeAuthRepository(bootRepo: bootRepo);
        final ServerTimeSync timeSync = ServerTimeSync();

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: <Override>[
              supabaseInitializedProvider.overrideWithValue(true),
              serverTimeProvider.overrideWith((Ref _) => timeSync),
              hqRepositoryProvider.overrideWithValue(_StubHqRepo()),
              authRepositoryProvider.overrideWithValue(authRepo),
              bootControllerProvider.overrideWith(
                (Ref ref) => BootController(
                  repository: bootRepo,
                  isBackendConfigured: true,
                  deviceIdentityService: _StubDeviceService(),
                  appEnvironmentService: _StubEnvService(),
                  configCacheService: _StubConfigCache(),
                  serverTimeSync: timeSync,
                ),
              ),
            ],
            child: const KomApp(),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('auth_tab_sign_up')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('auth_company_field')),
          'شركة المجد القابضة',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'founder@kom.game',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'pass12345',
        );
        await tester.enterText(
          find.byKey(const Key('auth_confirm_password_field')),
          'pass12345',
        );
        await tester.ensureVisible(
          find.byKey(const Key('auth_sign_up_button')),
        );
        await tester.tap(find.byKey(const Key('auth_sign_up_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(HqCityScreen), findsOneWidget);
        expect(bootRepo.activeCompanyName, 'شركة المجد القابضة');
      },
    );

    testWidgets(
      'email-confirmation sign-up switches to Sign-In tab with prefilled email',
      (WidgetTester tester) async {
        bool authed = false;
        final _FakeAuthRepository authRepo = _FakeAuthRepository(
          requireEmailConfirmationOnSignUp: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              authControllerProvider.overrideWith(
                (Ref ref) => AuthController(
                  repository: authRepo,
                  onAuthenticated: () async {
                    authed = true;
                  },
                  onSignedOut: () {},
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

        await tester.enterText(
          find.byKey(const Key('auth_company_field')),
          'شركة النخبة',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'verify@kom.game',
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

        expect(authed, isFalse);
        expect(find.byKey(const Key('auth_sign_in_button')), findsOneWidget);
        expect(find.textContaining('تأكيد'), findsWidgets);

        await tester.ensureVisible(
          find.byKey(const Key('auth_sign_in_button')),
        );
        await tester.tap(find.byKey(const Key('auth_sign_in_button')));
        await tester.pumpAndSettle();
        expect(authed, isTrue);
      },
    );

    testWidgets(
      'AccountSecurityCard supports linking a guest account and signing out with confirmation',
      (WidgetTester tester) async {
        bool signedOut = false;
        final _FakeAuthRepository authRepo = _FakeAuthRepository(
          initialSession: const AuthSessionInfo(
            userId: 'guest-uuid',
            isAnonymous: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              authControllerProvider.overrideWith(
                (Ref ref) => AuthController(
                  repository: authRepo,
                  onAuthenticated: () async {},
                  onSignedOut: () {
                    signedOut = true;
                  },
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: AppConstants.arabicLocale,
              supportedLocales: AppConstants.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: AccountSecurityCard(isArabic: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('link_guest_account_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('link_guest_account_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('link_email_field')),
          'linked@kom.game',
        );
        await tester.enterText(
          find.byKey(const Key('link_password_field')),
          'linkedPass12',
        );
        await tester.tap(find.byKey(const Key('link_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('linked@kom.game'), findsOneWidget);
        expect(
          find.byKey(const Key('link_guest_account_button')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('sign_out_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
        await tester.pumpAndSettle();

        expect(signedOut, isTrue);
        expect(authRepo.signOutCalls, 1);
      },
    );
  });
}
