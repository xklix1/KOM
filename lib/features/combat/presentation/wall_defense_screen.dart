import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/aaa_vault_scaffold.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/combat/application/combat_controller.dart';
import 'package:kom/features/combat/domain/combat_catalog.dart';
import 'package:kom/features/combat/domain/combat_models.dart';
import 'package:kom/features/combat/presentation/widgets/defense_fortress_tab.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Dedicated AAA screen for City Wall, Traps, Shelter, Vault & Hospital Capacity
/// (without the legacy Troop Training tab).
class WallDefenseScreen extends ConsumerStatefulWidget {
  const WallDefenseScreen({super.key});

  @override
  ConsumerState<WallDefenseScreen> createState() => _WallDefenseScreenState();
}

class _WallDefenseScreenState extends ConsumerState<WallDefenseScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && profile.id.isNotEmpty) {
        unawaited(
          ref.read(combatControllerProvider.notifier).initializeCombat(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final CombatState combatState = ref.watch(combatControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    final PlayerProfile? profile = combatState.profile ??
        hqState.profile ??
        ref.watch(bootControllerProvider).playerProfile;
    ref.watch(serverTimeProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;

    final int hqLevel = hqState.buildings.isNotEmpty
        ? hqState.parentHqLevel
        : (profile?.hqLevel ?? 1);
    final int cashBalance = profile?.cash ?? 0;
    final int bullionBalance = profile?.bullion ?? 0;
    final ResourceBundle resourceBalances =
        profile?.resources ?? ResourceBundle.zero;
    final CombatController notifier =
        ref.read(combatControllerProvider.notifier);

    ref.listen<CombatState>(combatControllerProvider,
        (CombatState? prev, CombatState next) {
      if (!mounted) {
        return;
      }
      if (next.feedbackMessage != null &&
          next.feedbackMessage != prev?.feedbackMessage) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(next.feedbackMessage!)),
          );
      } else if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusDanger,
              content: Text(next.errorMessage!),
            ),
          );
      }
    });

    return AaaVaultScaffold(
      title: isArabic ? 'السور والدفاع' : 'Wall & Defense',
      leadingActions: <Widget>[
        IconButton(
          tooltip: isArabic ? 'تحديث' : 'Refresh',
          onPressed: combatState.isLoading
              ? null
              : () {
                  unawaited(notifier.refreshCombat());
                  unawaited(
                    ref.read(hqControllerProvider.notifier).refreshCity(),
                  );
                },
          icon: const Icon(
            LucideIcons.refreshCw,
            size: 18,
            color: Color(0xFFFFE59A),
          ),
        ),
      ],
      child: combatState.isLoading && combatState.defense == null
          ? const KomLoadingCrest()
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: DefenseFortressTab(
                combatState: combatState,
                hqLevel: hqLevel,
                cashBalance: cashBalance,
                foodBalance: resourceBalances.food,
                ironBalance: resourceBalances.iron,
                oilBalance: resourceBalances.oil,
                bullionBalance: bullionBalance,
                serverNowUtc: nowUtc,
                isArabic: isArabic,
                onActivateShield: (int hours) =>
                    notifier.activatePeaceShield(hours),
                onActivateCityBuff: (String buffKey) =>
                    notifier.activateCityBuff(buffKey),
                onUpgradeStructure: (DefenseStructureType st) =>
                    notifier.upgradeDefenseStructure(st),
                onBuildTraps: (TrapType t, int qty) =>
                    notifier.buildTraps(trapType: t, quantity: qty),
                onVaultTransfer: (bool dep, int amt) =>
                    notifier.vaultTransfer(isDeposit: dep, amount: amt),
                onUpdateShelter: (UnitType t, int tier, int count) =>
                    notifier.updateHideoutShelter(
                  unitType: t,
                  tier: tier,
                  shelteredCount: count,
                ),
              ),
            ),
    );
  }
}
