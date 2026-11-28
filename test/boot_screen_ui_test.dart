import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/network/device_identity_service.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/data/app_environment_service.dart';
import 'package:kom/features/boot/data/config_cache_service.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/boot/presentation/boot_screen.dart';
import 'package:kom/features/boot/presentation/widgets/boot_cinematic_backdrop.dart';
import 'package:kom/features/boot/presentation/widgets/boot_cinematic_hud.dart';
import 'package:kom/features/boot/presentation/widgets/boot_tips_ticker.dart';

class _TestDeviceIdentityService implements DeviceIdentityService {
  @override
  Future<String> getOrCreateDeviceId() async => 'test-device-777';
}

class _TestAppEnvironmentService implements AppEnvironmentService {
  @override
  Future<AppEnvironmentInfo> load() async =>
      const AppEnvironmentInfo(version: '1.4.2', isIos: true);
}

class _TestConfigCacheService implements ConfigCacheService {
  @override
  Future<String?> readActiveConfigVersion() async => 'v1.0.9';

  @override
  Future<void> writeActiveConfigVersion(String version) async {}
}

class _StaticBootController extends BootController {
  _StaticBootController(BootState initialState)
      : super(
          repository: null,
          isBackendConfigured: false,
          deviceIdentityService: _TestDeviceIdentityService(),
          appEnvironmentService: _TestAppEnvironmentService(),
          configCacheService: _TestConfigCacheService(),
          serverTimeSync: ServerTimeSync(),
        ) {
    state = initialState;
  }

  @override
  Future<void> startBoot() async {}

  @override
  Future<void> retryBoot() async {
    retried = true;
  }

  bool retried = false;
}

Widget _wrapBootScreen(
  _StaticBootController controller, {
  Locale locale = const Locale('ar'),
}) {
  return ProviderScope(
    overrides: <Override>[
      bootControllerProvider.overrideWith((Ref _) => controller),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      supportedLocales: AppConstants.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const BootScreen(),
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'BootScreen renders cinematic backdrop, 3D logo, version lines, and opens diagnostics dialog',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _StaticBootController controller = _StaticBootController(
        const BootState(
          progress: 0.29,
          stage: BootStage.configSync,
          gateStatus: BootGateStatus.loading,
          statusMessageAr: 'جارٍ فحص الاتصال وإعدادات النظام...',
          statusMessageEn: 'Checking connection and system settings...',
          deviceId: 'dev-iphone-99',
          appVersion: '2.1.0',
          syncedConfigVersion: '1.0.5',
          systemSettings: SystemSettings(
            isMaintenance: false,
            whitelistedDevices: <String>[],
            maintenanceMessage: '',
            androidMinVersion: '1.0.0',
            androidLatestVersion: '2.4.0',
            androidStoreUrl: '',
            iosMinVersion: '1.0.0',
            iosLatestVersion: '2.4.0',
            iosStoreUrl: '',
            activeConfigVersion: '1.0.5',
          ),
        ),
      );

      await tester.pumpWidget(_wrapBootScreen(controller));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BootCinematicBackdrop), findsOneWidget);
      expect(find.byType(BootTopUtilityBar), findsOneWidget);
      expect(find.byType(BootLogoEmblem), findsOneWidget);
      expect(find.byType(BootCinematicProgressDock), findsOneWidget);
      expect(find.byType(BootTipsTicker), findsOneWidget);

      expect(find.text('29%'), findsOneWidget);
      expect(find.text('النسخة الحالية: 2.1.0'), findsOneWidget);
      expect(find.text('نسخة الخادم: 2.4.0'), findsOneWidget);
      expect(find.text('نسخة الموارد: 1.0.5'), findsOneWidget);
      expect(find.text('بلّغ عن مشكلة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('boot_report_problem_button')));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('تشخيص الاتصال والدعم'), findsOneWidget);
      expect(find.text('dev-iphone-99'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.retried, isTrue);
    },
  );

  testWidgets(
    'BootScreen adapts cleanly to compact viewport and English LTR without overflow',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _StaticBootController controller = _StaticBootController(
        const BootState(
          progress: 0.64,
          stage: BootStage.timeAndProfile,
          gateStatus: BootGateStatus.loading,
          statusMessageAr: 'جارٍ مزامنة توقيت الخادم...',
          statusMessageEn: 'Syncing server time...',
          appVersion: '1.0.0',
          syncedConfigVersion: '1.0.1',
        ),
      );

      await tester.pumpWidget(
        _wrapBootScreen(controller, locale: const Locale('en')),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('64%'), findsOneWidget);
      expect(find.text('Version: 1.0.0'), findsOneWidget);
      expect(find.text('Report'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
