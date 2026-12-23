import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/widgets/player_name_dialog.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileCustomizationSheet extends ConsumerStatefulWidget {
  const ProfileCustomizationSheet({
    required this.profile,
    this.hqLevelOverride,
    super.key,
  });

  final PlayerProfile profile;
  final int? hqLevelOverride;

  static Future<void> show(
    BuildContext context, {
    required PlayerProfile profile,
    int? hqLevelOverride,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => ProfileCustomizationSheet(
        profile: profile,
        hqLevelOverride: hqLevelOverride,
      ),
    );
  }

  @override
  ConsumerState<ProfileCustomizationSheet> createState() =>
      _ProfileCustomizationSheetState();
}

class _ProfileCustomizationSheetState
    extends ConsumerState<ProfileCustomizationSheet> {
  late String _selectedAvatar;
  late String _selectedTitle;
  late String _selectedFrame;

  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  void initState() {
    super.initState();
    _selectedAvatar = widget.profile.avatarId;
    _selectedTitle = widget.profile.titleKey;
    _selectedFrame = widget.profile.frameKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final HeroesState heroState = ref.read(heroControllerProvider);
      if (heroState.heroes.isEmpty && !heroState.isLoading) {
        ref.read(heroControllerProvider.notifier).initializeHeroes();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final GearState gearState = ref.watch(gearControllerProvider);
    final PlayerProfile liveProfile = gearState.profile ?? widget.profile;
    final int nameCost = liveProfile.nextNameChangeBullionCost;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int hqLevel = math.max(
      widget.hqLevelOverride ?? widget.profile.hqLevel,
      gearState.profile?.hqLevel ?? widget.profile.hqLevel,
    );

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.slidersHorizontal,
                    color: AppColors.goldBright,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'تخصيص البروفايل التنفيذي'
                          : 'Customize Executive Profile',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic ? 'اسم اللاعب / القائد' : 'Player / Commander Name',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: AppColors.borderGoldDark,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.userRound,
                      size: 18,
                      color: AppColors.goldBright,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            liveProfile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            nameCost == 0
                                ? (isArabic
                                    ? 'الاختيار الأول مجاني'
                                    : 'First choice is FREE')
                                : (isArabic
                                    ? 'تغيير الاسم يكلف $nameCost سبيكة ذهبية'
                                    : 'Rename costs $nameCost Bullion'),
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: nameCost == 0
                                    ? AppColors.statusSuccess
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KomSecondaryButton(
                      key: const Key('customize_edit_name_button'),
                      label: isArabic ? 'تعديل' : 'Edit',
                      icon: LucideIcons.pencil,
                      onPressed: () {
                        PlayerNameDialog.show(
                          context,
                          profile: liveProfile,
                          isMandatoryOnboarding: false,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic
                    ? 'تغيير الصورة الرمزية (القادة والأبطال)'
                    : 'Change Avatar (Commanders & Heroes)',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              Builder(
                builder: (BuildContext context) {
                  final HeroesState heroState =
                      ref.watch(heroControllerProvider);
                  final Set<String> unlockedHeroKeys = heroState.heroes
                      .map((PlayerHero h) => h.heroKey.toLowerCase())
                      .toSet();

                  final List<({ProfileAvatarOption opt, bool unlocked})> items =
                      <({ProfileAvatarOption opt, bool unlocked})>[
                    for (final ProfileAvatarOption opt
                        in GearCatalog.avatarOptions)
                      (opt: opt, unlocked: true),
                    for (final HeroDefinition hero in HeroCatalog.heroes)
                      if (unlockedHeroKeys.contains(hero.heroKey.toLowerCase()))
                        (
                          opt: GearCatalog.avatarById(hero.heroKey),
                          unlocked: true,
                        ),
                    for (final HeroDefinition hero in HeroCatalog.heroes)
                      if (!unlockedHeroKeys
                          .contains(hero.heroKey.toLowerCase()))
                        (
                          opt: GearCatalog.avatarById(hero.heroKey),
                          unlocked: false,
                        ),
                  ];

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: items.length,
                    itemBuilder: (BuildContext context, int index) {
                      final ({ProfileAvatarOption opt, bool unlocked}) entry =
                          items[index];
                      final ProfileAvatarOption opt = entry.opt;
                      final bool unlocked = entry.unlocked;
                      final bool selected =
                          _selectedAvatar.toLowerCase() == opt.id.toLowerCase();

                      return InkWell(
                        key: Key('avatar_option_${opt.id}'),
                        onTap: () {
                          if (!unlocked) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isArabic
                                        ? 'افتح البطل (${opt.labelAr}) من بوابة الاستدعاء لاستخدام صورته.'
                                        : 'Recruit ${opt.labelEn} first to unlock this avatar.',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            return;
                          }
                          setState(() => _selectedAvatar = opt.id);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: selected
                                  ? AppColors.goldBright
                                  : unlocked
                                      ? AppColors.borderGoldDark
                                          .withValues(alpha: 0.55)
                                      : Colors.white12,
                              width: selected ? 2.0 : 1.0,
                            ),
                            boxShadow: selected
                                ? <BoxShadow>[
                                    BoxShadow(
                                      color: AppColors.goldBright
                                          .withValues(alpha: 0.48),
                                      blurRadius: 10,
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.5),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                ColorFiltered(
                                  colorFilter: unlocked
                                      ? const ColorFilter.mode(
                                          Colors.transparent,
                                          BlendMode.dst,
                                        )
                                      : _grayscaleFilter,
                                  child: Opacity(
                                    opacity: unlocked ? 1.0 : 0.58,
                                    child: Image.asset(
                                      opt.assetPath ?? GameAssets.hudExecAvatar,
                                      fit: BoxFit.cover,
                                      alignment: Alignment.topCenter,
                                      filterQuality: FilterQuality.medium,
                                      errorBuilder: (
                                        BuildContext _,
                                        Object _,
                                        StackTrace? _,
                                      ) =>
                                          ColoredBox(
                                        color: AppColors.bgCityGround,
                                        child: Icon(
                                          opt.icon,
                                          size: 22,
                                          color: opt.accentColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (!unlocked)
                                  Positioned(
                                    top: 3,
                                    right: 3,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.72),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.lock,
                                        size: 10,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ),
                                if (selected)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                        horizontal: 2,
                                      ),
                                      color: const Color(0xCC1A1305),
                                      child: Text(
                                        isArabic ? 'قيد الاستخدام' : 'In Use',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFFFFE59A),
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic ? 'اللقب' : 'Title',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: GearCatalog.titleOptions.map((ProfileTitleOption opt) {
                  final bool unlocked = hqLevel >= opt.requiredHqLevel;
                  final bool selected = _selectedTitle == opt.key;
                  return InkWell(
                    key: Key('title_option_${opt.key}'),
                    onTap: unlocked
                        ? () => setState(() => _selectedTitle = opt.key)
                        : null,
                    borderRadius: AppRadii.cardRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.goldPrimary.withValues(alpha: 0.2)
                            : AppColors.bgCityGround,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(
                          color: !unlocked
                              ? AppColors.textSecondary.withValues(alpha: 0.3)
                              : (selected
                                  ? AppColors.goldBright
                                  : AppColors.borderGoldDark.withValues(
                                      alpha: 0.5,
                                    )),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (!unlocked) ...<Widget>[
                            const Icon(
                              LucideIcons.lock,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            unlocked
                                ? (isArabic ? opt.labelAr : opt.labelEn)
                                : '${isArabic ? opt.labelAr : opt.labelEn} (${isArabic ? 'مقر' : 'HQ'} ${opt.requiredHqLevel})',
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: unlocked
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic ? 'الإطار' : 'Frame',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: GearCatalog.frameOptions.map((ProfileFrameOption opt) {
                  final bool unlocked = hqLevel >= opt.requiredHqLevel;
                  final bool selected = _selectedFrame == opt.key;
                  return InkWell(
                    key: Key('frame_option_${opt.key}'),
                    onTap: unlocked
                        ? () => setState(() => _selectedFrame = opt.key)
                        : null,
                    borderRadius: AppRadii.cardRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? opt.borderColor.withValues(alpha: 0.2)
                            : AppColors.bgCityGround,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(
                          color: !unlocked
                              ? AppColors.textSecondary.withValues(alpha: 0.3)
                              : opt.borderColor,
                          width: selected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (!unlocked) ...<Widget>[
                            const Icon(
                              LucideIcons.lock,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            unlocked
                                ? (isArabic ? opt.labelAr : opt.labelEn)
                                : '${isArabic ? opt.labelAr : opt.labelEn} (${isArabic ? 'مقر' : 'HQ'} ${opt.requiredHqLevel})',
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: unlocked
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              KomPrimaryButton(
                key: const Key('save_profile_cosmetics_button'),
                label: gearState.isMutating
                    ? (isArabic ? 'جارٍ الحفظ...' : 'Saving...')
                    : (isArabic ? 'حفظ التخصيص' : 'Save Customization'),
                icon: gearState.isMutating ? null : LucideIcons.circleCheck,
                isExpanded: true,
                onPressed: gearState.isMutating
                    ? null
                    : () async {
                        final bool ok = await ref
                            .read(gearControllerProvider.notifier)
                            .updateCosmetics(
                              avatarId: _selectedAvatar,
                              titleKey: _selectedTitle,
                              frameKey: _selectedFrame,
                            );
                        if (ok && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
