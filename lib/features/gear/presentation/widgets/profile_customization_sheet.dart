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

  @override
  void initState() {
    super.initState();
    _selectedAvatar = widget.profile.avatarId;
    _selectedTitle = widget.profile.titleKey;
    _selectedFrame = widget.profile.frameKey;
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
                isArabic ? 'الصورة الرمزية' : 'Avatar',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: GearCatalog.avatarOptions.map((ProfileAvatarOption opt) {
                  final bool selected = _selectedAvatar == opt.id;
                  return InkWell(
                    key: Key('avatar_option_${opt.id}'),
                    onTap: () => setState(() => _selectedAvatar = opt.id),
                    borderRadius: AppRadii.cardRadius,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? opt.accentColor.withValues(alpha: 0.18)
                            : AppColors.bgCityGround,
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(
                          color: selected
                              ? opt.accentColor
                              : AppColors.borderGoldDark.withValues(alpha: 0.45),
                          width: selected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ClipOval(
                            child: Image.asset(
                              opt.assetPath ?? GameAssets.hudExecAvatar,
                              width: 22,
                              height: 22,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (
                                BuildContext _,
                                Object _,
                                StackTrace? _,
                              ) =>
                                  Icon(
                                opt.icon,
                                size: 18,
                                color: opt.accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            isArabic ? opt.labelAr : opt.labelEn,
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.textPrimary,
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
