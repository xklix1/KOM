import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/bag/application/bag_controller.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/march_detail_sheet.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/presentation/widgets/resource_vault_exchange_sheet.dart';
import 'package:kom/features/map/application/capital_controller.dart';
import 'package:kom/features/map/application/world_map_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:kom/features/map/presentation/flame/world_map_flame_game.dart';
import 'package:kom/features/map/presentation/widgets/commander_profile_sheet.dart';
import 'package:kom/features/map/presentation/widgets/coordinate_jump_sheet.dart';
import 'package:kom/features/map/presentation/widgets/royal_capital_radial_overlay.dart';
import 'package:kom/features/map/presentation/widgets/world_map_hud.dart';
import 'package:kom/features/map/presentation/widgets/world_map_marches_drawer.dart';
import 'package:kom/features/map/presentation/widgets/world_map_radar_sheet.dart';
import 'package:kom/features/map/presentation/widgets/world_march_radial_overlay.dart';
import 'package:kom/features/map/presentation/widgets/world_minimap_dialog.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_detail_sheet.dart';
import 'package:kom/features/map/presentation/widgets/world_tile_radial_overlay.dart';
import 'package:kom/features/research/application/science_controller.dart';

class WorldMapScreen extends ConsumerStatefulWidget {
  const WorldMapScreen({super.key});

  @override
  ConsumerState<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends ConsumerState<WorldMapScreen> {
  final WorldMapFlameGame _flameGame = WorldMapFlameGame();
  Timer? _panDebounceTimer;
  Timer? _marchTickerTimer;
  double _scaleStartZoom = 1.0;
  bool _showCapitalRadial = false;
  MapCoord? _activeRadialCoord;
  String? _activeRadialMarchId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final WorldMapState current = ref.read(worldMapControllerProvider);
      _flameGame.markRelocationFxConsumed(current.pendingRelocationFx?.id ?? 0);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null &&
          current.myHqCoord == null &&
          !current.isLoading) {
        ref.read(worldMapControllerProvider.notifier).initializeWorldMap(
              userId: profile.id,
            );
      } else if (current.myHqCoord != null) {
        unawaited(
          ref
              .read(worldMapControllerProvider.notifier)
              .jumpToCoord(current.myHqCoord!),
        );
      }
      final CombatState combatState = ref.read(combatControllerProvider);
      if (profile != null &&
          combatState.defense == null &&
          !combatState.isLoading) {
        unawaited(
          ref.read(combatControllerProvider.notifier).initializeCombat(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
      final ScienceState sci = ref.read(scienceControllerProvider);
      if (profile != null &&
          sci.progressByKey.isEmpty &&
          !sci.isLoading) {
        unawaited(
          ref.read(scienceControllerProvider.notifier).initializeScience(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
    });
  }

  @override
  void dispose() {
    _panDebounceTimer?.cancel();
    _marchTickerTimer?.cancel();
    super.dispose();
  }

  void _syncMarchTicker(bool hasActiveMarches) {
    if (!hasActiveMarches) {
      _marchTickerTimer?.cancel();
      _marchTickerTimer = null;
      return;
    }
    if (_marchTickerTimer != null) {
      return;
    }
    _marchTickerTimer = Timer.periodic(
      const Duration(seconds: 1),
      (Timer _) {
        if (!mounted) {
          return;
        }
        setState(() {});
        final CombatState combatState = ref.read(combatControllerProvider);
        final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
        final bool hasDue = combatState.worldActiveMarches.any(
          (WorldMarch march) => march.isReadyToResolveAt(nowUtc),
        );
        if (hasDue && !combatState.isMutating) {
          unawaited(
            ref.read(combatControllerProvider.notifier).resolveDueMarchesNow(),
          );
        }
      },
    );
  }

  void _scheduleViewportLoad() {
    _panDebounceTimer?.cancel();
    _panDebounceTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) {
        return;
      }
      ref.read(worldMapControllerProvider.notifier).loadViewportAround(
            _flameGame.currentCameraCoord(),
          );
    });
  }

  void _retryMapLoad() {
    final WorldMapState mapState = ref.read(worldMapControllerProvider);
    final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
        ref.read(bootControllerProvider).playerProfile;
    if (mapState.myHqCoord == null && profile != null) {
      ref.read(worldMapControllerProvider.notifier).initializeWorldMap(
            userId: profile.id,
          );
      return;
    }
    ref.read(worldMapControllerProvider.notifier).loadViewportAround(
          mapState.cameraCenter,
          force: true,
        );
  }

  Future<void> _handleTileTap(TapUpDetails details) async {
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final WorldMapState mapState = ref.read(worldMapControllerProvider);
    final CombatState combatState = ref.read(combatControllerProvider);
    final String? currentUserId = combatState.resolvedUserId ??
        (mapState.currentUserId.isNotEmpty ? mapState.currentUserId : null);

    // 1. Check if the player tapped directly on a moving/returning march sprite
    final WorldMarch? tappedMarch = _flameGame.hitTestActiveMarch(
      details.localPosition,
      nowUtc,
      preferredOwnerUserId: currentUserId,
    );
    if (tappedMarch != null) {
      final Offset livePos =
          _flameGame.liveTilePositionForMarch(tappedMarch, nowUtc);
      _flameGame.cancelRelocationCamera();
      _flameGame.centerOnFractionalCoord(livePos.dx, livePos.dy);
      if (mounted) {
        setState(() {
          _showCapitalRadial = false;
          _activeRadialCoord = null;
          _activeRadialMarchId = tappedMarch.id;
        });
      }
      return;
    }

    final MapCoord coord = _flameGame.screenToTileCoord(details.localPosition);
    final WorldMapTile tappedTile = mapState.tileAt(coord.x, coord.y);
    if (coord == WorldMapConfig.exchangeCoord ||
        tappedTile.tileType == WorldTileType.globalExchange) {
      await ref.read(worldMapControllerProvider.notifier).jumpToCoord(
            WorldMapConfig.exchangeCoord,
            selectTile: true,
          );
      unawaited(ref.read(capitalControllerProvider.notifier).load());
      if (mounted) {
        setState(() {
          _activeRadialCoord = null;
          _activeRadialMarchId = null;
          _showCapitalRadial = true;
        });
      }
      return;
    }
    _flameGame.cancelRelocationCamera();
    _flameGame.centerOnCoord(coord);
    ref.read(worldMapControllerProvider.notifier).selectTile(coord);
    unawaited(
      ref.read(worldMapControllerProvider.notifier).jumpToCoord(
            coord,
            selectTile: true,
          ),
    );
    if (mounted) {
      setState(() {
        _showCapitalRadial = false;
        _activeRadialMarchId = null;
        _activeRadialCoord = coord;
      });
    }
  }

  Future<void> _openJumpSheet() async {
    final MapCoord? target = await CoordinateJumpSheet.show(context);
    if (target != null && mounted) {
      await _jumpAndOpenDetail(target);
    }
  }

  Future<void> _openRadarSheet() async {
    final MapCoord? target = await WorldMapRadarSheet.show(context);
    if (target != null && mounted) {
      await _jumpAndOpenDetail(target);
    }
  }

  Future<void> _openMiniMapDialog() async {
    final MapCoord? target = await WorldMiniMapDialog.show(
      context,
      mapState: ref.read(worldMapControllerProvider),
      activeMarches: ref.read(continentActiveMarchesProvider),
    );
    if (target != null && mounted) {
      await ref.read(worldMapControllerProvider.notifier).jumpToCoord(
            target,
            selectTile: false,
          );
    }
  }

  Future<void> _jumpAndOpenDetail(MapCoord target) async {
    final MapCoord clamped = target.clamped();
    await ref.read(worldMapControllerProvider.notifier).jumpToCoord(
          clamped,
          selectTile: true,
        );
    if (!mounted) {
      return;
    }
    if (clamped == WorldMapConfig.exchangeCoord) {
      unawaited(ref.read(capitalControllerProvider.notifier).load());
      setState(() {
        _activeRadialCoord = null;
        _showCapitalRadial = true;
      });
      return;
    }
    setState(() {
      _showCapitalRadial = false;
      _activeRadialCoord = clamped;
    });
  }

  void _handleLocateMarch(WorldMarch march) {
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final Offset livePos = _flameGame.liveTilePositionForMarch(march, nowUtc);
    final MapCoord liveCoord = liveCoordForMarch(march, nowUtc);
    _flameGame.cancelRelocationCamera();
    _flameGame.centerOnFractionalCoord(livePos.dx, livePos.dy);
    unawaited(
      ref.read(worldMapControllerProvider.notifier).jumpToCoord(
            liveCoord,
            selectTile: false,
          ),
    );
    if (mounted) {
      setState(() {
        _showCapitalRadial = false;
        _activeRadialCoord = null;
        _activeRadialMarchId = march.id;
      });
    }
  }

  void _handleOpenMarchDetails(WorldMarch march) {
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final List<PlayerHero> playerHeroes =
        ref.read(heroControllerProvider).heroes;
    final CombatState combatState = ref.read(combatControllerProvider);
    final String? currentUserId = combatState.profile?.id ??
        ref.read(hqControllerProvider).profile?.id ??
        ref.read(bootControllerProvider).playerProfile?.id;
    final bool canRecall = march.canRecall &&
        (currentUserId == null ||
            currentUserId.isEmpty ||
            march.ownerUserId == currentUserId);

    MarchDetailSheet.show(
      context,
      march: march,
      serverNowUtc: nowUtc,
      isArabic: isArabic,
      playerHeroes: playerHeroes,
      onRecall: canRecall ? () => unawaited(_handleRecallMarch(march)) : null,
    );
  }

  Future<void> _handleRecallMarch(WorldMarch march) async {
    final bool ok =
        await ref.read(combatControllerProvider.notifier).recallMarch(march.id);
    if (!mounted) {
      return;
    }
    final CombatState updatedCombat = ref.read(combatControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    if (ok) {
      final MapCoord center = ref.read(worldMapControllerProvider).cameraCenter;
      await ref
          .read(worldMapControllerProvider.notifier)
          .loadViewportAround(center, force: true);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updatedCombat.feedbackMessage ??
                (isArabic
                    ? 'تم سحب الحملة وإعادتها إلى مقرك.'
                    : 'March recalled and returning to your HQ.'),
          ),
          backgroundColor: AppColors.hudPanelDark,
        ),
      );
      return;
    }

    if (updatedCombat.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(updatedCombat.errorMessage!),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final WorldMapState mapState = ref.watch(worldMapControllerProvider);
    final CombatState combatState = ref.watch(combatControllerProvider);
    final List<WorldMarch> ownActiveMarches =
        ref.watch(activeWorldMarchesProvider);
    final List<WorldMarch> continentMarches =
        ref.watch(continentActiveMarchesProvider);
    final int unreadReportsCount = ref.watch(unreadBattleReportsCountProvider);
    final PlayerProfile? profile = ref.watch(hqControllerProvider).profile ??
        ref.watch(bootControllerProvider).playerProfile;
    final String? currentUserId = combatState.resolvedUserId ??
        (mapState.currentUserId.isNotEmpty
            ? mapState.currentUserId
            : profile?.id);
    final String? myAllianceTag =
        ref.watch(allianceControllerProvider).myAlliance?.tag;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    _syncMarchTicker(ownActiveMarches.isNotEmpty || continentMarches.isNotEmpty);

    ref.listen<WorldMapState>(
      worldMapControllerProvider,
      (WorldMapState? previous, WorldMapState next) {
        _flameGame.syncState(
          mapState: next,
          serverNowUtc: ref.read(serverTimeProvider.notifier).nowUtc,
          centerOnCamera: previous?.jumpVersion != next.jumpVersion,
          activeMarches: ref.read(continentActiveMarchesProvider),
          myAllianceTag: ref.read(allianceControllerProvider).myAlliance?.tag,
          isArabic: Localizations.localeOf(context).languageCode == 'ar',
        );
        final CityRelocationVisualEvent? prevFx = previous?.pendingRelocationFx;
        final CityRelocationVisualEvent? nextFx = next.pendingRelocationFx;
        if (nextFx != null && nextFx.id != prevFx?.id) {
          _flameGame.triggerRelocationFx(nextFx);
        }
      },
    );

    _flameGame.syncState(
      mapState: mapState,
      serverNowUtc: nowUtc,
      centerOnCamera: false,
      activeMarches: continentMarches,
      myAllianceTag: myAllianceTag,
      isArabic: isArabic,
    );

    int? homeDistanceTiles;
    double? homeDirectionRadians;
    final MapCoord? hq = mapState.myHqCoord;
    if (hq != null) {
      homeDistanceTiles = hq.distanceTo(mapState.cameraCenter).round();
      if (homeDistanceTiles >= 4) {
        final Size viewSize = MediaQuery.sizeOf(context);
        final Offset camScreen = _flameGame.tileCenterToScreen(
          mapState.cameraCenter.x.toDouble(),
          mapState.cameraCenter.y.toDouble(),
          viewportWidth: viewSize.width,
          viewportHeight: viewSize.height,
        );
        final Offset hqScreen = _flameGame.tileCenterToScreen(
          hq.x.toDouble(),
          hq.y.toDouble(),
          viewportWidth: viewSize.width,
          viewportHeight: viewSize.height,
        );
        final Offset delta = hqScreen - camScreen;
        homeDirectionRadians = math.atan2(delta.dy, delta.dx);
      }
    }

    return Scaffold(
      backgroundColor: AppColors.bgNightSky,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          GestureDetector(
            key: const Key('world_map_gesture_surface'),
            onTapUp: (TapUpDetails details) {
              unawaited(_handleTileTap(details));
            },
            onScaleStart: (ScaleStartDetails _) {
              _scaleStartZoom = mapState.zoom;
              _flameGame.cancelRelocationCamera();
              if (_activeRadialCoord != null ||
                  _activeRadialMarchId != null ||
                  _showCapitalRadial) {
                setState(() {
                  _activeRadialCoord = null;
                  _activeRadialMarchId = null;
                  _showCapitalRadial = false;
                });
              }
            },
            onScaleUpdate: (ScaleUpdateDetails details) {
              if ((details.scale - 1.0).abs() > 0.02) {
                final double nextZoom = (_scaleStartZoom * details.scale).clamp(
                  WorldMapConfig.minZoom,
                  WorldMapConfig.maxZoom,
                );
                _flameGame.setZoom(nextZoom);
                ref.read(worldMapControllerProvider.notifier).setZoom(nextZoom);
              }
              if (details.focalPointDelta != Offset.zero) {
                _flameGame.panByScreenDelta(details.focalPointDelta);
                ref
                    .read(worldMapControllerProvider.notifier)
                    .updateCameraCenterPreview(
                      _flameGame.currentCameraCoord(),
                    );
              }
            },
            onScaleEnd: (ScaleEndDetails _) {
              _scheduleViewportLoad();
            },
            child: GameWidget<WorldMapFlameGame>(
              game: _flameGame,
            ),
          ),
          if (_showCapitalRadial)
            RoyalCapitalRadialOverlay(
              isArabic: isArabic,
              onDismiss: () => setState(() => _showCapitalRadial = false),
              onOpenDetails: () => unawaited(
                WorldTileDetailSheet.show(
                  context,
                  coord: WorldMapConfig.exchangeCoord,
                ),
              ),
            )
          else if (_activeRadialMarchId != null)
            Builder(
              builder: (BuildContext context) {
                WorldMarch? selectedMarch;
                for (final WorldMarch m in continentMarches) {
                  if (m.id == _activeRadialMarchId) {
                    selectedMarch = m;
                    break;
                  }
                }
                if (selectedMarch == null) {
                  for (final WorldMarch m in ownActiveMarches) {
                    if (m.id == _activeRadialMarchId) {
                      selectedMarch = m;
                      break;
                    }
                  }
                }
                if (selectedMarch == null || !selectedMarch.isActive) {
                  return const SizedBox.shrink();
                }
                final WorldMarch march = selectedMarch;
                final bool isOwn = currentUserId == null ||
                    currentUserId.isEmpty ||
                    march.ownerUserId == currentUserId;
                return WorldMarchRadialOverlay(
                  march: march,
                  isArabic: isArabic,
                  isOwnMarch: isOwn,
                  onDismiss: () => setState(() => _activeRadialMarchId = null),
                  onRecall: () => unawaited(_handleRecallMarch(march)),
                  onJumpToTarget: () {
                    final MapCoord dest =
                        march.isReturning ? march.origin : march.target;
                    unawaited(_jumpAndOpenDetail(dest));
                  },
                  onOpenTroopDetails: () => _handleOpenMarchDetails(march),
                  onSpeedupCompleted: () {
                    unawaited(
                      ref
                          .read(combatControllerProvider.notifier)
                          .resolveDueMarchesSilently(),
                    );
                  },
                );
              },
            )
          else if (_activeRadialCoord != null)
            Builder(
              builder: (BuildContext context) {
                final MapCoord radialTarget = _activeRadialCoord!;
                return WorldTileRadialOverlay(
                  coord: radialTarget,
                  isArabic: isArabic,
                  onDismiss: () => setState(() => _activeRadialCoord = null),
                  onOpenDetails: () {
                    final WorldMapTile tile =
                        mapState.tileAt(radialTarget.x, radialTarget.y);
                    if (tile.tileType == WorldTileType.playerHq) {
                      final bool isMyHq =
                          tile.isOwnedBy(mapState.currentUserId) ||
                          radialTarget == mapState.myHqCoord;
                      final bool isSameAlliance = !isMyHq &&
                          myAllianceTag != null &&
                          myAllianceTag.isNotEmpty &&
                          tile.allianceTag == myAllianceTag;
                      unawaited(
                        CommanderProfileSheet.show(
                          context,
                          tile: tile,
                          isMyHq: isMyHq,
                          isSameAlliance: isSameAlliance,
                          isArabic: isArabic,
                          serverNowUtc: nowUtc,
                        ),
                      );
                    } else {
                      unawaited(
                        WorldTileDetailSheet.show(context, coord: radialTarget),
                      );
                    }
                  },
                );
              },
            ),
          SafeArea(
            child: Column(
              children: <Widget>[
                if (mapState.isOffline) const KomOfflineBanner(),
                if (mapState.errorMessage != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.xs,
                      AppSpacing.xs,
                      AppSpacing.xs,
                      0,
                    ),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.hudPanelElevated.withValues(alpha: 0.96),
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(
                        color: AppColors.statusDanger.withValues(alpha: 0.85),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            mapState.errorMessage!,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        OutlinedButton(
                          key: const Key('world_map_retry_button'),
                          onPressed: _retryMapLoad,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 4,
                            ),
                            side: const BorderSide(color: AppColors.goldBright),
                          ),
                          child: Text(
                            isArabic ? 'إعادة المحاولة' : 'Retry',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.goldBright),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: WorldMapHudOverlay(
                    mapState: mapState,
                    isArabic: isArabic,
                    profile: profile,
                    homeDirectionRadians: homeDirectionRadians,
                    homeDistanceTiles: homeDistanceTiles,
                    onBackTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                    onCoordPillTap: _openJumpSheet,
                    onJumpToMyHqTap: () {
                      final MapCoord? hqCoord = mapState.myHqCoord;
                      if (hqCoord != null) {
                        unawaited(_jumpAndOpenDetail(hqCoord));
                      }
                    },
                    onJumpToExchangeTap: () {
                      unawaited(
                        _jumpAndOpenDetail(WorldMapConfig.exchangeCoord),
                      );
                    },
                    onZoomInTap: () {
                      _flameGame.cancelRelocationCamera();
                      final double step = mapState.zoom < 0.65 ? 0.10 : 0.15;
                      final double next = (mapState.zoom + step).clamp(
                        WorldMapConfig.minZoom,
                        WorldMapConfig.maxZoom,
                      );
                      _flameGame.setZoom(next);
                      ref
                          .read(worldMapControllerProvider.notifier)
                          .setZoom(next);
                      _scheduleViewportLoad();
                    },
                    onZoomOutTap: () {
                      _flameGame.cancelRelocationCamera();
                      final double step = mapState.zoom <= 0.65 ? 0.10 : 0.15;
                      final double next = (mapState.zoom - step).clamp(
                        WorldMapConfig.minZoom,
                        WorldMapConfig.maxZoom,
                      );
                      _flameGame.setZoom(next);
                      ref
                          .read(worldMapControllerProvider.notifier)
                          .setZoom(next);
                      _scheduleViewportLoad();
                    },
                    onBookmarksTap: _openJumpSheet,
                    onRefreshTap: _retryMapLoad,
                    onFilterSelected: (WorldTileType? type) {
                      ref
                          .read(worldMapControllerProvider.notifier)
                          .setFilter(type);
                    },
                    onRadarSearchTap: _openRadarSheet,
                    onMiniMapTap: _openMiniMapDialog,
                    onAllianceTap: () => context.push('/alliance'),
                    onProfileTap: () => context.push('/profile-gear'),
                    onVipTap: () => context.push('/vip'),
                    onStoreTap: () => context.push('/store'),
                    onHeroesTap: () => context.push('/heroes'),
                    onBagTap: () => context.push('/bag'),
                    onMailTap: () => context.push('/mail'),
                    onChatTap: () => context.push('/chat'),
                    latestChatPreview: ref.watch(latestChatPreviewProvider),
                    bagBadgeCount:
                        ref.watch(bagControllerProvider).totalItemCount,
                    onResourcesTap: () => unawaited(
                      ResourceVaultExchangeSheet.show(context),
                    ),
                    onPowerTap: () => context.push('/commander-power'),
                    onCombatHubTap: () => context.push('/combat'),
                    activeMarchesCount: ownActiveMarches.length,
                    activeMarches: ownActiveMarches,
                    currentUserId: currentUserId,
                    maxMarches: combatState.maxMarches,
                    isMutatingMarch: combatState.isMutating,
                    onLocateMarchTap: _handleLocateMarch,
                    onOpenMarchDetailsTap: _handleOpenMarchDetails,
                    onRecallMarchTap: (WorldMarch march) =>
                        unawaited(_handleRecallMarch(march)),
                    unreadReportsCount: unreadReportsCount,
                    serverNowUtc: nowUtc,
                  ),
                ),
              ],
            ),
          ),
          if (mapState.isLoading && mapState.myHqCoord == null)
            ColoredBox(
              color: AppColors.bgNightSky.withValues(alpha: 0.78),
              child: const SafeArea(
                child: Padding(
                  padding: AppSpacing.pagePadding,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      KomSkeletonCard(),
                      SizedBox(height: AppSpacing.md),
                      KomSkeletonCard(),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
