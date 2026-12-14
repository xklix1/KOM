import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:kom/features/hq/domain/city_district_layout.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/presentation/flame/city_ambient_flame_game.dart';

/// Hosts the 60fps Flame engine ambient life layer (`CityAmbientFlameGame`)
/// inside the 3D Isometric RTS city canvas:
/// - Ground layer (`foregroundOnly = false`): waterfall ParticleSystemComponent mist,
///   river shimmer, Parade Ground 3D armor, and exact road-aligned 4-direction APC & Convoy patrols.
/// - Foreground layer (`foregroundOnly = true`): Flame chimney smoke & welding spark particles,
///   4-direction Attack Gunship Helicopter with rotating rotor disc, sunbeams & cloud shadows.
class CityAmbientLifeLayer extends StatefulWidget {
  const CityAmbientLifeLayer({
    required this.buildings,
    required this.serverNowUtc,
    this.foregroundOnly = false,
    super.key,
  });

  final List<PlayerBuilding> buildings;
  final DateTime serverNowUtc;
  final bool foregroundOnly;

  @override
  State<CityAmbientLifeLayer> createState() => _CityAmbientLifeLayerState();
}

class _CityAmbientLifeLayerState extends State<CityAmbientLifeLayer> {
  late final CityAmbientFlameGame _flameGame;

  @override
  void initState() {
    super.initState();
    _flameGame = CityAmbientFlameGame(foregroundOnly: widget.foregroundOnly);
    _syncState();
  }

  @override
  void didUpdateWidget(covariant CityAmbientLifeLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncState();
  }

  void _syncState() {
    final Set<String> builtKeys = <String>{
      for (final PlayerBuilding b in widget.buildings) b.buildingKey,
    };
    final List<Offset> upgradingPositions = <Offset>[
      for (final PlayerBuilding b in widget.buildings)
        if (b.isUpgradingAt(widget.serverNowUtc)) b.definition.mapPosition,
    ];
    _flameGame.syncCityState(
      builtKeys: builtKeys,
      upgradingPositions: upgradingPositions,
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: CityDistrictLayout.worldWidth,
          height: CityDistrictLayout.worldHeight,
          child: GameWidget<CityAmbientFlameGame>(
            game: _flameGame,
            backgroundBuilder: (BuildContext _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
