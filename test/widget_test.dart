import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/features/design_preview/presentation/design_system_preview_screen.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppColors and AppTheme match Night Metropolis & Dark Gold tokens', () {
    expect(AppColors.bgNightSky, const Color(0xFF070C16));
    expect(AppColors.bgCityGround, const Color(0xFF0E1626));
    expect(AppColors.hudPanelDark, const Color(0xFF121826));
    expect(AppColors.hudPanelElevated, const Color(0xFF1B2438));
    expect(AppColors.borderGoldDark, const Color(0xFF8C6A19));
    expect(AppColors.goldPrimary, const Color(0xFFD4AF37));
    expect(AppColors.goldBright, const Color(0xFFF6D365));
    expect(AppColors.neonTechAccent, const Color(0xFF22D3EE));
    expect(AppColors.textPrimary, const Color(0xFFF8FAFC));
    expect(AppColors.textSecondary, const Color(0xFF94A3B8));
    expect(AppColors.statusSuccess, const Color(0xFF10B981));
    expect(AppColors.statusDanger, const Color(0xFFEF4444));
    expect(AppColors.statusWarning, const Color(0xFFF59E0B));
    expect(AppColors.statusInfo, const Color(0xFF38BDF8));

    final ThemeData theme = AppTheme.darkTheme;
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AppColors.bgNightSky);
    expect(theme.colorScheme.primary, AppColors.goldPrimary);
    expect(theme.colorScheme.secondary, AppColors.neonTechAccent);
  });

  test('Tabular figure styles include FontFeature.tabularFigures()', () {
    final List<TextStyle> tabularStyles = <TextStyle>[
      AppTypography.counterLarge,
      AppTypography.counterMedium,
      AppTypography.counterSmall,
      AppTypography.timer,
      AppTypography.coordinates,
      AppTypography.powerScore,
    ];

    for (final TextStyle style in tabularStyles) {
      expect(
        style.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    }
  });

  testWidgets(
    'DesignSystemPreviewScreen defaults to Arabic RTL and toggles LTR and offline banner',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              final Locale locale = ref.watch(localeProvider);
              return MaterialApp(
                theme: AppTheme.darkTheme,
                locale: locale,
                supportedLocales: AppConstants.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: const DesignSystemPreviewScreen(),
              );
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final BuildContext appBarContext = tester.element(
        find.text('ملوك المال — نظام التصميم'),
      );
      expect(Directionality.of(appBarContext), TextDirection.rtl);

      expect(find.text('1,250,840'), findsOneWidget);
      expect(find.text('04:18:52'), findsOneWidget);
      expect(find.text('(X: 412, Y: 809)'), findsOneWidget);
      expect(find.byType(KomOfflineBanner), findsNothing);

      await tester.tap(find.byKey(const Key('offline_toggle_button')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(KomOfflineBanner), findsOneWidget);

      await tester.tap(find.byKey(const Key('locale_toggle_button')));
      await tester.pump(const Duration(milliseconds: 100));

      final BuildContext englishContext = tester.element(
        find.text('KOM — Design System'),
      );
      expect(Directionality.of(englishContext), TextDirection.ltr);
    },
  );
}
