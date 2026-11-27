import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/hq/domain/bullion_speedup.dart';
import 'package:kom/features/hq/presentation/widgets/bullion_speedup_dialog.dart';
import 'package:kom/features/space/application/space_controller.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SpaceMissionsTab extends StatefulWidget {
  const SpaceMissionsTab({
    required this.state,
    required this.controller,
    required this.serverNowUtc,
    super.key,
  });

  final SpaceState state;
  final SpaceController controller;
  final DateTime serverNowUtc;

  @override
  State<SpaceMissionsTab> createState() => _SpaceMissionsTabState();
}

class _SpaceMissionsTabState extends State<SpaceMissionsTab> {
  final Map<String, String> _selectedPlanetByCraft = <String, String>{};

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerSpaceStation station =
        widget.state.station ?? PlayerSpaceStation.empty(widget.state.userId);
    final List<PlayerSpacecraft> fleet = widget.state.fleet;
    final int activeCount =
        fleet.where((PlayerSpacecraft c) => c.isInMission).length;
    final int padsMax = station.launchPadsLevel;
    final int hangarCap = SpaceCalculator.hangarCapacity(station.launchPadsLevel);
    final int redPct = SpaceCalculator.effectiveDurationReductionPct(
      missionControlLevel: station.missionControlLevel,
      activeManagerKey: station.activeManagerKey,
    );
    final int yieldPct = SpaceCalculator.effectiveYieldBonusPct(
      refineryLevel: station.refineryLevel,
      activeManagerKey: station.activeManagerKey,
    );
    final int usedKg = SpaceCalculator.usedWarehouseKg(widget.state.inventory);
    final int capKg = SpaceCalculator.warehouseCapacityKg(station.warehouseLevel);

    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          borderColor: AppColors.neonTechAccent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  _StatBadge(
                    icon: LucideIcons.rocket,
                    label: isArabic
                        ? 'المنصات: $activeCount / $padsMax'
                        : 'Launch Pads: $activeCount / $padsMax',
                    color: AppColors.neonTechAccent,
                  ),
                  _StatBadge(
                    icon: LucideIcons.warehouse,
                    label: isArabic
                        ? 'الحظيرة: ${fleet.length} / $hangarCap'
                        : 'Hangar: ${fleet.length} / $hangarCap',
                    color: AppColors.goldBright,
                  ),
                  _StatBadge(
                    icon: LucideIcons.clock,
                    label: isArabic
                        ? 'تقليص الزمن: $redPct% (الحد 75%)'
                        : 'Time Cut: $redPct% (Max 75%)',
                    color: AppColors.statusInfo,
                  ),
                  _StatBadge(
                    icon: LucideIcons.sparkles,
                    label: isArabic
                        ? 'مكافأة الإنتاج: +$yieldPct%'
                        : 'Yield Bonus: +$yieldPct%',
                    color: AppColors.statusSuccess,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'مستودع الخامات: ${NumberFormatter.full(usedKg)} / ${NumberFormatter.full(capKg)} كجم'
                    : 'Ore Warehouse: ${NumberFormatter.full(usedKg)} / ${NumberFormatter.full(capKg)} kg',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: usedKg >= capKg
                        ? AppColors.statusDanger
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic ? 'الأسطول الفضائي والبعثات' : 'Space Fleet & Missions',
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final PlayerSpacecraft craft in fleet) ...<Widget>[
          _buildCraftCard(
            context,
            craft: craft,
            station: station,
            activeCount: activeCount,
            padsMax: padsMax,
            yieldPct: yieldPct,
            isArabic: isArabic,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic
              ? 'شراء مركبات جديدة (${fleet.length} / $hangarCap)'
              : 'Buy Spacecraft (${fleet.length} / $hangarCap)',
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final SpaceCraftConfig cfg in SpaceCatalog.crafts) ...<Widget>[
          KomPanelCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${cfg.localizedName(isArabic: isArabic)} (Tier ${cfg.tier})',
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        isArabic
                            ? 'الحمولة: ${NumberFormatter.full(cfg.payloadKg)} كجم | السعر: ${NumberFormatter.compact(cfg.purchaseCash)}'
                            : 'Payload: ${NumberFormatter.full(cfg.payloadKg)} kg | Price: ${NumberFormatter.compact(cfg.purchaseCash)}',
                        style: AppTypography.tabular(
                          textTheme.bodySmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                KomSecondaryButton(
                  key: Key('buy_spacecraft_${cfg.craftKey}'),
                  label: isArabic ? 'شراء' : 'Buy',
                  icon: LucideIcons.plus,
                  onPressed: widget.state.isSubmitting || fleet.length >= hangarCap
                      ? null
                      : () => widget.controller.buySpacecraft(cfg.craftKey),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }

  Widget _buildCraftCard(
    BuildContext context, {
    required PlayerSpacecraft craft,
    required PlayerSpaceStation station,
    required int activeCount,
    required int padsMax,
    required int yieldPct,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final SpaceCraftConfig? craftCfg = SpaceCatalog.craftByKey(craft.craftKey);
    final int craftTier = craftCfg?.tier ?? 1;
    final String selectedPlanetKey = _selectedPlanetByCraft[craft.id] ??
        craft.lastPlanetKey ??
        'moon';
    final SpacePlanetConfig selectedPlanet =
        SpaceCatalog.planetByKey(selectedPlanetKey) ??
            SpaceCatalog.planets.first;

    if (craft.isInMission) {
      final SpacePlanetConfig? missionPlanet = craft.planetKey != null
          ? SpaceCatalog.planetByKey(craft.planetKey!)
          : null;
      final bool returned = craft.hasReturned(widget.serverNowUtc);
      final Duration remaining = craft.missionArrivesAt != null
          ? widget.serverNowUtc.isBefore(craft.missionArrivesAt!)
              ? craft.missionArrivesAt!.difference(widget.serverNowUtc)
              : Duration.zero
          : Duration.zero;
      final int speedupCost = BullionSpeedupCalculator.costForDuration(remaining);
      final int bullionBal = widget.state.profile?.bullion ?? 0;

      return KomPanelCard(
        key: Key('spacecraft_card_${craft.id}'),
        elevated: true,
        borderColor:
            returned ? AppColors.statusSuccess : AppColors.neonTechAccent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    craftCfg?.localizedName(isArabic: isArabic) ?? craft.craftKey,
                    style: textTheme.titleSmall,
                  ),
                ),
                Text(
                  missionPlanet?.localizedName(isArabic: isArabic) ??
                      (craft.planetKey ?? ''),
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.neonTechAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (returned) ...<Widget>[
              Text(
                isArabic
                    ? 'وصلت المركبة! الحمولة: ${NumberFormatter.full(craft.pendingCargoTotalKg)} كجم${craft.pendingDarkMatter > 0 ? ' + ${craft.pendingDarkMatter} مادة مظلمة' : ''}'
                    : 'Mission returned! Cargo: ${NumberFormatter.full(craft.pendingCargoTotalKg)} kg${craft.pendingDarkMatter > 0 ? ' + ${craft.pendingDarkMatter} Dark Matter' : ''}',
                style: AppTypography.tabular(
                  textTheme.bodySmall!.copyWith(color: AppColors.statusSuccess),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: Key('claim_space_mission_${craft.id}'),
                label: isArabic ? 'تفريغ الحمولة في المستودع' : 'Unload Cargo',
                icon: LucideIcons.packageCheck,
                isExpanded: true,
                onPressed: widget.state.isSubmitting
                    ? null
                    : () => widget.controller.claimMission(craft.id),
              ),
            ] else ...<Widget>[
              Text(
                isArabic
                    ? 'الوقت المتبقي: ${formatCountdown(remaining, isArabic: isArabic)}'
                    : 'ETA: ${formatCountdown(remaining, isArabic: isArabic)}',
                style: AppTypography.tabular(
                  textTheme.bodyMedium!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              KomAccentButton(
                key: Key('speedup_space_mission_${craft.id}'),
                label: isArabic
                    ? 'إنهاء فوري ($speedupCost سبيكة)'
                    : 'Speed Up ($speedupCost Bullion)',
                icon: LucideIcons.zap,
                isExpanded: true,
                onPressed: widget.state.isSubmitting
                    ? null
                    : () async {
                        final bool confirmed =
                            await showBullionSpeedupConfirmDialog(
                          context,
                          isArabic: isArabic,
                          actionTitle: craftCfg?.localizedName(isArabic: isArabic) ??
                              craft.craftKey,
                          bullionCost: speedupCost,
                          bullionBalance: bullionBal,
                        );
                        if (confirmed && mounted) {
                          await widget.controller.speedupMission(craft.id);
                        }
                      },
              ),
            ],
          ],
        ),
      );
    }

    final bool tierTooLow = craftTier < selectedPlanet.minTier;
    final int effDurSecs = SpaceCalculator.effectiveDurationSecs(
      planet: selectedPlanet,
      missionControlLevel: station.missionControlLevel,
      activeManagerKey: station.activeManagerKey,
    );

    return KomPanelCard(
      key: Key('spacecraft_card_${craft.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${craftCfg?.localizedName(isArabic: isArabic) ?? craft.craftKey} (T$craftTier)',
                  style: textTheme.titleSmall,
                ),
              ),
              Text(
                isArabic
                    ? '${NumberFormatter.full(craftCfg?.payloadKg ?? 800)} كجم'
                    : '${NumberFormatter.full(craftCfg?.payloadKg ?? 800)} kg',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(color: AppColors.goldBright),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xxs,
            runSpacing: AppSpacing.xxs,
            children: SpaceCatalog.planets.map((SpacePlanetConfig p) {
              final bool locked = craftTier < p.minTier;
              final bool selected = selectedPlanetKey == p.planetKey;
              return ChoiceChip(
                key: Key('planet_chip_${craft.id}_${p.planetKey}'),
                label: Text(
                  '${p.localizedName(isArabic: isArabic)}${locked ? ' (T${p.minTier})' : ''}',
                ),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _selectedPlanetByCraft[craft.id] = p.planetKey;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isArabic
                ? 'المدة: ${formatCountdown(Duration(seconds: effDurSecs), isArabic: isArabic)} | الوقود: ${NumberFormatter.compact(selectedPlanet.launchCostCash)}${selectedPlanet.hasDarkMatter ? ' | ينتج مادة مظلمة' : ''}'
                : 'Duration: ${formatCountdown(Duration(seconds: effDurSecs), isArabic: isArabic)} | Fuel: ${NumberFormatter.compact(selectedPlanet.launchCostCash)}${selectedPlanet.hasDarkMatter ? ' | Yields Dark Matter' : ''}',
            style: AppTypography.tabular(
              textTheme.bodySmall!.copyWith(
                color: selectedPlanet.hasDarkMatter
                    ? AppColors.neonTechAccent
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          KomPrimaryButton(
            key: Key('launch_space_mission_${craft.id}'),
            label: tierTooLow
                ? (isArabic
                    ? 'يتطلب مركبة الفئة ${selectedPlanet.minTier}'
                    : 'Requires Tier ${selectedPlanet.minTier} Craft')
                : (isArabic ? 'إطلاق البعثة الفضائية' : 'Launch Mission'),
            icon: LucideIcons.rocket,
            isExpanded: true,
            onPressed: widget.state.isSubmitting ||
                    tierTooLow ||
                    activeCount >= padsMax
                ? null
                : () => widget.controller.launchMission(
                      craftId: craft.id,
                      planetKey: selectedPlanet.planetKey,
                    ),
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
