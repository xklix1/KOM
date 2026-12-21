import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/alliance/data/alliance_repository.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/sovereign_projects.dart';
import 'package:kom/features/alliance/presentation/alliance_screen.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/boot_repository.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';

class _FakeAllianceRepository implements AllianceRepository {
  _FakeAllianceRepository({
    required PlayerProfile initialProfile,
    AllianceInfo? initialAlliance,
    List<AllianceMember>? initialMembers,
    List<AllianceInfo>? initialDirectory,
  })  : _profile = initialProfile,
        _myAlliance = initialAlliance,
        _members = List<AllianceMember>.from(
          initialMembers ?? const <AllianceMember>[],
        ),
        _directory = List<AllianceInfo>.from(
          initialDirectory ?? const <AllianceInfo>[],
        );

  PlayerProfile _profile;
  AllianceInfo? _myAlliance;
  final List<AllianceMember> _members;
  final List<AllianceInfo> _directory;
  final Map<String, AllianceSovereignProject> _projects =
      <String, AllianceSovereignProject>{};
  final Map<String, List<SovereignProjectContribution>> _contributions =
      <String, List<SovereignProjectContribution>>{};

  DateTime simulatedNowUtc = DateTime.utc(2026, 11, 23, 12, 0, 0);

  @override
  Future<AllianceSnapshot> fetchAllianceSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    return AllianceSnapshot(
      profile: _profile,
      myAlliance: _myAlliance,
      members: List<AllianceMember>.from(_members),
      directory: _myAlliance == null
          ? List<AllianceInfo>.from(_directory)
          : const <AllianceInfo>[],
      projectConfigs: SovereignProjectCatalog.defaults,
      projects: Map<String, AllianceSovereignProject>.from(_projects),
      contributions: <String, List<SovereignProjectContribution>>{
        for (final MapEntry<String, List<SovereignProjectContribution>> e
            in _contributions.entries)
          e.key: List<SovereignProjectContribution>.from(e.value),
      },
      globalConfig: EconomyGlobalConfig.defaults,
    );
  }

  @override
  Future<AllianceMutationResult> createAlliance({
    required String name,
    required String tag,
    required String description,
    required String idempotencyKey,
  }) async {
    const int cost = 25000;
    if (_profile.cash < cost) {
      throw const AllianceActionException(
        message: 'رصيد الكاش الحالي غير كافٍ لإتمام هذه العملية.',
      );
    }
    const String newId = 'alliance-1';
    _profile = _profile.copyWith(
      cash: _profile.cash - cost,
      allianceId: newId,
    );
    _myAlliance = AllianceInfo(
      id: newId,
      name: name,
      tag: tag,
      description: description,
      leaderId: _profile.id,
      memberCount: 1,
      maxMembers: 22,
      totalPower: _profile.powerScore,
      createdAt: simulatedNowUtc,
    );
    _members
      ..clear()
      ..add(
        AllianceMember(
          allianceId: newId,
          userId: _profile.id,
          displayName: _profile.displayName,
          accountCode: _profile.accountCode,
          powerScore: _profile.powerScore,
          role: AllianceRole.r5,
          joinedAt: simulatedNowUtc,
        ),
      );
    return AllianceMutationResult(
      success: true,
      allianceId: newId,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AllianceMutationResult> joinAlliance({
    required String allianceId,
    required String idempotencyKey,
  }) async {
    final AllianceInfo target = _directory.firstWhere(
      (AllianceInfo a) => a.id == allianceId,
    );
    _myAlliance = target.copyWith(memberCount: target.memberCount + 1);
    _profile = _profile.copyWith(allianceId: allianceId);
    _members.add(
      AllianceMember(
        allianceId: allianceId,
        userId: _profile.id,
        displayName: _profile.displayName,
        accountCode: _profile.accountCode,
        powerScore: _profile.powerScore,
        role: AllianceRole.r1,
      ),
    );
    return AllianceMutationResult(
      success: true,
      allianceId: allianceId,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AllianceMutationResult> leaveAlliance({
    required String idempotencyKey,
  }) async {
    _myAlliance = null;
    _members.clear();
    _profile = _profile.copyWith(clearAllianceId: true);
    return AllianceMutationResult(
      success: true,
      disbanded: true,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AllianceMutationResult> setMemberRank({
    required String targetUserId,
    required AllianceRole newRank,
  }) async =>
      AllianceMutationResult(success: true, serverNowUtc: simulatedNowUtc);

  @override
  Future<AllianceMutationResult> transferLeadership({
    required String targetUserId,
  }) async =>
      AllianceMutationResult(success: true, serverNowUtc: simulatedNowUtc);

  @override
  Future<AllianceMutationResult> kickMember({
    required String targetUserId,
  }) async =>
      AllianceMutationResult(success: true, serverNowUtc: simulatedNowUtc);

  @override
  Future<AllianceMutationResult> updateAnnouncement({
    required String description,
  }) async =>
      AllianceMutationResult(success: true, serverNowUtc: simulatedNowUtc);

  @override
  Future<AllianceMutationResult> donateToTreasury({
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  }) async {
    final AllianceInfo alliance = _myAlliance!;
    _profile = _profile.copyWith(
      cash: _profile.cash - cashAmount,
      darkMatter: _profile.darkMatter - darkMatterAmount,
    );
    _myAlliance = alliance.copyWith(
      treasuryCash: alliance.treasuryCash + cashAmount,
      treasuryDarkMatter: alliance.treasuryDarkMatter + darkMatterAmount,
    );
    if (_members.isNotEmpty) {
      final AllianceMember m = _members.first;
      _members[0] = m.copyWith(
        contributedCash: m.contributedCash + cashAmount,
        contributedDarkMatter: m.contributedDarkMatter + darkMatterAmount,
      );
    }
    return AllianceMutationResult(
      success: true,
      allianceId: alliance.id,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AllianceMutationResult> contributeSovereignProject({
    required String projectKey,
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  }) async {
    final SovereignProjectConfig cfg = SovereignProjectCatalog.defaults
        .firstWhere((SovereignProjectConfig c) => c.projectKey == projectKey);
    final AllianceInfo alliance = _myAlliance!;
    if (alliance.memberCount < cfg.minMembers) {
      throw const AllianceActionException(
        message: 'عدد أعضاء التحالف الحالي أقل من الحد المطلوب لهذا المشروع السيادي.',
      );
    }

    final AllianceSovereignProject prev = _projects[projectKey] ??
        AllianceSovereignProject(
          allianceId: alliance.id,
          projectKey: projectKey,
        );
    final int newCash = (prev.fundedCash + cashAmount).clamp(0, cfg.targetCash);
    final int newDm =
        (prev.fundedDarkMatter + darkMatterAmount).clamp(0, cfg.targetDarkMatter);
    final int spentCash = newCash - prev.fundedCash;
    final int spentDm = newDm - prev.fundedDarkMatter;
    final bool completed =
        newCash >= cfg.targetCash && newDm >= cfg.targetDarkMatter;

    _profile = _profile.copyWith(
      cash: _profile.cash - spentCash,
      darkMatter: _profile.darkMatter - spentDm,
    );
    _projects[projectKey] = prev.copyWith(
      fundedCash: newCash,
      fundedDarkMatter: newDm,
      status: completed ? 'active' : 'funding',
      activatedAt: completed ? simulatedNowUtc : null,
      updatedAt: simulatedNowUtc,
    );

    final List<SovereignProjectContribution> list = _contributions.putIfAbsent(
      projectKey,
      () => <SovereignProjectContribution>[],
    );
    final int idx = list.indexWhere(
      (SovereignProjectContribution c) => c.userId == _profile.id,
    );
    final SovereignProjectContribution oldContrib = idx >= 0
        ? list[idx]
        : SovereignProjectContribution(
            allianceId: alliance.id,
            projectKey: projectKey,
            userId: _profile.id,
          );
    final SovereignProjectContribution updatedContrib =
        SovereignProjectContribution(
      allianceId: alliance.id,
      projectKey: projectKey,
      userId: _profile.id,
      contributedCash: oldContrib.contributedCash + spentCash,
      contributedDarkMatter: oldContrib.contributedDarkMatter + spentDm,
      lastClaimedAt: completed ? simulatedNowUtc : oldContrib.lastClaimedAt,
      lastBullionClaimedAt:
          completed ? simulatedNowUtc : oldContrib.lastBullionClaimedAt,
      totalClaimedCash: oldContrib.totalClaimedCash,
      totalClaimedBullion: oldContrib.totalClaimedBullion,
    );
    if (idx >= 0) {
      list[idx] = updatedContrib;
    } else {
      list.add(updatedContrib);
    }

    return AllianceMutationResult(
      success: true,
      allianceId: alliance.id,
      activated: completed,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Future<AllianceMutationResult> claimSovereignDividend({
    required String projectKey,
    required String idempotencyKey,
  }) async {
    final SovereignProjectConfig cfg = SovereignProjectCatalog.defaults
        .firstWhere((SovereignProjectConfig c) => c.projectKey == projectKey);
    final AllianceSovereignProject proj = _projects[projectKey]!;
    final List<SovereignProjectContribution> list = _contributions[projectKey]!;

    final SovereignDividendQuote quote = SovereignProjectCalculator.evaluate(
      config: cfg,
      project: proj,
      projectContributions: list,
      userId: _profile.id,
      allianceMemberCount: _myAlliance!.memberCount,
      playerHqLevel: _profile.hqLevel,
      serverNowUtc: simulatedNowUtc,
      globalConfig: EconomyGlobalConfig.defaults,
    );

    _profile = _profile.copyWith(
      cash: _profile.cash + quote.accruedCash,
      bullion: _profile.bullion + quote.accruedBullion,
    );

    final int idx = list.indexWhere(
      (SovereignProjectContribution c) => c.userId == _profile.id,
    );
    final SovereignProjectContribution prev = list[idx];
    list[idx] = SovereignProjectContribution(
      allianceId: prev.allianceId,
      projectKey: prev.projectKey,
      userId: prev.userId,
      contributedCash: prev.contributedCash,
      contributedDarkMatter: prev.contributedDarkMatter,
      lastClaimedAt: quote.accruedCash > 0 ? simulatedNowUtc : prev.lastClaimedAt,
      lastBullionClaimedAt:
          quote.accruedBullion > 0 ? simulatedNowUtc : prev.lastBullionClaimedAt,
      totalClaimedCash: prev.totalClaimedCash + quote.accruedCash,
      totalClaimedBullion: prev.totalClaimedBullion + quote.accruedBullion,
    );

    return AllianceMutationResult(
      success: true,
      allianceId: _myAlliance!.id,
      collectedCash: quote.accruedCash,
      collectedBullion: quote.accruedBullion,
      serverNowUtc: simulatedNowUtc,
    );
  }

  @override
  Stream<void> watchAllianceChanges(String userId, String? allianceId) =>
      const Stream<void>.empty();

  @override
  Future<void> disposeRealtime() async {}
}

Widget _wrapScreen({
  required _FakeAllianceRepository repo,
  required PlayerProfile profile,
  required ServerTimeSync serverTimeSync,
}) {
  return ProviderScope(
    overrides: <Override>[
      allianceRepositoryProvider.overrideWithValue(repo),
      serverTimeProvider.overrideWith((Ref ref) => serverTimeSync),
      bootControllerProvider.overrideWith(
        (Ref ref) => _FixedBootController(profile, serverTimeSync),
      ),
    ],
    child: MaterialApp(
      locale: AppConstants.arabicLocale,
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
      home: const AllianceScreen(),
    ),
  );
}

class _StubBootRepo implements BootRepository {
  @override
  Future<void> disposeRealtime() async {}

  @override
  Future<String> ensureAuthenticatedUserId() async => 'player-1';

  @override
  Future<List<PlayerSanction>> fetchActiveSanctions({
    required String userId,
    required String deviceId,
  }) async =>
      const <PlayerSanction>[];

  @override
  Future<PlayerProfile> fetchOrCreatePlayerProfile(String userId) async =>
      const PlayerProfile(
        id: 'player-1',
        accountCode: 'KOM-P1',
        displayName: 'Test',
        hqLevel: 1,
        cash: 0,
        bullion: 0,
        powerScore: 0,
      );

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

class _StubDeviceService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'dev-alliance-test';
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

class _FixedBootController extends BootController {
  _FixedBootController(PlayerProfile profile, ServerTimeSync timeSync)
      : super(
          repository: _StubBootRepo(),
          isBackendConfigured: true,
          deviceIdentityService: _StubDeviceService(),
          appEnvironmentService: _StubEnvService(),
          configCacheService: _StubConfigCache(),
          serverTimeSync: timeSync,
        ) {
    state = BootState(
      gateStatus: BootGateStatus.ready,
      playerProfile: profile,
    );
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('SovereignProjectCalculator & Catalog (Milestone 4)', () {
    test('defines all 5 sovereign projects with strict member thresholds', () {
      expect(SovereignProjectCatalog.defaults.length, 5);
      final Map<String, SovereignProjectConfig> byKey =
          <String, SovereignProjectConfig>{
        for (final SovereignProjectConfig c
            in SovereignProjectCatalog.defaults)
          c.projectKey: c,
      };
      expect(byKey['gigafactory']!.minMembers, 1);
      expect(byKey['zohr_field']!.minMembers, 1);
      expect(byKey['asteroid_mining']!.minMembers, 1);
      expect(byKey['submarine_cables']!.minMembers, 2);
      expect(byKey['medical_city']!.minMembers, 3);
    });

    test(
      'computes weighted cash+DM shares, enforces 24h anti-inflation cap, and gates member/HQ rules',
      () {
        final DateTime activation = DateTime.utc(2026, 11, 23, 0, 0, 0);
        // Member A: 1,000,000 Cash -> weight 1,000,000 (40%)
        // Member B: 60 DM * 25,000 = 1,500,000 -> weight 1,500,000 (60%)
        final List<SovereignProjectContribution> contribs =
            <SovereignProjectContribution>[
          SovereignProjectContribution(
            allianceId: 'a1',
            projectKey: 'gigafactory',
            userId: 'user-a',
            contributedCash: 1000000,
            contributedDarkMatter: 0,
            lastClaimedAt: activation,
            lastBullionClaimedAt: activation,
          ),
          SovereignProjectContribution(
            allianceId: 'a1',
            projectKey: 'gigafactory',
            userId: 'user-b',
            contributedCash: 0,
            contributedDarkMatter: 60,
            lastClaimedAt: activation,
            lastBullionClaimedAt: activation,
          ),
        ];

        final AllianceSovereignProject activeProj = AllianceSovereignProject(
          allianceId: 'a1',
          projectKey: 'gigafactory',
          fundedCash: 2500000,
          status: 'active',
          activatedAt: activation,
        );

        // Even after 48 hours, anti-inflation cap clamps elapsed to 24 hours.
        final SovereignDividendQuote quoteA =
            SovereignProjectCalculator.evaluate(
          config: SovereignProjectCatalog.gigafactory,
          project: activeProj,
          projectContributions: contribs,
          userId: 'user-a',
          allianceMemberCount: 2,
          playerHqLevel: 12,
          serverNowUtc: activation.add(const Duration(hours: 48)),
        );

        expect(quoteA.shareRatio, closeTo(0.40, 0.0001));
        expect(quoteA.isCapReached, isTrue);
        // 180,000/h * 0.40 * 24h = 1,728,000
        expect(quoteA.accruedCash, 1728000);
        // 2 bullion/day * 0.40 * 1 day = floor(0.8) = 0; check B (0.6 * 2 = 1)
        expect(quoteA.accruedBullion, 0);

        final SovereignDividendQuote quoteB =
            SovereignProjectCalculator.evaluate(
          config: SovereignProjectCatalog.gigafactory,
          project: activeProj,
          projectContributions: contribs,
          userId: 'user-b',
          allianceMemberCount: 2,
          playerHqLevel: 12,
          serverNowUtc: activation.add(const Duration(hours: 48)),
        );
        expect(quoteB.shareRatio, closeTo(0.60, 0.0001));
        expect(quoteB.accruedCash, 2592000);
        expect(quoteB.accruedBullion, 1);

        // Submarine cables unlocked only at >= 2 members; medical_city >= 3 members.
        final SovereignDividendQuote cables1Member =
            SovereignProjectCalculator.evaluate(
          config: SovereignProjectCatalog.submarineCables,
          project: null,
          projectContributions: const <SovereignProjectContribution>[],
          userId: 'user-a',
          allianceMemberCount: 1,
          playerHqLevel: 30,
          serverNowUtc: activation,
        );
        expect(cables1Member.meetsMemberRequirement, isFalse);

        final SovereignDividendQuote medical2Members =
            SovereignProjectCalculator.evaluate(
          config: SovereignProjectCatalog.medicalCity,
          project: null,
          projectContributions: const <SovereignProjectContribution>[],
          userId: 'user-a',
          allianceMemberCount: 2,
          playerHqLevel: 30,
          serverNowUtc: activation,
        );
        expect(medical2Members.meetsMemberRequirement, isFalse);

        final SovereignDividendQuote medicalLowHq =
            SovereignProjectCalculator.evaluate(
          config: SovereignProjectCatalog.medicalCity,
          project: null,
          projectContributions: const <SovereignProjectContribution>[],
          userId: 'user-a',
          allianceMemberCount: 3,
          playerHqLevel: 20,
          serverNowUtc: activation,
        );
        expect(medicalLowHq.meetsMemberRequirement, isTrue);
        expect(medicalLowHq.meetsHqRequirement, isFalse);
      },
    );
  });

  group('AllianceScreen Widget Flows', () {
    testWidgets(
      'creates an alliance from no-alliance state and donates cash and DM to treasury',
      (WidgetTester tester) async {
        const PlayerProfile startProfile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة المجد',
          hqLevel: 15,
          cash: 500000,
          bullion: 10,
          darkMatter: 40,
          powerScore: 12000,
        );
        final _FakeAllianceRepository repo = _FakeAllianceRepository(
          initialProfile: startProfile,
        );
        final ServerTimeSync timeSync = ServerTimeSync();
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapScreen(
            repo: repo,
            profile: startProfile,
            serverTimeSync: timeSync,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('alliance_create_card')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('alliance_name_field')),
          'تحالف قمة النيل',
        );
        await tester.enterText(
          find.byKey(const Key('alliance_tag_field')),
          'NILE',
        );
        await tester.ensureVisible(
          find.byKey(const Key('alliance_create_button')),
        );
        await tester.tap(find.byKey(const Key('alliance_create_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('alliance_summary_card')), findsOneWidget);
        expect(find.textContaining('[NILE]'), findsAtLeastNWidgets(1));
        expect(find.textContaining('تحالف قمة النيل'), findsAtLeastNWidgets(1));
        expect(find.text('قاعة الحرب'), findsOneWidget);
        expect(find.text('أراضي الحلف'), findsOneWidget);
        expect(find.text('التقنية والتبرع السيادي'), findsOneWidget);
        expect(find.text('دردشة التحالف'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('alliance_donate_cash_field')),
          '50000',
        );
        await tester.enterText(
          find.byKey(const Key('alliance_donate_dm_field')),
          '5',
        );
        await tester.ensureVisible(
          find.byKey(const Key('alliance_donate_button')),
        );
        await tester.tap(find.byKey(const Key('alliance_donate_button')));
        await tester.pumpAndSettle();

        expect(repo._myAlliance!.treasuryCash, 50000);
        expect(repo._myAlliance!.treasuryDarkMatter, 5);
        expect(repo._profile.cash, 500000 - 25000 - 50000);
        expect(repo._profile.darkMatter, 35);
      },
    );

    testWidgets(
      'enforces member thresholds on sovereign tab, funds gigafactory, and claims dividends',
      (WidgetTester tester) async {
        const PlayerProfile memberProfile = PlayerProfile(
          id: 'player-1',
          accountCode: 'KOM-P1',
          displayName: 'مجموعة المجد',
          hqLevel: 26,
          cash: 5000000,
          bullion: 5,
          darkMatter: 50,
          powerScore: 25000,
          allianceId: 'a1',
        );
        const AllianceInfo alliance = AllianceInfo(
          id: 'a1',
          name: 'تحالف الرواد',
          tag: 'APEX',
          leaderId: 'player-1',
          memberCount: 1,
          maxMembers: 22,
          totalPower: 25000,
        );
        final _FakeAllianceRepository repo = _FakeAllianceRepository(
          initialProfile: memberProfile,
          initialAlliance: alliance,
          initialMembers: const <AllianceMember>[
            AllianceMember(
              allianceId: 'a1',
              userId: 'player-1',
              displayName: 'مجموعة المجد',
              accountCode: 'KOM-P1',
              powerScore: 25000,
              role: AllianceRole.r5,
            ),
          ],
        );
        final ServerTimeSync timeSync = ServerTimeSync();
        timeSync.syncWithServerUtc(repo.simulatedNowUtc);

        await tester.pumpWidget(
          _wrapScreen(
            repo: repo,
            profile: memberProfile,
            serverTimeSync: timeSync,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('alliance_tab_sovereign')));
        await tester.pumpAndSettle();

        // gigafactory unlocked for 1 member; submarine_cables (2+) & medical_city (3+) locked.
        await tester.ensureVisible(
          find.byKey(const Key('sovereign_contribute_gigafactory')),
        );
        expect(
          tester
              .widget<KomPrimaryButton>(
                find.byKey(const Key('sovereign_contribute_gigafactory')),
              )
              .onPressed,
          isNotNull,
        );
        await tester.ensureVisible(
          find.byKey(const Key('sovereign_contribute_submarine_cables')),
        );
        expect(
          tester
              .widget<KomPrimaryButton>(
                find.byKey(const Key('sovereign_contribute_submarine_cables')),
              )
              .onPressed,
          isNull,
        );
        await tester.ensureVisible(
          find.byKey(const Key('sovereign_contribute_medical_city')),
        );
        expect(
          tester
              .widget<KomPrimaryButton>(
                find.byKey(const Key('sovereign_contribute_medical_city')),
              )
              .onPressed,
          isNull,
        );

        // Fund gigafactory completely (2,500,000 cash).
        await tester.ensureVisible(
          find.byKey(const Key('sovereign_contribute_gigafactory')),
        );
        await tester.tap(
          find.byKey(const Key('sovereign_contribute_gigafactory')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('sovereign_confirm_contribute_gigafactory')),
        );
        await tester.pumpAndSettle();

        expect(repo._projects['gigafactory']?.isActive, isTrue);

        // Advance server time by 12 hours -> 12 * 180,000 = 2,160,000 Cash + floor(2 * 0.5) = 1 Bullion.
        final DateTime later =
            repo.simulatedNowUtc.add(const Duration(hours: 12));
        repo.simulatedNowUtc = later;
        timeSync.syncWithServerUtc(later);
        await tester.pump(const Duration(seconds: 2));

        await tester.ensureVisible(
          find.byKey(const Key('sovereign_claim_gigafactory')),
        );
        await tester.tap(find.byKey(const Key('sovereign_claim_gigafactory')));
        await tester.pumpAndSettle();

        expect(repo._profile.cash, 2500000 + 2160000);
        expect(repo._profile.bullion, 6);
        expect(find.textContaining('تم تحصيل أرباحك السيادية'), findsOneWidget);
      },
    );
  });
}
