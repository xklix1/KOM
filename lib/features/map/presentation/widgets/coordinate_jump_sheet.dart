import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CoordinateJumpSheet extends ConsumerStatefulWidget {
  const CoordinateJumpSheet({super.key});

  static Future<MapCoord?> show(BuildContext context) {
    return showModalBottomSheet<MapCoord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const CoordinateJumpSheet(),
    );
  }

  @override
  ConsumerState<CoordinateJumpSheet> createState() =>
      _CoordinateJumpSheetState();
}

class _CoordinateJumpSheetState extends ConsumerState<CoordinateJumpSheet> {
  final TextEditingController _xController = TextEditingController();
  final TextEditingController _yController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final MapCoord center = ref.read(worldMapControllerProvider).cameraCenter;
    _xController.text = center.x.toString();
    _yController.text = center.y.toString();
  }

  @override
  void dispose() {
    _xController.dispose();
    _yController.dispose();
    super.dispose();
  }

  void _submitJump() {
    final int x = (int.tryParse(_xController.text.trim()) ??
            WorldMapConfig.centerX)
        .clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    final int y = (int.tryParse(_yController.text.trim()) ??
            WorldMapConfig.centerY)
        .clamp(WorldMapConfig.minCoord, WorldMapConfig.maxCoord);
    Navigator.of(context).pop(MapCoord(x: x, y: y));
  }

  @override
  Widget build(BuildContext context) {
    final WorldMapState mapState = ref.watch(worldMapControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.compass,
                    size: 20,
                    color: AppColors.goldBright,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'الانتقال بالإحداثيات والمفضلة'
                          : 'Coordinate Jump & Bookmarks',
                      style: textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('jump_x_field'),
                      controller: _xController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: AppTypography.coordinates,
                      decoration: const InputDecoration(
                        labelText: 'X (0-199)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      key: const Key('jump_y_field'),
                      controller: _yController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: AppTypography.coordinates,
                      decoration: const InputDecoration(
                        labelText: 'Y (0-199)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  KomPrimaryButton(
                    key: const Key('jump_confirm_button'),
                    label: isArabic ? 'انتقال' : 'Jump',
                    icon: LucideIcons.navigation,
                    onPressed: _submitJump,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  KomSecondaryButton(
                    label: isArabic
                        ? 'البورصة العالمية (100, 100)'
                        : 'Global Exchange (100, 100)',
                    icon: LucideIcons.crown,
                    onPressed: () {
                      Navigator.of(context).pop(WorldMapConfig.exchangeCoord);
                    },
                  ),
                  if (mapState.myHqCoord != null)
                    KomAccentButton(
                      label: isArabic
                          ? 'مقري ${mapState.myHqCoord!.formatted}'
                          : 'My HQ ${mapState.myHqCoord!.formatted}',
                      icon: LucideIcons.crosshair,
                      onPressed: () {
                        Navigator.of(context).pop(mapState.myHqCoord);
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isArabic ? 'الإحداثيات المحفوظة' : 'Saved Bookmarks',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (mapState.bookmarks.isEmpty)
                Text(
                  isArabic
                      ? 'لا توجد مواقع محفوظة بعد — اضغط على أي مربع لحفظه.'
                      : 'No bookmarks saved yet — tap any tile to bookmark it.',
                  style: textTheme.bodySmall,
                )
              else
                ...mapState.bookmarks.map((WorldMapBookmark bookmark) {
                  return ListTile(
                    contentPadding: EdgeInsetsDirectional.zero,
                    leading: const Icon(
                      LucideIcons.bookmark,
                      color: AppColors.goldBright,
                      size: 18,
                    ),
                    title: Text(bookmark.label, style: textTheme.titleSmall),
                    subtitle: Text(
                      bookmark.coord.formatted,
                      style: AppTypography.coordinates,
                    ),
                    onTap: () => Navigator.of(context).pop(bookmark.coord),
                    trailing: IconButton(
                      tooltip: isArabic ? 'حذف' : 'Delete',
                      onPressed: () {
                        ref
                            .read(worldMapControllerProvider.notifier)
                            .toggleBookmark(
                              x: bookmark.x,
                              y: bookmark.y,
                              label: bookmark.label,
                              category: bookmark.category,
                            );
                      },
                      icon: const Icon(
                        LucideIcons.trash2,
                        size: 18,
                        color: AppColors.statusDanger,
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
