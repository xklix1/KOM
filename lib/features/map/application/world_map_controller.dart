import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/utils/uuid_generator.dart';
import 'package:kom/features/map/data/world_map_repository.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class WorldMapController extends StateNotifier<WorldMapState> {
  WorldMapController({
    required this._repository,
  }) : super(const WorldMapState());

  final WorldMapRepository? _repository;

  StreamSubscription<WorldMapTile>? _tileSubscription;
  bool _isInitializing = false;
  int _viewportGeneration = 0;
  int _relocationFxSeq = 0;
  MapCoord? _ignoreSelfEchoCoord;

  Future<void> initializeWorldMap({required String userId}) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;

    final WorldMapRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        currentUserId: userId,
        errorMessage: 'اتصال الخادم غير مهيأ لتحميل خريطة العالم.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isOffline: false,
      currentUserId: userId,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final WorldMapTile hqTile = await repo.ensurePlayerMapHq();
      final List<WorldMapBookmark> bookmarks = await repo.fetchBookmarks(userId);
      final MapCoord hqCoord = hqTile.coord.clamped();
      final MapViewportBounds bounds = MapViewportBounds.centeredAt(hqCoord);
      final List<WorldMapTile> viewportTiles =
          await repo.fetchViewportTiles(bounds);

      if (!mounted) {
        return;
      }

      final Map<String, WorldMapTile> merged = _mergeAndTrimTiles(
        existing: <String, WorldMapTile>{hqTile.coordKey: hqTile},
        incoming: viewportTiles,
        boundsCleared: bounds,
        center: hqCoord,
        myHqCoord: hqCoord,
      );

      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        myHqCoord: hqCoord,
        cameraCenter: hqCoord,
        jumpVersion: state.jumpVersion + 1,
        loadedBounds: bounds,
        tilesByKey: merged,
        bookmarks: bookmarks,
        clearErrorMessage: true,
      );

      _attachRealtime(repo);
    } on WorldMapActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> loadViewportAround(
    MapCoord targetCenter, {
    bool force = false,
  }) async {
    final WorldMapRepository? repo = _repository;
    final MapCoord clampedCenter = targetCenter.clamped();
    if (repo == null) {
      return;
    }

    final int radius = WorldMapConfig.viewportRadiusForZoom(state.zoom);
    final MapViewportBounds nextBounds = MapViewportBounds.centeredAt(
      clampedCenter,
      radius: radius,
    );
    final MapViewportBounds? previousBounds = state.loadedBounds;
    if (!force && previousBounds != null) {
      final int dx = (clampedCenter.x - previousBounds.centerX).abs();
      final int dy = (clampedCenter.y - previousBounds.centerY).abs();
      final int prevSpanX = previousBounds.maxX - previousBounds.minX;
      final int prevSpanY = previousBounds.maxY - previousBounds.minY;
      final int nextSpanX = nextBounds.maxX - nextBounds.minX;
      final int nextSpanY = nextBounds.maxY - nextBounds.minY;
      final bool grew = nextSpanX > prevSpanX || nextSpanY > prevSpanY;
      if (dx < 2 && dy < 2 && !grew) {
        state = state.copyWith(cameraCenter: clampedCenter);
        return;
      }
    }

    final int requestGen = ++_viewportGeneration;

    state = state.copyWith(
      cameraCenter: clampedCenter,
      isLoadingViewport: true,
      clearErrorMessage: true,
    );

    try {
      final List<WorldMapTile> fetched = await repo.fetchViewportTiles(nextBounds);
      if (!mounted || requestGen != _viewportGeneration) {
        return;
      }

      final Map<String, WorldMapTile> merged = _mergeAndTrimTiles(
        existing: state.tilesByKey,
        incoming: fetched,
        boundsCleared: nextBounds,
        center: clampedCenter,
        myHqCoord: state.myHqCoord,
      );

      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: false,
        loadedBounds: nextBounds,
        tilesByKey: merged,
        clearErrorMessage: true,
      );
    } on WorldMapActionException catch (error) {
      if (!mounted || requestGen != _viewportGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted || requestGen != _viewportGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    }
  }

  Future<void> jumpToCoord(
    MapCoord coord, {
    bool selectTile = true,
  }) async {
    final MapCoord clamped = coord.clamped();
    state = state.copyWith(
      cameraCenter: clamped,
      jumpVersion: state.jumpVersion + 1,
      selectedCoord: selectTile ? clamped : null,
      clearSelectedCoord: !selectTile,
    );
    await loadViewportAround(clamped, force: true);
  }

  void selectTile(MapCoord coord) {
    state = state.copyWith(
      selectedCoord: coord.clamped(),
      clearFeedbackMessage: true,
    );
  }

  void clearSelection() {
    state = state.copyWith(clearSelectedCoord: true);
  }

  void updateCameraCenterPreview(MapCoord center) {
    final MapCoord clamped = center.clamped();
    if (clamped != state.cameraCenter) {
      state = state.copyWith(cameraCenter: clamped);
    }
  }

  void setZoom(double nextZoom) {
    final double clamped = nextZoom.clamp(
      WorldMapConfig.minZoom,
      WorldMapConfig.maxZoom,
    );
    state = state.copyWith(zoom: clamped);
  }

  void setFilter(WorldTileType? filter) {
    if (filter == null) {
      state = state.copyWith(clearActiveFilter: true);
      return;
    }
    state = state.copyWith(activeFilter: filter);
  }

  Future<bool> relocateCity({
    required int targetX,
    required int targetY,
    int? maxBullionCost,
  }) async {
    final WorldMapRepository? repo = _repository;
    if (repo is! RelocatableWorldMapRepository) {
      state = state.copyWith(
        errorMessage: 'نقل المدينة غير مدعوم على هذا المزود.',
      );
      return false;
    }

    state = state.copyWith(
      isLoadingViewport: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final WorldMapTile newHq =
          await (repo as RelocatableWorldMapRepository).relocateCity(
        targetX: targetX,
        targetY: targetY,
        idempotencyKey: UuidGenerator.v4(),
        maxBullionCost: maxBullionCost,
      );
      if (!mounted) {
        return false;
      }

      final MapCoord nextCoord = newHq.coord.clamped();
      final MapCoord? oldCoord = state.myHqCoord;
      final WorldMapTile? departedSnapshot = oldCoord != null
          ? state.tilesByKey['${oldCoord.x}_${oldCoord.y}']
          : null;
      final Map<String, WorldMapTile> updated =
          Map<String, WorldMapTile>.of(state.tilesByKey);
      if (oldCoord != null) {
        updated.remove('${oldCoord.x}_${oldCoord.y}');
      }
      updated[newHq.coordKey] = newHq;
      _ignoreSelfEchoCoord = nextCoord;

      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: false,
        myHqCoord: nextCoord,
        cameraCenter: nextCoord,
        selectedCoord: nextCoord,
        pendingRelocationFx: CityRelocationVisualEvent(
          id: ++_relocationFxSeq,
          fromCoord: oldCoord,
          toCoord: nextCoord,
          hqLevel: newHq.level,
          departedTile: departedSnapshot,
          arrivedTile: newHq,
          ownerUserId: state.currentUserId,
          animateCamera: true,
        ),
        tilesByKey: updated,
        feedbackMessage: 'تم نقل مقر مدينتك إلى ${nextCoord.formatted}.',
      );
      await loadViewportAround(nextCoord, force: true);
      return true;
    } on WorldMapActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isLoadingViewport: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<WorldMapTile?> searchNearestTile({
    required WorldTileType targetType,
    int minLevel = 1,
    MapCoord? origin,
  }) async {
    final MapCoord anchor =
        (origin ?? state.myHqCoord ?? state.cameraCenter).clamped();
    final WorldMapRepository? repo = _repository;

    if (repo is SearchableWorldMapRepository) {
      try {
        final WorldMapTile? remoteMatch =
            await (repo as SearchableWorldMapRepository).searchNearestTile(
          targetType: targetType,
          minLevel: minLevel,
          origin: anchor,
        );
        if (remoteMatch != null && mounted) {
          final Map<String, WorldMapTile> updated =
              Map<String, WorldMapTile>.from(state.tilesByKey)
                ..[remoteMatch.coordKey] = remoteMatch;
          state = state.copyWith(tilesByKey: updated, isOffline: false);
        }
        return remoteMatch;
      } on Object catch (_) {
        // Fallback to local scan below only if server RPC fails.
      }
    }

    if (repo != null) {
      try {
        final MapViewportBounds scanBounds = MapViewportBounds.centeredAt(
          anchor,
          radius: 12,
        );
        final List<WorldMapTile> fetched =
            await repo.fetchViewportTiles(scanBounds);
        if (mounted && fetched.isNotEmpty) {
          final Map<String, WorldMapTile> merged = _mergeAndTrimTiles(
            existing: state.tilesByKey,
            incoming: fetched,
            boundsCleared: scanBounds,
            center: anchor,
            myHqCoord: state.myHqCoord,
          );
          state = state.copyWith(
            tilesByKey: merged,
            loadedBounds: scanBounds,
            isOffline: false,
          );
        }
      } on Object catch (_) {
        // Fallback smoothly to cached viewport tiles if scan RPC fails.
      }
    }

    WorldMapTile? best;
    double bestDist = double.infinity;
    for (final WorldMapTile tile in state.tilesByKey.values) {
      if (tile.tileType != targetType) {
        continue;
      }
      if (targetType == WorldTileType.playerHq) {
        if (tile.level < minLevel) {
          continue;
        }
      } else if (tile.level != minLevel) {
        continue;
      }
      if (targetType.isMine &&
          (tile.resourceRemaining <= 0 || tile.occupyingMarchId != null)) {
        continue;
      }
      if (targetType == WorldTileType.playerHq &&
          (tile.coord == state.myHqCoord ||
              tile.isOwnedBy(state.currentUserId))) {
        continue;
      }
      final double d = tile.coord.distanceTo(anchor);
      if (d < bestDist) {
        bestDist = d;
        best = tile;
      }
    }
    return best;
  }

  Future<bool> toggleBookmark({
    required int x,
    required int y,
    required String label,
    String category = 'favorite',
  }) async {
    final WorldMapRepository? repo = _repository;
    if (repo == null || state.isMutatingBookmark) {
      return false;
    }

    final bool currentlyBookmarked = state.isBookmarked(x, y);
    state = state.copyWith(
      isMutatingBookmark: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      if (currentlyBookmarked) {
        await repo.deleteBookmark(x: x, y: y);
        if (!mounted) {
          return false;
        }
        state = state.copyWith(
          isMutatingBookmark: false,
          isOffline: false,
          bookmarks: state.bookmarks
              .where((WorldMapBookmark b) => b.x != x || b.y != y)
              .toList(),
          feedbackMessage: 'تمت إزالة الإشارة المرجعية ($x, $y).',
        );
      } else {
        final WorldMapBookmark saved = await repo.saveBookmark(
          x: x,
          y: y,
          label: label,
          category: category,
        );
        if (!mounted) {
          return false;
        }
        final List<WorldMapBookmark> updated = <WorldMapBookmark>[
          saved,
          ...state.bookmarks.where(
            (WorldMapBookmark b) => b.x != saved.x || b.y != saved.y,
          ),
        ];
        state = state.copyWith(
          isMutatingBookmark: false,
          isOffline: false,
          bookmarks: updated,
          feedbackMessage: 'تم حفظ الإحداثيات ($x, $y) في المفضلة.',
        );
      }
      return true;
    } on WorldMapActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutatingBookmark: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isMutatingBookmark: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void _attachRealtime(WorldMapRepository repo) {
    _detachRealtime();
    _tileSubscription = repo.watchTileUpdates().listen(
      (WorldMapTile updatedTile) {
        if (!mounted) {
          return;
        }
        final Map<String, WorldMapTile> nextTiles = Map<String, WorldMapTile>.of(
          state.tilesByKey,
        );
        final WorldMapTile? prevAtTarget = nextTiles[updatedTile.coordKey];
        final bool isDepletedMine = updatedTile.tileType.isMine &&
            updatedTile.resourceRemaining <= 0 &&
            updatedTile.occupyingMarchId == null;
        if (updatedTile.tileType == WorldTileType.empty || isDepletedMine) {
          nextTiles.remove(updatedTile.coordKey);
        } else {
          nextTiles[updatedTile.coordKey] = updatedTile;
        }

        CityRelocationVisualEvent? fxEvent;
        final bool isSelfEcho = _ignoreSelfEchoCoord == updatedTile.coord &&
            updatedTile.isOwnedBy(state.currentUserId);
        if (isSelfEcho) {
          _ignoreSelfEchoCoord = null;
        } else if (updatedTile.tileType == WorldTileType.playerHq &&
            updatedTile.ownerUserId != null &&
            updatedTile.ownerUserId!.isNotEmpty) {
          // Find and clear stale HQ tile if this commander moved from a cached tile.
          WorldMapTile? movedFromTile;
          String? staleKey;
          for (final MapEntry<String, WorldMapTile> entry in nextTiles.entries) {
            final WorldMapTile t = entry.value;
            if (entry.key != updatedTile.coordKey &&
                t.tileType == WorldTileType.playerHq &&
                t.ownerUserId == updatedTile.ownerUserId) {
              movedFromTile = t;
              staleKey = entry.key;
              break;
            }
          }
          if (staleKey != null) {
            nextTiles.remove(staleKey);
          }

          final bool sameStationaryOwner = prevAtTarget != null &&
              prevAtTarget.tileType == WorldTileType.playerHq &&
              prevAtTarget.ownerUserId == updatedTile.ownerUserId;
          final bool inLoadedBounds =
              state.loadedBounds?.contains(updatedTile.x, updatedTile.y) ??
                  false;

          if (movedFromTile != null || (!sameStationaryOwner && inLoadedBounds)) {
            fxEvent = CityRelocationVisualEvent(
              id: ++_relocationFxSeq,
              fromCoord: movedFromTile?.coord,
              toCoord: updatedTile.coord,
              hqLevel: updatedTile.level,
              departedTile: movedFromTile,
              arrivedTile: updatedTile,
              ownerUserId: updatedTile.ownerUserId,
              animateCamera: false,
            );
          }
        } else if (prevAtTarget != null &&
            prevAtTarget.tileType == WorldTileType.playerHq &&
            updatedTile.tileType == WorldTileType.empty) {
          fxEvent = CityRelocationVisualEvent(
            id: ++_relocationFxSeq,
            fromCoord: updatedTile.coord,
            toCoord: null,
            hqLevel: prevAtTarget.level,
            departedTile: prevAtTarget,
            ownerUserId: prevAtTarget.ownerUserId,
            animateCamera: false,
          );
        }

        state = state.copyWith(
          tilesByKey: nextTiles,
          pendingRelocationFx: fxEvent,
        );
      },
      onError: (Object _) {},
    );
  }

  void _detachRealtime() {
    final StreamSubscription<WorldMapTile>? sub = _tileSubscription;
    _tileSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final WorldMapRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  static Map<String, WorldMapTile> _mergeAndTrimTiles({
    required Map<String, WorldMapTile> existing,
    required List<WorldMapTile> incoming,
    required MapViewportBounds boundsCleared,
    required MapCoord center,
    required MapCoord? myHqCoord,
  }) {
    final Map<String, WorldMapTile> next = <String, WorldMapTile>{};
    for (final MapEntry<String, WorldMapTile> entry in existing.entries) {
      final WorldMapTile tile = entry.value;
      if (!boundsCleared.contains(tile.x, tile.y)) {
        next[entry.key] = tile;
      }
    }
    for (final WorldMapTile tile in incoming) {
      final bool isDepletedMine = tile.tileType.isMine &&
          tile.resourceRemaining <= 0 &&
          tile.occupyingMarchId == null;
      if (tile.tileType != WorldTileType.empty && !isDepletedMine) {
        next[tile.coordKey] = tile;
      }
    }

    if (next.length <= WorldMapConfig.maxCachedTiles) {
      return next;
    }

    final List<WorldMapTile> sorted = next.values.toList()
      ..sort((WorldMapTile a, WorldMapTile b) {
        final double da = a.coord.distanceTo(center);
        final double db = b.coord.distanceTo(center);
        return da.compareTo(db);
      });

    final Map<String, WorldMapTile> trimmed = <String, WorldMapTile>{};
    for (final WorldMapTile tile in sorted) {
      if (trimmed.length >= WorldMapConfig.maxCachedTiles &&
          tile.coord != WorldMapConfig.exchangeCoord &&
          tile.coord != myHqCoord) {
        continue;
      }
      trimmed[tile.coordKey] = tile;
    }
    return trimmed;
  }

  @override
  void dispose() {
    _detachRealtime();
    super.dispose();
  }
}

final StateNotifierProvider<WorldMapController, WorldMapState>
    worldMapControllerProvider =
    StateNotifierProvider<WorldMapController, WorldMapState>(
  (Ref ref) {
    return WorldMapController(
      repository: ref.watch(worldMapRepositoryProvider),
    );
  },
);
