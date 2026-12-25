import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/auth/presentation/widgets/account_security_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileMedalsView extends StatelessWidget {
  const ProfileMedalsView({
    required this.profile,
    required this.hqLevel,
    required this.buildings,
    required this.gearItems,
    required this.isArabic,
    super.key,
  });

  final PlayerProfile profile;
  final int hqLevel;
  final List<PlayerBuilding> buildings;
  final List<ExecutiveGearItem> gearItems;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final int equippedCount =
        gearItems.where((ExecutiveGearItem e) => e.isEquipped).length;
    int totalGearLevels = 0;
    for (final ExecutiveGearItem item in gearItems) {
      totalGearLevels += item.level;
    }

    final List<
        ({
          String key,
          String titleAr,
          String titleEn,
          String descAr,
          String descEn,
          int current,
          int target,
          IconData icon,
          Color color,
        })> medals = <({
      String key,
      String titleAr,
      String titleEn,
      String descAr,
      String descEn,
      int current,
      int target,
      IconData icon,
      Color color,
    })>[
      (
        key: 'medal_founder',
        titleAr: 'وسام مؤسس الإمبراطورية',
        titleEn: 'Empire Founder',
        descAr: 'الوصول بمقر الشركة الأم للمستوى 30',
        descEn: 'Upgrade Parent HQ to Lv.30',
        current: hqLevel,
        target: 30,
        icon: LucideIcons.crown,
        color: AppColors.goldBright,
      ),
      (
        key: 'medal_builder',
        titleAr: 'وسام باني المتروبوليس',
        titleEn: 'Metropolis Builder',
        descAr: 'تشييد جميع منشآت المدينة',
        descEn: 'Construct 26 city facilities',
        current: buildings.length,
        target: 26,
        icon: LucideIcons.building2,
        color: AppColors.statusSuccess,
      ),
      (
        key: 'medal_gear',
        titleAr: 'وسام سيد العتاد',
        titleEn: 'Gear Commander',
        descAr: 'تجهيز 6 خانات عتاد تنفيذي',
        descEn: 'Equip 6 Executive Gear slots',
        current: equippedCount,
        target: 6,
        icon: LucideIcons.shield,
        color: AppColors.neonTechAccent,
      ),
      (
        key: 'medal_craftsman',
        titleAr: 'وسام الصانع الملكي',
        titleEn: 'Master Craftsman',
        descAr: 'وصول مجموع مستويات العتاد إلى 60',
        descEn: 'Reach 60 total gear upgrade levels',
        current: totalGearLevels,
        target: 60,
        icon: LucideIcons.wrench,
        color: AppColors.goldPrimary,
      ),
      (
        key: 'medal_superpower',
        titleAr: 'وسام عملاق القوة',
        titleEn: 'Imperial Superpower',
        descAr: 'بلوغ 50,000 نقطة قوة شاملة',
        descEn: 'Reach 50,000 total Empire Power',
        current: profile.powerScore,
        target: 50000,
        icon: LucideIcons.flame,
        color: AppColors.statusDanger,
      ),
      (
        key: 'medal_treasury',
        titleAr: 'وسام خزينة المليونير',
        titleEn: 'Treasury Tycoon',
        descAr: 'جمع مليون كاش في الخزينة',
        descEn: 'Hold 1,000,000 Cash in Treasury',
        current: profile.cash,
        target: 1000000,
        icon: LucideIcons.banknote,
        color: AppColors.statusInfo,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: medals.map((m) {
        final double progress = (m.current / m.target).clamp(0.0, 1.0);
        final bool earned = m.current >= m.target;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8),
          child: Container(
            key: Key(m.key),
            padding: const EdgeInsetsDirectional.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: <Color>[
                  earned
                      ? m.color.withValues(alpha: 0.16)
                      : AppColors.hudPanelDark,
                  AppColors.bgNightSky,
                ],
              ),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: earned
                    ? m.color
                    : AppColors.borderGoldDark.withValues(alpha: 0.45),
                width: earned ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: m.color.withValues(alpha: earned ? 0.24 : 0.10),
                    border: Border.all(
                      color: m.color.withValues(alpha: earned ? 0.95 : 0.45),
                      width: 1.4,
                    ),
                    boxShadow: earned
                        ? <BoxShadow>[
                            BoxShadow(
                              color: m.color.withValues(alpha: 0.30),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: ClipOval(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Opacity(
                        opacity: earned ? 1.0 : 0.42,
                        child: Image.asset(
                          GameAssets.medalAsset(m.key),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder:
                              (BuildContext _, Object _, StackTrace? _) => Icon(
                            m.icon,
                            size: 22,
                            color: m.color,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              isArabic ? m.titleAr : m.titleEn,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: earned
                                        ? m.color
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: (earned
                                      ? AppColors.statusSuccess
                                      : AppColors.bgCityGround)
                                  .withValues(alpha: 0.22),
                              borderRadius: AppRadii.pillRadius,
                            ),
                            child: Text(
                              earned
                                  ? (isArabic ? 'مكتمل ✓' : 'Earned ✓')
                                  : '${NumberFormatter.compact(m.current)} / ${NumberFormatter.compact(m.target)}',
                              style: AppTypography.tabular(
                                Theme.of(context).textTheme.labelSmall!.copyWith(
                                      color: earned
                                          ? AppColors.statusSuccess
                                          : AppColors.goldBright,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isArabic ? m.descAr : m.descEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: AppRadii.pillRadius,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: AppColors.bgNightSky,
                          valueColor: AlwaysStoppedAnimation<Color>(m.color),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class ProfileLookAndSettingsView extends ConsumerWidget {
  const ProfileLookAndSettingsView({
    required this.profile,
    required this.isArabic,
    required this.onCustomizeTap,
    required this.onOpenCityDetailsTap,
    super.key,
  });

  final PlayerProfile profile;
  final bool isArabic;
  final VoidCallback onCustomizeTap;
  final VoidCallback onOpenCityDetailsTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ProfileAvatarOption avatar = GearCatalog.avatarById(profile.avatarId);
    final ProfileTitleOption title = GearCatalog.titleByKey(profile.titleKey);
    final ProfileFrameOption frame = GearCatalog.frameByKey(profile.frameKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'الهوية والمظهر الملكي' : 'Royal Appearance & Titles',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              _infoRow(
                context,
                icon: avatar.icon,
                assetPath: avatar.assetPath,
                color: avatar.accentColor,
                label: isArabic ? 'الشخصية المختارة' : 'Active Avatar',
                value: isArabic ? avatar.labelAr : avatar.labelEn,
              ),
              _infoRow(
                context,
                icon: LucideIcons.award,
                color: AppColors.goldBright,
                label: isArabic ? 'اللقب النشط' : 'Active Title',
                value: isArabic ? title.labelAr : title.labelEn,
              ),
              _infoRow(
                context,
                icon: LucideIcons.frame,
                color: frame.borderColor,
                label: isArabic ? 'الإطار' : 'Portrait Frame',
                value: isArabic ? frame.labelAr : frame.labelEn,
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('customize_appearance_tab_button'),
                label: isArabic
                    ? 'فتح نافذة التخصيص الكاملة'
                    : 'Open Customization',
                icon: LucideIcons.sparkles,
                isExpanded: true,
                onPressed: onCustomizeTap,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.barChart3,
                size: 18,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'تفاصيل المدينة والقوة' : 'Commander & City Info',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              KomSecondaryButton(
                key: const Key('profile_settings_city_details_button'),
                label: isArabic ? 'عرض الإحصائيات' : 'View Stats',
                onPressed: onOpenCityDetailsTap,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.gift,
                size: 18,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic
                      ? 'كود الهدايا ودعوة الأصدقاء'
                      : 'Gift & Referral Code',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              KomSecondaryButton(
                key: const Key('profile_settings_referrals_button'),
                label: isArabic ? 'فتح' : 'Open',
                onPressed: () {
                  SoundService.play(KomSfx.click);
                  GoRouter.maybeOf(context)?.push('/referrals');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.languages,
                size: 18,
                color: AppColors.neonTechAccent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'لغة الواجهة' : 'Display Language',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              KomSecondaryButton(
                key: const Key('profile_toggle_locale_button'),
                label: isArabic ? 'English' : 'العربية',
                onPressed: () {
                  SoundService.play(KomSfx.click);
                  ref.read(localeProvider.notifier).state = isArabic
                      ? AppConstants.englishLocale
                      : AppConstants.arabicLocale;
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          key: const Key('profile_sfx_toggle_card'),
          child: Row(
            children: <Widget>[
              Icon(
                ref.watch(soundEnabledProvider)
                    ? LucideIcons.volume2
                    : LucideIcons.volumeX,
                size: 18,
                color: ref.watch(soundEnabledProvider)
                    ? AppColors.goldBright
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic ? 'المؤثرات الصوتية' : 'Sound Effects',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      ref.watch(soundEnabledProvider)
                          ? (isArabic ? 'مفعّلة' : 'Enabled')
                          : (isArabic ? 'صامت' : 'Muted'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                key: const Key('profile_sfx_switch'),
                value: ref.watch(soundEnabledProvider),
                activeThumbColor: AppColors.goldBright,
                onChanged: (bool value) async {
                  await ref
                      .read(soundEnabledProvider.notifier)
                      .setSfxEnabled(value);
                  if (value) {
                    SoundService.play(KomSfx.click);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        AccountSecurityCard(isArabic: isArabic),
      ],
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    String? assetPath,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          if (assetPath != null)
            ClipOval(
              child: Image.asset(
                assetPath,
                width: 18,
                height: 18,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    Icon(icon, size: 15, color: color),
              ),
            )
          else
            Icon(icon, size: 15, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          Text(
            value,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelMedium!.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
