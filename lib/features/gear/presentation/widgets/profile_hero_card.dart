import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileHeroCard extends StatelessWidget {
  const ProfileHeroCard({
    required this.profile,
    required this.isArabic,
    required this.onCustomizeTap,
    this.hqLevelOverride,
    super.key,
  });

  final PlayerProfile profile;
  final bool isArabic;
  final VoidCallback onCustomizeTap;
  final int? hqLevelOverride;

  Future<void> _copyAccountCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: profile.accountCode));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم نسخ رقم الحساب: ${profile.accountCode}'
                : 'Copied account code: ${profile.accountCode}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(profile.avatarId);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final ProfileFrameOption frame = GearCatalog.frameByKey(profile.frameKey);

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF152033), Color(0xFF0B111C)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: frame.borderColor.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: frame.glowColor.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.bgCityGround,
                  border: Border.all(color: frame.borderColor, width: 2.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: frame.glowColor.withValues(alpha: 0.3),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.hudPanelElevated,
                    ),
                    child: Image.asset(
                      avatar.assetPath ?? GameAssets.hudExecAvatar,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (
                        BuildContext _,
                        Object _,
                        StackTrace? _,
                      ) =>
                          Icon(
                        avatar.icon,
                        size: 34,
                        color: avatar.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: frame.borderColor.withValues(alpha: 0.18),
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(
                          color: frame.borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        isArabic ? title.labelAr : title.labelEn,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.displayName,
                      style: textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            profile.accountCode,
                            style: AppTypography.tabular(
                              textTheme.labelMedium!.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: isArabic
                              ? 'نسخ رقم الحساب'
                              : 'Copy Account Code',
                          onPressed: () => _copyAccountCode(context),
                          icon: const Icon(LucideIcons.copy, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _ProfileStatTile(
                  icon: LucideIcons.shield,
                  iconColor: AppColors.goldPrimary,
                  label: isArabic ? 'القوة التنفيذية' : 'Executive Power',
                  value: NumberFormatter.full(profile.powerScore),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _ProfileStatTile(
                  icon: LucideIcons.crown,
                  iconColor: AppColors.neonTechAccent,
                  label: isArabic ? 'الشركة الأم' : 'Parent HQ',
                  value: isArabic
                      ? 'المستوى ${hqLevelOverride ?? profile.hqLevel}'
                      : 'Level ${hqLevelOverride ?? profile.hqLevel}',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Showcase Medal Badges Strip
          Container(
            key: const Key('profile_medals_strip'),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgCityGround,
              borderRadius: AppRadii.chipRadius,
              border: Border.all(
                color: AppColors.borderGoldDark.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.award,
                  size: 14,
                  color: AppColors.goldBright,
                ),
                const SizedBox(width: 6),
                Text(
                  isArabic ? 'الأوسمة' : 'Medals',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <({String key, bool earned})>[
                      (key: 'medal_founder', earned: (hqLevelOverride ?? profile.hqLevel) >= 30),
                      (key: 'medal_superpower', earned: profile.powerScore >= 50000),
                      (key: 'medal_treasury', earned: profile.cash >= 1000000),
                      (key: 'medal_builder', earned: (hqLevelOverride ?? profile.hqLevel) >= 15),
                    ].map((({String key, bool earned}) m) {
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(start: 4),
                        child: Opacity(
                          opacity: m.earned ? 1.0 : 0.35,
                          child: Image.asset(
                            GameAssets.medalAsset(m.key),
                            width: 22,
                            height: 22,
                            fit: BoxFit.contain,
                            errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                                Icon(
                              LucideIcons.medal,
                              size: 16,
                              color: m.earned
                                  ? AppColors.goldBright
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KomSecondaryButton(
            key: const Key('customize_profile_button'),
            label: isArabic
                ? 'تخصيص الصورة واللقب والإطار'
                : 'Customize Avatar, Title & Frame',
            icon: LucideIcons.slidersHorizontal,
            isExpanded: true,
            onPressed: onCustomizeTap,
          ),
        ],
      ),
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  const _ProfileStatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.bgCityGround,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: AppColors.borderGoldDark.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: AppTypography.tabular(
                    textTheme.labelLarge!.copyWith(color: iconColor),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
