import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/map/application/capital_controller.dart';
import 'package:kom/features/map/domain/capital_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CapitalPalaceSheet extends ConsumerStatefulWidget {
  const CapitalPalaceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const CapitalPalaceSheet(),
    );
  }

  @override
  ConsumerState<CapitalPalaceSheet> createState() => _CapitalPalaceSheetState();
}

class _CapitalPalaceSheetState extends ConsumerState<CapitalPalaceSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(capitalControllerProvider.notifier).load();
      }
    });
  }

  Future<void> _showAppointDialog(
    BuildContext context, {
    required RoyalTitleSlot slot,
    required bool isArabic,
  }) async {
    final TextEditingController ctrl = TextEditingController();
    final String? targetId = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          title: Text(isArabic ? slot.titleAr : slot.titleEn),
          content: TextField(
            controller: ctrl,
            decoration: InputDecoration(
              labelText: isArabic
                  ? 'معرّف اللاعب (UUID)'
                  : 'Target Player ID (UUID)',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            KomPrimaryButton(
              label: isArabic ? 'تعيين' : 'Appoint',
              onPressed: () =>
                  Navigator.of(dialogContext).pop(ctrl.text.trim()),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (targetId != null && targetId.isNotEmpty) {
      await ref.read(capitalControllerProvider.notifier).appointTitle(
            titleKey: slot.titleKey,
            targetUserId: targetId,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final CapitalUiState ui = ref.watch(capitalControllerProvider);
    final CapitalSnapshot snap = ui.snapshot;
    final String? myUserId = ref.watch(bootControllerProvider).playerProfile?.id;
    final bool isKing =
        myUserId != null && myUserId.isNotEmpty && snap.kingUserId == myUserId;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.90,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Dedicated Blank AAA Capital Palace Template
                Image.asset(
                  'assets/images/ui/capital_conquest_template.jpg',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      const ColoredBox(color: Color(0xFF0A101D)),
                ),

                // 2. Top Imperial Title
                Positioned(
                  left: w * 0.14,
                  right: w * 0.16,
                  top: h * 0.016,
                  height: h * 0.062,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isArabic
                            ? 'العاصمة الملكية — ديوان الملك'
                            : 'Royal Capital — King\'s Court',
                        style: const TextStyle(
                          color: Color(0xFFFFE7A0),
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          shadows: <Shadow>[
                            Shadow(
                              color: Colors.black87,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Top-Right Close Button inside painted square plate
                Positioned(
                  left: w * 0.858,
                  top: h * 0.018,
                  width: w * 0.120,
                  height: h * 0.062,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(10),
                      child: const Center(
                        child: Icon(
                          LucideIcons.x,
                          color: Color(0xFFFFE59A),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Scrollable Palace Content mounted inside the Imperial Frame
                Positioned(
                  left: w * 0.056,
                  right: w * 0.056,
                  top: h * 0.125,
                  bottom: h * 0.035,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Column(
                      key: const Key('capital_palace_sheet_root'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[

              if (ui.feedbackMessage != null || ui.errorMessage != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8),
                  child: KomPanelCard(
                    borderColor: ui.errorMessage != null
                        ? AppColors.statusDanger
                        : AppColors.statusSuccess,
                    padding: AppSpacing.compactPadding,
                    child: Text(
                      ui.errorMessage ?? ui.feedbackMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: ui.errorMessage != null
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                    ),
                  ),
                ),

              // 1. Server King & Capital War Status
              KomPanelCard(
                key: const Key('capital_king_banner'),
                borderColor: AppColors.goldPrimary,
                startAccentColor: AppColors.goldBright,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      snap.kingName != null
                          ? (isArabic
                              ? 'ملك السيرفر الحالي: ${snap.kingName} [${snap.kingAllianceTag ?? ''}]'
                              : 'Current Server King: ${snap.kingName} [${snap.kingAllianceTag ?? ''}]')
                          : (isArabic
                              ? 'العرش شاغر — لم يُتوج ملك السيرفر بعد'
                              : 'Throne Vacant — No Server King Crowned Yet'),
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      snap.warActive
                          ? (isArabic
                              ? 'حرب العاصمة الأسبوعية مشتعلة الآن!'
                              : 'Weekly Capital War is ACTIVE NOW!')
                          : (isArabic
                              ? 'تُقام حرب العاصمة أسبوعياً؛ التحالف الأطول سيطرة يتوّج قائده ملكاً للسيرفر.'
                              : 'Capital War runs weekly; the longest-occupying alliance crowns its leader Server King.'),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        if (!snap.warActive)
                          KomPrimaryButton(
                            key: const Key('trigger_capital_war_button'),
                            label: isArabic
                                ? 'إطلاق حرب العاصمة'
                                : 'Start Capital War',
                            icon: LucideIcons.swords,
                            onPressed: ui.isMutating
                                ? null
                                : () => ref
                                    .read(capitalControllerProvider.notifier)
                                    .triggerCapitalWar(),
                          )
                        else ...<Widget>[
                          KomPrimaryButton(
                            key: const Key('occupy_capital_button'),
                            label: isArabic
                                ? 'تسجيل سيطرة تحالفي'
                                : 'Claim Occupation',
                            icon: LucideIcons.flag,
                            onPressed: ui.isMutating
                                ? null
                                : () => ref
                                    .read(capitalControllerProvider.notifier)
                                    .occupyCheckpoint(),
                          ),
                          KomSecondaryButton(
                            key: const Key('finalize_capital_war_button'),
                            label: isArabic
                                ? 'حسم الحرب وتتويج الملك'
                                : 'Finalize & Crown King',
                            icon: LucideIcons.crown,
                            onPressed: ui.isMutating
                                ? null
                                : () => ref
                                    .read(capitalControllerProvider.notifier)
                                    .finalizeWar(),
                          ),
                        ],
                      ],
                    ),
                    if (snap.occupationLeaderboard.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      for (final CapitalOccupationEntry e
                          in snap.occupationLeaderboard)
                        Text(
                          '[${e.allianceTag}] ${e.allianceName} — ${e.occupiedSeconds}s',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.neonTechAccent,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 2. Server Decrees (مخطوطات السيرفر)
              KomPanelCard(
                key: const Key('capital_decrees_card'),
                borderColor: AppColors.neonTechAccent,
                startAccentColor: AppColors.neonTechAccent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'مخطوطة السيرفر النشطة: ${snap.activeDecree.label(isArabic: true)}'
                          : 'Active Server Decree: ${snap.activeDecree.label(isArabic: false)}',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      snap.activeDecree.effectSummary(isArabic: isArabic),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.statusSuccess,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <ServerDecree>[
                        ServerDecree.devDecree,
                        ServerDecree.warDecree,
                        ServerDecree.prosperityDecree,
                      ].map((ServerDecree d) {
                        final bool active = snap.activeDecree == d;
                        return KomSecondaryButton(
                          key: Key('decree_${d.key}'),
                          label: d.label(isArabic: isArabic),
                          onPressed: (!ui.isMutating && isKing && !active)
                              ? () => ref
                                  .read(capitalControllerProvider.notifier)
                                  .activateDecree(d)
                              : null,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 3. Royal Titles (المناصب الملكية)
              KomPanelCard(
                key: const Key('capital_royal_titles_card'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic ? 'المناصب الملكية' : 'Royal Appointments',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final RoyalTitleSlot slot in snap.royalTitles)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 6),
                        child: Container(
                          padding: const EdgeInsetsDirectional.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.bgCityGround,
                            borderRadius: AppRadii.chipRadius,
                            border: Border.all(
                              color: AppColors.borderGoldDark
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      isArabic ? slot.titleAr : slot.titleEn,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                    Text(
                                      isArabic
                                          ? slot.buffSummaryAr
                                          : slot.buffSummaryEn,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.statusSuccess,
                                      ),
                                    ),
                                    Text(
                                      slot.holderName != null &&
                                              slot.holderName!.isNotEmpty
                                          ? (isArabic
                                              ? 'المعيّن: ${slot.holderName}'
                                              : 'Holder: ${slot.holderName}')
                                          : (isArabic ? 'شاغر' : 'Vacant'),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isKing)
                                KomSecondaryButton(
                                  key: Key('appoint_${slot.titleKey}'),
                                  label: isArabic ? 'تعيين' : 'Appoint',
                                  onPressed: ui.isMutating
                                      ? null
                                      : () => _showAppointDialog(
                                            context,
                                            slot: slot,
                                            isArabic: isArabic,
                                          ),
                                ),
                            ],
                          ),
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
          );
        },
      ),
    );
  }
}
