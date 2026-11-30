import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorldMapRadarSheet extends ConsumerStatefulWidget {
  const WorldMapRadarSheet({super.key});

  static Future<MapCoord?> show(BuildContext context) {
    return showModalBottomSheet<MapCoord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const WorldMapRadarSheet(),
    );
  }

  @override
  ConsumerState<WorldMapRadarSheet> createState() => _WorldMapRadarSheetState();
}

class _WorldMapRadarSheetState extends ConsumerState<WorldMapRadarSheet> {
  static const List<WorldTileType> _searchableTypes = <WorldTileType>[
    WorldTileType.rebelCamp,
    WorldTileType.oilWell,
    WorldTileType.mineralMine,
    WorldTileType.farmland,
    WorldTileType.powerPlant,
    WorldTileType.playerHq,
  ];

  WorldTileType _selectedType = WorldTileType.oilWell;
  int _minLevel = 1;
  bool _isSearching = false;
  String? _statusMessage;

  int get _maxLevelForType => _selectedType == WorldTileType.rebelCamp ? 30 : 10;

  Future<void> _runSearch(bool isArabic) async {
    if (_isSearching) {
      return;
    }
    setState(() {
      _isSearching = true;
      _statusMessage = null;
    });

    final WorldMapTile? match =
        await ref.read(worldMapControllerProvider.notifier).searchNearestTile(
              targetType: _selectedType,
              minLevel: _minLevel,
            );

    if (!mounted) {
      return;
    }

    if (match != null) {
      Navigator.of(context).pop(match.coord);
      return;
    }

    setState(() {
      _isSearching = false;
      _statusMessage = isArabic
          ? 'لم يتم العثور على هدف مطابق بهذا المستوى على الخريطة.'
          : 'No matching sector found at this level on the map.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      key: const Key('world_map_radar_sheet'),
      top: false,
      child: Padding(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsetsDirectional.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.neonTechAccent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.neonTechAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.radar,
                    size: 20,
                    color: AppColors.neonTechAccent,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic ? 'رادار البحث الاستراتيجي' : 'Strategic Map Radar',
                    style: textTheme.titleLarge?.copyWith(
                      color: AppColors.goldBright,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'ابحث تلقائياً عن أقرب معسكر متمردين أو حقل موارد بالمستوى المحدد من مقرّك.'
                  : 'Scan the world map for the nearest sector at your selected level from your HQ.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: _searchableTypes.map((WorldTileType type) {
                final bool selected = _selectedType == type;
                return InkWell(
                  key: Key('radar_type_${type.key}'),
                  onTap: () => setState(() {
                    _selectedType = type;
                    _minLevel = _minLevel.clamp(1, _maxLevelForType);
                    _statusMessage = null;
                  }),
                  borderRadius: AppRadii.cardRadius,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? type.accentColor.withValues(alpha: 0.20)
                          : AppColors.bgCityGround,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(
                        color: selected
                            ? type.accentColor
                            : AppColors.borderGoldDark.withValues(alpha: 0.45),
                        width: selected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(type.icon, size: 16, color: type.accentColor),
                        const SizedBox(width: 6),
                        Text(
                          type.label(isArabic: isArabic),
                          style: textTheme.labelMedium?.copyWith(
                            color: selected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPanelCard(
              padding: AppSpacing.compactPadding,
              borderColor: AppColors.borderGoldDark,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _selectedType == WorldTileType.playerHq
                          ? (isArabic
                              ? 'الحد الأدنى للمستوى'
                              : 'Minimum Level')
                          : (isArabic ? 'المستوى المطلوب' : 'Target Level'),
                      style: textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    key: const Key('radar_level_minus'),
                    onPressed: _minLevel > 1
                        ? () => setState(() => _minLevel--)
                        : null,
                    icon: const Icon(LucideIcons.minus),
                  ),
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgCityGround,
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(color: AppColors.goldPrimary),
                    ),
                    child: Text(
                      _selectedType == WorldTileType.playerHq
                          ? 'Lv.$_minLevel+'
                          : 'Lv.$_minLevel',
                      style: AppTypography.tabular(
                        textTheme.titleSmall!.copyWith(
                          color: AppColors.goldBright,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('radar_level_plus'),
                    onPressed: _minLevel < _maxLevelForType
                        ? () => setState(() => _minLevel++)
                        : null,
                    icon: const Icon(LucideIcons.plus),
                  ),
                ],
              ),
            ),
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              KomPanelCard(
                padding: AppSpacing.compactPadding,
                borderColor: AppColors.statusWarning,
                startAccentColor: AppColors.statusWarning,
                child: Text(
                  _statusMessage!,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusWarning,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            KomPrimaryButton(
              key: const Key('radar_search_confirm_button'),
              label: _isSearching
                  ? (isArabic ? 'جارٍ المسح...' : 'Scanning...')
                  : (isArabic ? 'بحث والانتقال فوراً' : 'Scan & Jump'),
              icon: _isSearching ? null : LucideIcons.compass,
              isExpanded: true,
              onPressed: _isSearching ? null : () => _runSearch(isArabic),
            ),
          ],
        ),
      ),
    );
  }
}
