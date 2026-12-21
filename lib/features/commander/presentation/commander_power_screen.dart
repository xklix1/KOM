import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_vault_scaffold.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/commander/data/commander_repository.dart';
import 'package:kom/features/commander/domain/commander_city_details.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/gear/presentation/widgets/player_name_dialog.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CommanderPowerScreen extends ConsumerWidget {
  const CommanderPowerScreen({super.key});

  String _formatPctFromBps(int bps, {bool showPlus = true}) {
    final double pct = bps / 100.0;
    final String body = pct == pct.roundToDouble()
        ? '${pct.toInt()}%'
        : '${pct.toStringAsFixed(1)}%';
    return showPlus && bps > 0 ? '+$body' : body;
  }

  void _openUpgradeShortcutsDialog(
    BuildContext context, {
    required bool isArabic,
  }) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.cardLargeRadius,
            side: BorderSide(color: AppColors.goldPrimary, width: 1.4),
          ),
          title: Row(
            children: <Widget>[
              const Icon(LucideIcons.trendingUp, color: AppColors.goldBright),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isArabic ? 'ترقية قوة الإمبراطورية' : 'Boost Empire Power',
                  style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ShortcutTile(
                icon: LucideIcons.building2,
                color: AppColors.goldBright,
                title: isArabic ? 'تطوير المنشآت والثكنات' : 'Upgrade City Buildings',
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  context.go('/home');
                },
              ),
              const SizedBox(height: 8),
              _ShortcutTile(
                icon: LucideIcons.shield,
                color: AppColors.neonTechAccent,
                title: isArabic ? 'ترقية العتاد والكريستال' : 'Commander Gear & Crystals',
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  context.push('/profile-gear');
                },
              ),
              const SizedBox(height: 8),
              _ShortcutTile(
                icon: LucideIcons.users,
                color: AppColors.statusSuccess,
                title: isArabic ? 'تدريب وتطوير الأبطال' : 'Train & Promote Heroes',
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  context.push('/heroes');
                },
              ),
              const SizedBox(height: 8),
              _ShortcutTile(
                icon: LucideIcons.cpu,
                color: AppColors.statusInfo,
                title: isArabic ? 'أبحاث مركز العلوم' : 'Science Center Research',
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  context.push('/research-hub');
                },
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'إغلاق' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final HqState hqState = ref.watch(hqControllerProvider);
    final GearState gearState = ref.watch(gearControllerProvider);
    final BootState bootState = ref.watch(bootControllerProvider);
    final PlayerProfile? profile =
        hqState.profile ?? gearState.profile ?? bootState.playerProfile;
    final AsyncValue<CommanderCityDetails> detailsAsync =
        ref.watch(commanderCityDetailsProvider);

    return AaaVaultScaffold(
      title: isArabic ? 'معلومات الأمير والمدينة' : 'Commander & City Info',
      leadingActions: <Widget>[
        IconButton(
          tooltip: isArabic ? 'تحديث' : 'Refresh',
          onPressed: () => ref.invalidate(commanderCityDetailsProvider),
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 18,
            color: Color(0xFFFFE59A),
          ),
        ),
      ],
      child: KomResponsiveBody(
            child: detailsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object err, StackTrace _) => Center(
                child: Padding(
                  padding: AppSpacing.pagePadding,
                  child: Text('$err'),
                ),
              ),
              data: (CommanderCityDetails d) {
                final String displayName =
                    (profile?.displayName.isNotEmpty ?? false)
                        ? profile!.displayName
                        : (isArabic ? 'قائد الإمبراطورية' : 'Commander');
                final String allianceText =
                    (d.allianceName != null && d.allianceName!.isNotEmpty)
                        ? '[${d.allianceTag ?? 'ALLY'}] ${d.allianceName}'
                        : (isArabic ? 'لم تنضم لحلف بعد' : 'No Alliance');
                final ProfileAvatarOption avatar =
                    GearCatalog.avatarById(profile?.avatarId ?? 'exec_gold');

                return SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // 1. Conquerors Royal Summary Card (Image 3 header)
                      Container(
                        padding: const EdgeInsetsDirectional.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              Color(0xFF1E293B),
                              Color(0xFF0F172A),
                            ],
                          ),
                          borderRadius: AppRadii.cardLargeRadius,
                          border: Border.all(
                            color: AppColors.goldPrimary.withValues(alpha: 0.7),
                            width: 1.3,
                          ),
                        ),
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    borderRadius: AppRadii.cardRadius,
                                    border: Border.all(
                                      color: AppColors.goldBright,
                                      width: 2,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(7),
                                    child: Image.asset(
                                      avatar.assetPath ??
                                          GameAssets.hudExecAvatar,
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
                                        size: 32,
                                        color: avatar.accentColor,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text(
                                              displayName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.titleMedium
                                                  ?.copyWith(
                                                color: AppColors.goldBright,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (profile != null) ...<Widget>[
                                            const SizedBox(width: 4),
                                            InkWell(
                                              onTap: () => unawaited(
                                                PlayerNameDialog.show(
                                                  context,
                                                  profile: profile,
                                                  isMandatoryOnboarding: profile
                                                      .needsInitialNameSelection,
                                                ),
                                              ),
                                              child: const Padding(
                                                padding: EdgeInsetsDirectional.all(4),
                                                child: Icon(
                                                  LucideIcons.pencil,
                                                  size: 14,
                                                  color: AppColors.goldBright,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        allianceText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: <Widget>[
                                          const Icon(
                                            LucideIcons.swords,
                                            size: 14,
                                            color: AppColors.goldBright,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              '${isArabic ? 'قوة القتال:' : 'Power:'} ${NumberFormatter.full(d.powerScore)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.tabular(
                                                textTheme.labelMedium!.copyWith(
                                                  color: AppColors.textPrimary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Divider(height: 1, color: Colors.white12),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _MiniInfoBadge(
                                    icon: LucideIcons.skull,
                                    color: AppColors.statusDanger,
                                    label: isArabic ? 'القتلى' : 'Kills',
                                    value: NumberFormatter.full(d.killsTotal),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _MiniInfoBadge(
                                    icon: LucideIcons.crown,
                                    color: AppColors.goldBright,
                                    label: isArabic ? 'المملكة' : 'Kingdom',
                                    value: '#1 · ${d.allianceRole ?? (isArabic ? 'قائد' : 'Lord')}',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 2. Troops Inside Citadel
                      _SectionBanner(
                        title: isArabic
                            ? 'الجنود داخل القلعة (${NumberFormatter.compact(d.totalInCitadel)})'
                            : 'Troops Inside Citadel (${NumberFormatter.compact(d.totalInCitadel)})',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.bgNightSky,
                                borderRadius: AppRadii.chipRadius,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      isArabic
                                          ? 'خارج المدينة / في مسيرة: ${NumberFormatter.compact(d.marchingCount)}'
                                          : 'Marching Out: ${NumberFormatter.compact(d.marchingCount)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.tabular(
                                        textTheme.labelSmall!.copyWith(
                                          color: AppColors.neonTechAccent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      isArabic
                                          ? 'الجرحى بالمشفى: ${NumberFormatter.compact(d.woundedCount)}'
                                          : 'Wounded: ${NumberFormatter.compact(d.woundedCount)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: AppTypography.tabular(
                                        textTheme.labelSmall!.copyWith(
                                          color: AppColors.statusWarning,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _ClassCountTile(
                                    unitType: UnitType.infantry,
                                    count: d.infantryCount,
                                    isArabic: isArabic,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ClassCountTile(
                                    unitType: UnitType.snipers,
                                    count: d.snipersCount,
                                    isArabic: isArabic,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _ClassCountTile(
                                    unitType: UnitType.warMachines,
                                    count: d.warMachinesCount,
                                    isArabic: isArabic,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ClassCountTile(
                                    unitType: UnitType.cargo,
                                    count: d.cargoCount,
                                    isArabic: isArabic,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 3. Combat Power Breakdown
                      _SectionBanner(
                        title: isArabic ? 'قوة القتال' : 'Combat Power Breakdown',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: <Widget>[
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة القتال الشاملة'
                                  : 'Total Combat Power',
                              value: NumberFormatter.full(d.powerScore),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال الأمير'
                                  : 'Commander Power',
                              value: NumberFormatter.full(d.commanderPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال الأبطال الحالية'
                                  : 'Current Heroes Power',
                              value: NumberFormatter.full(d.heroesPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال الجنود في القلعة'
                                  : 'Troops Power',
                              value: NumberFormatter.full(d.troopsPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال المباني'
                                  : 'Buildings Power',
                              value: NumberFormatter.full(d.buildingsPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال العلوم والأبحاث'
                                  : 'Science Power',
                              value: NumberFormatter.full(d.sciencePower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال الأفخاخ'
                                  : 'Traps Power',
                              value: NumberFormatter.full(d.trapsPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'أقوى قوة قتال للمعدات'
                                  : 'Executive Gear Power',
                              value: NumberFormatter.full(d.gearPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'المشاريع الكبرى'
                                  : 'Mega Projects Power',
                              value: NumberFormatter.full(d.megaPower),
                              showDivider: false,
                            ),
                            const SizedBox(height: 10),
                            KomAccentButton(
                              key: const Key('commander_upgrade_power_button'),
                              label: isArabic ? 'ترقية القوة' : 'Upgrade Power',
                              icon: LucideIcons.trendingUp,
                              isExpanded: true,
                              onPressed: () => _openUpgradeShortcutsDialog(
                                context,
                                isArabic: isArabic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 4. Battle Record
                      _SectionBanner(
                        title: isArabic ? 'حالة المعارك' : 'Battle Record',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: <Widget>[
                            _StatLineRow(
                              label: isArabic
                                  ? 'نقاط قتلى الأعداء'
                                  : 'Enemy Kills',
                              value: NumberFormatter.full(d.killsTotal),
                            ),
                            _StatLineRow(
                              label: isArabic ? 'عدد مرات الفوز' : 'Victories',
                              value: NumberFormatter.full(d.winsCount),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'عدد مرات التجسس'
                                  : 'Recon / Spy Runs',
                              value: NumberFormatter.full(d.spyCount),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'خسائر القوات'
                                  : 'Troop Losses',
                              value: NumberFormatter.full(d.lossesTotal),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'عدد الجرحى المعالجين'
                                  : 'Healed Troops',
                              value: NumberFormatter.full(d.healedTotal),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال البطل الأقوى'
                                  : 'Strongest Hero Power',
                              value: NumberFormatter.full(d.strongestHeroPower),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'قوة قتال الفرقة الأقوى'
                                  : 'Strongest Squad Power',
                              value: NumberFormatter.full(d.strongestSquadPower),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 5. Military Stats
                      _SectionBanner(
                        title: isArabic
                            ? 'الإحصائيات العسكرية'
                            : 'Military Statistics',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: <Widget>[
                            _StatLineRow(
                              label: isArabic
                                  ? 'العدد الكلي للقوات المسيرة'
                                  : 'Max Active Marches',
                              value: '${d.maxMarches}',
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'أقصى عدد أبطال للمسيرة'
                                  : 'Heroes Per March',
                              value: '${d.maxMarchHeroes}',
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'سرعة سير القوات'
                                  : 'March Speed Bonus',
                              value: _formatPctFromBps(d.marchSpeedBps),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'سرعة العودة للمقر'
                                  : 'Return Speed Bonus',
                              value: _formatPctFromBps(d.returnSpeedBps),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'سرعة استخراج الموارد'
                                  : 'Resource Gather Speed',
                              value: _formatPctFromBps(d.gatherSpeedBps),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'استهلاك الغذاء في الساعة'
                                  : 'Food Upkeep / Hour',
                              value:
                                  NumberFormatter.full(d.foodUpkeepPerHour),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 6. City Defense Information
                      _SectionBanner(
                        title: isArabic
                            ? 'معلومات الدفاع عن المدينة'
                            : 'City Defense Information',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: <Widget>[
                            _StatLineRow(
                              label: isArabic ? 'صلابة القلعة' : 'Wall Integrity',
                              value:
                                  '${NumberFormatter.full(d.wallHp)} (Lv.${d.wallLevel})',
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'استيعاب مركز الطوارئ'
                                  : 'Hospital Capacity',
                              value: NumberFormatter.full(d.hospitalCapacity),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'سرعة علاج الجرحى'
                                  : 'Heal Speed Bonus',
                              value: _formatPctFromBps(d.healSpeedBps),
                            ),
                            _StatLineRow(
                              label: isArabic
                                  ? 'سعة طاقة القائد'
                                  : 'Max Stamina',
                              value: '${d.staminaMax}',
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 7. Combat Class Attributes
                      _SectionBanner(
                        title: isArabic
                            ? 'الخصائص العسكرية التفصيلية'
                            : 'Detailed Combat Attributes',
                      ),
                      Container(
                        padding: const EdgeInsetsDirectional.all(10),
                        decoration: _sectionCardDecoration(),
                        child: Column(
                          children: UnitType.values.map((UnitType cls) {
                            final int atk = d.allAttackBps +
                                d.scienceBonuses.bps('${cls.key}_attack_bps');
                            final int def = d.allDefenseBps +
                                d.scienceBonuses.bps('${cls.key}_defense_bps');
                            final int hp = d.allVitalityBps +
                                d.scienceBonuses.bps('${cls.key}_hp_bps');
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(
                                bottom: 6,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(cls.icon, size: 15, color: cls.accentColor),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      cls.label(isArabic: isArabic),
                                      style: textTheme.labelMedium?.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: Text(
                                        'ATK ${_formatPctFromBps(atk)} · DEF ${_formatPctFromBps(def)} · HP ${_formatPctFromBps(hp)}',
                                        style: AppTypography.tabular(
                                          textTheme.labelSmall!.copyWith(
                                            color: AppColors.statusSuccess,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
    );
  }

  BoxDecoration _sectionCardDecoration() {
    return BoxDecoration(
      color: AppColors.hudPanelDark,
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(12),
        bottomRight: Radius.circular(12),
      ),
      border: Border.all(
        color: AppColors.borderGoldDark.withValues(alpha: 0.55),
      ),
    );
  }
}

class _SectionBanner extends StatelessWidget {
  const _SectionBanner({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 7),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF423620), Color(0xFF282113)],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: const Color(0xFFFDE68A),
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class _StatLineRow extends StatelessWidget {
  const _StatLineRow({
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                value,
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: Colors.white10),
      ],
    );
  }
}

class _ClassCountTile extends StatelessWidget {
  const _ClassCountTile({
    required this.unitType,
    required this.count,
    required this.isArabic,
  });

  final UnitType unitType;
  final int count;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bgNightSky,
        borderRadius: AppRadii.chipRadius,
        border: Border.all(
          color: unitType.accentColor.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(unitType.icon, size: 17, color: unitType.accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  unitType.label(isArabic: isArabic),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                Text(
                  NumberFormatter.compact(count),
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelLarge!.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniInfoBadge extends StatelessWidget {
  const _MiniInfoBadge({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$label: $value',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgNightSky,
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.chipRadius,
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
              Icon(LucideIcons.arrowUpRight, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
