import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorldMapRadarSheet extends ConsumerStatefulWidget {
  const WorldMapRadarSheet({super.key});

  static Future<MapCoord?> show(BuildContext context) {
    return showModalBottomSheet<MapCoord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) => const WorldMapRadarSheet(),
    );
  }

  @override
  ConsumerState<WorldMapRadarSheet> createState() => _WorldMapRadarSheetState();
}

class _WorldMapRadarSheetState extends ConsumerState<WorldMapRadarSheet> {
  static const List<WorldTileType> _searchableTypes = <WorldTileType>[
    WorldTileType.rebelCamp,
    WorldTileType.farmland,
    WorldTileType.mineralMine,
    WorldTileType.oilWell,
    WorldTileType.powerPlant,
    WorldTileType.playerHq,
  ];

  WorldTileType _selectedType = WorldTileType.rebelCamp;
  int _minLevel = 1;
  bool _initializedLevel = false;
  bool _isSearching = false;
  String? _statusMessage;

  int _maxUnlockedRebelLevel() {
    final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
        ref.read(bootControllerProvider).playerProfile;
    return (profile?.maxUnlockedRebelLevel ?? 1).clamp(1, 30);
  }

  int get _maxLevelForType =>
      _selectedType == WorldTileType.rebelCamp ? _maxUnlockedRebelLevel() : 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || _initializedLevel) {
        return;
      }
      setState(() {
        _initializedLevel = true;
        _minLevel = _maxUnlockedRebelLevel();
      });
    });
  }

  String _assetForType(WorldTileType type) => switch (type) {
        WorldTileType.rebelCamp => GameAssets.mapPveFirm,
        WorldTileType.farmland => GameAssets.mapFarmland,
        WorldTileType.mineralMine => GameAssets.mapMineralMine,
        WorldTileType.oilWell => GameAssets.mapOilWell,
        WorldTileType.powerPlant => GameAssets.mapPowerPlant,
        WorldTileType.playerHq => GameAssets.mapHqTier3,
        _ => GameAssets.mapPveFirm,
      };

  String _descriptionForType(WorldTileType type, {required bool isArabic}) =>
      switch (type) {
        WorldTileType.rebelCamp => isArabic
            ? 'الفوز على معسكر المتمردين يمنحك خبرة للأمير ومواد عتاد وجوائز عشوائية أخرى'
            : 'Defeating Rebel Camps grants Commander XP, Gear materials, and bonus loot',
        WorldTileType.farmland => isArabic
            ? 'أرسل فرق الشحن لجمع الغذاء وتأمين إمدادات الجيش والمدينة'
            : 'Dispatch Cargo Teams to gather Food and sustain your forces',
        WorldTileType.mineralMine => isArabic
            ? 'استخرج الحديد اللازم لتطوير المنشآت وتصنيع وتدريب القوات'
            : 'Extract Iron required for construction and troop recruitment',
        WorldTileType.oilWell => isArabic
            ? 'استخرج البترول لتشغيل الآليات العسكرية والوحدات المتقدمة'
            : 'Harvest Oil to fuel armored war machines and advanced units',
        WorldTileType.powerPlant => isArabic
            ? 'اجمع الكاش والطاقة لتمويل الأبحاث والتوسع الاستراتيجي'
            : 'Collect Cash & energy to fund research and strategic expansion',
        WorldTileType.playerHq => isArabic
            ? 'ابحث عن قلاع القادة الآخرين في السيرفر للتجسس أو الهجوم أو الدعم'
            : 'Locate other commanders on the world map to scout, attack, or reinforce',
        _ => '',
      };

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
    final int maxLvl = _maxLevelForType.clamp(1, 30);
    final int clampedLevel = _minLevel.clamp(1, maxLvl);

    return SafeArea(
      key: const Key('world_map_radar_sheet'),
      top: false,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xF5121B2D), Color(0xFA090E18)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(
              color: AppColors.goldBright.withValues(alpha: 0.75),
              width: 1.6,
            ),
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0xBB000000),
              blurRadius: 24,
              offset: Offset(0, -6),
            ),
          ],
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Conquerors-Style Description Header
            Text(
              _descriptionForType(_selectedType, isArabic: isArabic),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: const Color(0xFFE7D3A3),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),

            // 2. Horizontal Row of Circular Framed Target Icons
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _searchableTypes.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int idx) {
                  final WorldTileType type = _searchableTypes[idx];
                  final bool selected = _selectedType == type;
                  return GestureDetector(
                    key: Key('radar_type_${type.key}'),
                    onTap: () => setState(() {
                      _selectedType = type;
                      if (type == WorldTileType.rebelCamp) {
                        _minLevel = _maxUnlockedRebelLevel();
                      } else {
                        _minLevel = _minLevel.clamp(1, 10);
                      }
                      _statusMessage = null;
                    }),
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 60,
                            height: 60,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: selected
                                    ? <Color>[
                                        const Color(0xFF4A3714),
                                        const Color(0xFF1A140B),
                                      ]
                                    : <Color>[
                                        const Color(0xFF182438),
                                        const Color(0xFF0C121E),
                                      ],
                              ),
                              border: Border.all(
                                color: selected
                                    ? AppColors.goldBright
                                    : AppColors.borderGoldDark
                                        .withValues(alpha: 0.55),
                                width: selected ? 2.4 : 1.2,
                              ),
                              boxShadow: selected
                                  ? <BoxShadow>[
                                      BoxShadow(
                                        color: AppColors.goldBright
                                            .withValues(alpha: 0.45),
                                        blurRadius: 12,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                _assetForType(type),
                                fit: BoxFit.cover,
                                errorBuilder: (
                                  BuildContext _,
                                  Object _,
                                  StackTrace? _,
                                ) =>
                                    Icon(
                                  type.icon,
                                  size: 26,
                                  color: selected
                                      ? AppColors.goldBright
                                      : type.accentColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            type.label(isArabic: isArabic),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selected
                                  ? const Color(0xFFFFE7A0)
                                  : Colors.white70,
                              fontSize: 11,
                              fontWeight:
                                  selected ? FontWeight.w900 : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // 3. Level Badge Above Slider + Interactive Slider with (-) and (+)
            Center(
              child: Text(
                isArabic ? 'مستوى $clampedLevel' : 'Level $clampedLevel',
                style: AppTypography.tabular(
                  textTheme.titleSmall!.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Text(
                  isArabic ? 'المستوى' : 'Level',
                  style: const TextStyle(
                    color: Color(0xFFD6CEBE),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                _RoundStepBtn(
                  key: const Key('radar_level_minus'),
                  icon: LucideIcons.minus,
                  enabled: clampedLevel > 1,
                  onTap: () => setState(() => _minLevel = clampedLevel - 1),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: AppColors.goldBright,
                      inactiveTrackColor: const Color(0xFF1F2B42),
                      thumbColor: const Color(0xFFFFE7A0),
                      overlayColor:
                          AppColors.goldBright.withValues(alpha: 0.22),
                      trackHeight: 5,
                    ),
                    child: Slider(
                      value: clampedLevel.toDouble(),
                      min: 1,
                      max: maxLvl > 1 ? maxLvl.toDouble() : 2,
                      divisions: maxLvl > 1 ? maxLvl - 1 : 1,
                      onChanged: maxLvl > 1
                          ? (double v) =>
                              setState(() => _minLevel = v.round().clamp(1, maxLvl))
                          : null,
                    ),
                  ),
                ),
                _RoundStepBtn(
                  key: const Key('radar_level_plus'),
                  icon: LucideIcons.plus,
                  enabled: clampedLevel < maxLvl,
                  onTap: () => setState(() => _minLevel = clampedLevel + 1),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A101D),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.borderGoldDark.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Text(
                    '$clampedLevel / $maxLvl',
                    style: AppTypography.tabular(
                      const TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // 4. Max Challengeable Level Caption
            if (_selectedType == WorldTileType.rebelCamp) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                isArabic
                    ? 'أعلى مستوى يُمكن تحديه هو مستوى $maxLvl'
                    : 'Highest challengeable Rebel Camp level is Lv.$maxLvl',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFD6CEBE),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],

            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.statusWarning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.statusWarning),
                ),
                child: Text(
                  _statusMessage!,
                  textAlign: TextAlign.center,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusWarning,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),

            // 5. Big Golden Conquerors "بحث" CTA Button
            Center(
              child: SizedBox(
                width: 240,
                height: 46,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('radar_search_confirm_button'),
                    onTap: _isSearching ? null : () => _runSearch(isArabic),
                    borderRadius: BorderRadius.circular(10),
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFFE5BA56),
                            Color(0xFFB57C22),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFFFF0B8),
                          width: 1.5,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.goldBright.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _isSearching
                              ? (isArabic ? 'جارٍ البحث...' : 'Searching...')
                              : (isArabic ? 'بحث' : 'Search'),
                          style: const TextStyle(
                            color: Color(0xFF1F1200),
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundStepBtn extends StatelessWidget {
  const _RoundStepBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0xFF283449), Color(0xFF121A2B)],
              ),
              border: Border.all(
                color: AppColors.goldBright.withValues(alpha: 0.8),
                width: 1.4,
              ),
            ),
            child: Icon(
              icon,
              size: 16,
              color: const Color(0xFFFFE7A0),
            ),
          ),
        ),
      ),
    );
  }
}
