import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/commander/domain/commander_city_details.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/domain/gear_models.dart';
import 'package:kom/features/heroes/application/hero_controller.dart';
import 'package:kom/features/heroes/domain/hero_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/research/application/science_controller.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class CommanderDetailsRepository {
  Future<CommanderCityDetails?> fetchCityDetails({
    ScienceBonusesSummary fallbackScience = const ScienceBonusesSummary(),
  });
}

class SupabaseCommanderDetailsRepository implements CommanderDetailsRepository {
  SupabaseCommanderDetailsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<CommanderCityDetails?> fetchCityDetails({
    ScienceBonusesSummary fallbackScience = const ScienceBonusesSummary(),
  }) async {
    final Object? response =
        await _client.rpc<Object?>('get_commander_city_details');
    if (response is Map<Object?, Object?>) {
      return CommanderCityDetails.fromJson(
        response,
        fallbackScience: fallbackScience,
      );
    }
    return null;
  }
}

final Provider<CommanderDetailsRepository?> commanderDetailsRepositoryProvider =
    Provider<CommanderDetailsRepository?>((Ref ref) {
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return null;
  }
  return SupabaseCommanderDetailsRepository(client);
});

final AutoDisposeFutureProvider<CommanderCityDetails> commanderCityDetailsProvider =
    FutureProvider.autoDispose<CommanderCityDetails>((Ref ref) async {
  final HqState hqState = ref.watch(hqControllerProvider);
  final BootState bootState = ref.watch(bootControllerProvider);
  final GearState gearState = ref.watch(gearControllerProvider);
  final CombatState combatState = ref.watch(combatControllerProvider);
  final HeroesState heroState = ref.watch(heroControllerProvider);
  final AllianceState allianceState = ref.watch(allianceControllerProvider);
  final ScienceBonusesSummary sciBonuses =
      ref.watch(activeScienceBonusesProvider);

  final PlayerProfile profile = hqState.profile ??
      combatState.profile ??
      gearState.profile ??
      bootState.playerProfile ??
      const PlayerProfile(
        id: 'local',
        accountCode: '000000',
        displayName: 'قائد الإمبراطورية',
        hqLevel: 1,
        cash: 0,
        bullion: 0,
        powerScore: 0,
      );

  final CommanderDetailsRepository? repo =
      ref.watch(commanderDetailsRepositoryProvider);
  if (repo != null) {
    try {
      final CommanderCityDetails? server = await repo.fetchCityDetails(
        fallbackScience: sciBonuses,
      );
      if (server != null) {
        return server;
      }
    } on Object {
      // Fall back cleanly to reactive local state calculation when offline/mocked.
    }
  }

  final AllianceInfo? alliance = allianceState.myAlliance;
  return CommanderCityDetails.fromLocalState(
    profile: profile,
    buildings: hqState.buildings,
    gearBonuses: gearState.activeBonuses,
    units: combatState.units,
    heroes: heroState.heroes,
    scienceBonuses: sciBonuses,
    defense: combatState.defense,
    reports: combatState.reports,
    maxMarches: combatState.maxMarches,
    maxMarchHeroes: heroState.maxMarchHeroes,
    allianceName: alliance?.name,
    allianceTag: alliance?.tag,
  );
});
