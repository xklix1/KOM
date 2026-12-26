import 'package:flutter/material.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/presentation/widgets/march_dispatch_sheet.dart';
import 'package:kom/features/map/domain/world_map_models.dart';

class MarchDispatchArgs {
  const MarchDispatchArgs({
    required this.marchType,
    required this.targetCoord,
    required this.targetLabel,
    this.joinRallyId,
    this.isRebelCamp = false,
    this.tileLevel = 1,
    this.targetResourceRemaining = 0,
  });

  final MarchType marchType;
  final MapCoord targetCoord;
  final String targetLabel;
  final String? joinRallyId;
  final bool isRebelCamp;
  final int tileLevel;
  final int targetResourceRemaining;
}

class MarchDispatchScreen extends StatelessWidget {
  const MarchDispatchScreen({
    required this.marchType,
    required this.targetCoord,
    required this.targetLabel,
    this.joinRallyId,
    this.isRebelCamp = false,
    this.tileLevel = 1,
    this.targetResourceRemaining = 0,
    this.initialRallyPrepMinutes = 5,
    super.key,
  });

  final MarchType marchType;
  final MapCoord targetCoord;
  final String targetLabel;
  final String? joinRallyId;
  final bool isRebelCamp;
  final int tileLevel;
  final int targetResourceRemaining;
  final int initialRallyPrepMinutes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1117),
      resizeToAvoidBottomInset: true,
      body: MarchDispatchSheet(
        marchType: marchType,
        targetCoord: targetCoord,
        targetLabel: targetLabel,
        joinRallyId: joinRallyId,
        isRebelCamp: isRebelCamp,
        tileLevel: tileLevel,
        targetResourceRemaining: targetResourceRemaining,
        initialRallyPrepMinutes: initialRallyPrepMinutes,
        isFullScreen: true,
      ),
    );
  }
}
