import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/features/design_preview/presentation/widgets/buttons_and_badges_section.dart';
import 'package:kom/features/design_preview/presentation/widgets/cards_and_states_section.dart';
import 'package:kom/features/design_preview/presentation/widgets/color_palette_section.dart';
import 'package:kom/features/design_preview/presentation/widgets/typography_section.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class DesignSystemPreviewScreen extends ConsumerStatefulWidget {
  const DesignSystemPreviewScreen({super.key});

  @override
  ConsumerState<DesignSystemPreviewScreen> createState() =>
      _DesignSystemPreviewScreenState();
}

class _DesignSystemPreviewScreenState
    extends ConsumerState<DesignSystemPreviewScreen> {
  bool _showOfflinePreview = false;

  void _toggleLocale() {
    final Locale current = ref.read(localeProvider);
    ref.read(localeProvider.notifier).state = current.languageCode == 'ar'
        ? AppConstants.englishLocale
        : AppConstants.arabicLocale;
  }

  void _showInteractionFeedback(String message) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(localeProvider);
    final bool isArabic = locale.languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isArabic ? 'ملوك المال — نظام التصميم' : 'KOM — Design System',
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('offline_toggle_button'),
            tooltip: isArabic ? 'معاينة وضع عدم الاتصال' : 'Toggle Offline Banner',
            onPressed: () {
              setState(() {
                _showOfflinePreview = !_showOfflinePreview;
              });
            },
            icon: Icon(
              _showOfflinePreview ? LucideIcons.wifiOff : LucideIcons.wifi,
              color: _showOfflinePreview
                  ? AppColors.statusDanger
                  : AppColors.statusSuccess,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
            child: TextButton.icon(
              key: const Key('locale_toggle_button'),
              onPressed: _toggleLocale,
              icon: const Icon(LucideIcons.languages, size: 18),
              label: Text(
                isArabic ? 'EN' : 'AR',
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelLarge!.copyWith(
                        color: AppColors.goldBright,
                      ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              if (_showOfflinePreview) const KomOfflineBanner(),
              Expanded(
                child: SingleChildScrollView(
                  padding: AppSpacing.pagePadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ColorPaletteSection(isArabic: isArabic),
                      const SizedBox(height: AppSpacing.sectionGap),
                      TypographySection(isArabic: isArabic),
                      const SizedBox(height: AppSpacing.sectionGap),
                      ButtonsAndBadgesSection(
                        isArabic: isArabic,
                        onActionTriggered: _showInteractionFeedback,
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      CardsAndStatesSection(isArabic: isArabic),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
