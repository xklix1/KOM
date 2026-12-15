import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/map/application/capital_controller.dart';
import 'package:kom/features/map/domain/capital_models.dart';
import 'package:kom/features/map/presentation/widgets/conquest_event_sheet.dart';
import 'package:kom/features/map/presentation/royal_positions_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RoyalCapitalRadialOverlay extends ConsumerWidget {
  const RoyalCapitalRadialOverlay({
    required this.isArabic,
    required this.onDismiss,
    required this.onOpenDetails,
    super.key,
  });

  final bool isArabic;
  final VoidCallback onDismiss;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CapitalUiState ui = ref.watch(capitalControllerProvider);
    final CapitalSnapshot snap = ui.snapshot;
    final String kingLine = snap.kingName != null && snap.kingName!.isNotEmpty
        ? (isArabic ? 'الملك: ${snap.kingName}' : 'King: ${snap.kingName}')
        : (isArabic ? 'غير محتلة — متاحة للفتح' : 'Unoccupied — Ready to Capture');
    final String allianceLine =
        snap.kingAllianceTag != null && snap.kingAllianceTag!.isNotEmpty
            ? '[${snap.kingAllianceTag}]'
            : (isArabic ? 'حكم السيرفر' : 'Server Sovereignty');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDismiss,
      child: Container(
        color: Colors.black.withValues(alpha: 0.28),
        child: Center(
          child: SizedBox(
            width: 320,
            height: 360,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // Glowing blue-gold aura ring around the Palace
                IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          AppColors.neonTechAccent.withValues(alpha: 0.0),
                          AppColors.neonTechAccent.withValues(alpha: 0.22),
                          AppColors.goldBright.withValues(alpha: 0.14),
                          Colors.transparent,
                        ],
                        stops: const <double>[0.35, 0.68, 0.85, 1.0],
                      ),
                    ),
                  ),
                ),
                // Top-Start: Details (تفاصيل)
                PositionedDirectional(
                  top: 18,
                  start: 44,
                  child: _RadialMedallionButton(
                    assetPath: GameAssets.btnDetails,
                    label: isArabic ? 'تفاصيل' : 'Details',
                    onTap: () {
                      onDismiss();
                      onOpenDetails();
                    },
                  ),
                ),
                // Top-End: Positions (المنصب)
                PositionedDirectional(
                  top: 18,
                  end: 44,
                  child: _RadialMedallionButton(
                    assetPath: 'assets/images/medals/medal_founder.png',
                    label: isArabic ? 'المنصب' : 'Positions',
                    onTap: () {
                      onDismiss();
                      RoyalPositionsScreen.open(context);
                    },
                  ),
                ),
                // Mid-Start: National Strategy (الاستراتيجية الوطنية)
                PositionedDirectional(
                  top: 118,
                  start: 10,
                  child: _RadialMedallionButton(
                    assetPath: 'assets/images/gear/war_banner.png',
                    label: isArabic ? 'الاستراتيجية\nالوطنية' : 'National\nStrategy',
                    onTap: () {
                      onDismiss();
                      NationalStrategySheet.show(context);
                    },
                  ),
                ),
                // Mid-End: The King (الملك)
                PositionedDirectional(
                  top: 118,
                  end: 10,
                  child: _RadialMedallionButton(
                    assetPath: 'assets/images/gear/war_helm.png',
                    label: isArabic ? 'الملك' : 'King',
                    onTap: () {
                      onDismiss();
                      KingProfileSheet.show(context);
                    },
                  ),
                ),
                // Bottom Palace Status Banner
                Positioned(
                  bottom: 12,
                  child: GestureDetector(
                    onTap: () {
                      onDismiss();
                      ConquestEventSheet.show(context, isArabic: isArabic);
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: AppRadii.pillRadius,
                            border: Border.all(
                              color: AppColors.goldBright.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            snap.warActive
                                ? (isArabic ? 'حرب العاصمة نشطة الآن' : 'Capital War Active')
                                : (isArabic ? 'حماية العاصمة نشطة' : 'Capital Peace Shield'),
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: snap.warActive
                                          ? AppColors.statusDanger
                                          : AppColors.goldBright,
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F1A14).withValues(alpha: 0.92),
                            borderRadius: AppRadii.cardRadius,
                            border: Border.all(
                              color: AppColors.goldBright.withValues(alpha: 0.78),
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                isArabic
                                    ? 'العاصمة الملكية (300,300)'
                                    : 'Royal Capital (300,300)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$allianceLine • $kingLine',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadialMedallionButton extends StatelessWidget {
  const _RadialMedallionButton({
    required this.assetPath,
    required this.label,
    required this.onTap,
  });

  final String assetPath;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 60,
            height: 60,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0xFF4C3C22), Color(0xFF231B10)],
              ),
              border: Border.all(color: AppColors.goldBright, width: 1.8),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class NationalStrategySheet extends ConsumerWidget {
  const NationalStrategySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const NationalStrategySheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CapitalUiState ui = ref.watch(capitalControllerProvider);
    final CapitalSnapshot snap = ui.snapshot;
    final String? myUserId = ref.watch(bootControllerProvider).playerProfile?.id;
    final bool isKing =
        myUserId != null && myUserId.isNotEmpty && snap.kingUserId == myUserId;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final List<ServerDecree> decrees = <ServerDecree>[
      ServerDecree.devDecree,
      ServerDecree.warDecree,
      ServerDecree.prosperityDecree,
      ServerDecree.marchDecree,
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(LucideIcons.swords, color: AppColors.goldBright),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isArabic ? 'الاستراتيجية الوطنية' : 'National Strategy',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isArabic
                  ? 'المهارة المفعّلة حالياً: ${snap.activeDecree.label(isArabic: true)}'
                  : 'Active Strategy: ${snap.activeDecree.label(isArabic: false)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            for (final ServerDecree d in decrees)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: snap.activeDecree == d
                      ? AppColors.goldBright.withValues(alpha: 0.14)
                      : Colors.black.withValues(alpha: 0.25),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: snap.activeDecree == d
                        ? AppColors.goldBright
                        : AppColors.borderGoldDark.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            d.label(isArabic: isArabic),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.effectSummary(isArabic: isArabic),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (isKing)
                      KomPrimaryButton(
                        label: snap.activeDecree == d
                            ? (isArabic ? 'مفعّلة' : 'Active')
                            : (isArabic ? 'تفعيل' : 'Activate'),
                        onPressed: snap.activeDecree == d
                            ? null
                            : () => ref
                                .read(capitalControllerProvider.notifier)
                                .activateDecree(d),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class KingProfileSheet extends ConsumerWidget {
  const KingProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const KingProfileSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CapitalSnapshot snap = ref.watch(capitalControllerProvider).snapshot;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(LucideIcons.crown, color: AppColors.goldBright, size: 42),
            const SizedBox(height: 8),
            Text(
              snap.kingName != null && snap.kingName!.isNotEmpty
                  ? (snap.kingAllianceTag != null
                      ? '[${snap.kingAllianceTag}] ${snap.kingName}'
                      : snap.kingName!)
                  : (isArabic ? 'العرش شاغر حالياً' : 'Throne Currently Vacant'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              isArabic
                  ? 'يمتلك الملك صلاحية تعيين المناصب الملكية وعقوبات الأعداء، وتفعيل الاستراتيجية الوطنية للسيرفر، وتوزيع صناديق المكافآت.'
                  : 'The King appoints Royal Positions & Enemy Punishments, activates National Strategy buffs, and distributes Royal Rewards.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 16),
            KomPrimaryButton(
              label: isArabic ? 'فتح شاشة المناصب' : 'Open Positions',
              onPressed: () {
                Navigator.of(context).pop();
                RoyalPositionsScreen.open(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
