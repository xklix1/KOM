import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/map/application/capital_controller.dart';
import 'package:kom/features/map/domain/capital_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RoyalPositionsScreen extends ConsumerStatefulWidget {
  const RoyalPositionsScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const RoyalPositionsScreen(),
      ),
    );
  }

  @override
  ConsumerState<RoyalPositionsScreen> createState() =>
      _RoyalPositionsScreenState();
}

class _RoyalPositionsScreenState extends ConsumerState<RoyalPositionsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(capitalControllerProvider.notifier).load();
      }
    });
  }

  Future<void> _onTapSlot(
    RoyalTitleSlot slot, {
    required bool isKing,
    required bool isArabic,
  }) async {
    final TextEditingController ctrl = TextEditingController();
    final String? targetId = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.cardLargeRadius,
            side: BorderSide(
              color: slot.isPunishment
                  ? AppColors.statusDanger.withValues(alpha: 0.65)
                  : AppColors.goldBright.withValues(alpha: 0.70),
            ),
          ),
          title: Row(
            children: <Widget>[
              ClipOval(
                child: Image.asset(
                  _assetForSlot(slot.titleKey),
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isArabic ? slot.titleAr : slot.titleEn,
                  style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: AppColors.borderGoldDark.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  isArabic ? slot.buffSummaryAr : slot.buffSummaryEn,
                  style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                        color: slot.isPunishment
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                slot.hasHolder
                    ? (isArabic
                        ? 'الشاغل الحالي: ${slot.holderName}'
                        : 'Current Holder: ${slot.holderName}')
                    : (isArabic ? 'الحالة: شاغر (لا يوجد)' : 'Status: Vacant'),
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              if (isKing) ...<Widget>[
                const SizedBox(height: 14),
                TextField(
                  controller: ctrl,
                  decoration: InputDecoration(
                    labelText: isArabic
                        ? 'معرّف اللاعب (UUID) للتعيين'
                        : 'Target Player ID (UUID)',
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'إغلاق' : 'Close'),
            ),
            if (isKing)
              KomPrimaryButton(
                label: isArabic ? 'تعيين' : 'Appoint',
                onPressed: () =>
                    Navigator.of(dialogContext).pop(ctrl.text.trim()),
              ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (targetId != null && targetId.isNotEmpty) {
      await ref.read(capitalControllerProvider.notifier).appointTitle(
            titleKey: slot.titleKey,
            targetUserId: targetId,
          );
    }
  }

  Future<void> _showKingRewardDialog({
    required CapitalSnapshot snap,
    required bool isKing,
    required bool isArabic,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.cardLargeRadius,
            side: BorderSide(color: AppColors.goldBright.withValues(alpha: 0.7)),
          ),
          title: Row(
            children: <Widget>[
              const Icon(LucideIcons.gift, color: AppColors.goldBright),
              const SizedBox(width: 8),
              Text(isArabic ? 'مكافآت الملك' : 'Royal Rewards'),
            ],
          ),
          content: Text(
            snap.kingUserId == null
                ? (isArabic
                    ? 'لم يُتوّج ملك للعاصمة الملكية بعد. التحالف المسيطر يحصل على صناديق المكافآت الملكية.'
                    : 'No King crowned yet. The ruling alliance unlocks Royal Reward chests.')
                : (isKing
                    ? (isArabic
                        ? 'بصفتك الملك، يمكنك توزيع صناديق الكنز الملكية يومياً على أعضاء تحالفك المتميزين.'
                        : 'As King, you can distribute daily Royal Chests to distinguished alliance members.')
                    : (isArabic
                        ? 'الملك الحالي (${snap.kingName ?? ''}) يوزع المكافآت الملكية على أبطال المملكة.'
                        : 'Current King (${snap.kingName ?? ''}) distributes Royal Rewards to champions.')),
            style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          actions: <Widget>[
            KomPrimaryButton(
              label: isArabic ? 'حسناً' : 'OK',
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final CapitalUiState ui = ref.watch(capitalControllerProvider);
    final CapitalSnapshot snap = ui.snapshot;
    final String? myUserId = ref.watch(bootControllerProvider).playerProfile?.id;
    final bool isKing =
        myUserId != null && myUserId.isNotEmpty && snap.kingUserId == myUserId;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final List<RoyalTitleSlot> allSlots =
        RoyalTitleCatalog.mergeWithServer(snap.royalTitles);
    final List<RoyalTitleSlot> royalSlots =
        allSlots.where((RoyalTitleSlot s) => !s.isPunishment).toList();
    final List<RoyalTitleSlot> punishSlots =
        allSlots.where((RoyalTitleSlot s) => s.isPunishment).toList();

    final List<RoyalTitleSlot> top3 = royalSlots.take(3).toList();
    final List<RoyalTitleSlot> next4 = royalSlots.skip(3).take(4).toList();
    final List<RoyalTitleSlot> punishRow1 = punishSlots.take(4).toList();
    final List<RoyalTitleSlot> punishRow2 = punishSlots.skip(4).take(4).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF17130E),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Top bar matching Conquerors style
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF282117), Color(0xFF1D1710)],
                ),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.goldBright.withValues(alpha: 0.45),
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.chevronRight,
                      color: AppColors.goldBright,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      isArabic ? 'المنصب' : 'Royal Positions',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(capitalControllerProvider.notifier).load(),
                    icon: const Icon(
                      LucideIcons.refreshCw,
                      color: AppColors.goldBright,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
            if (ui.isLoading)
              const LinearProgressIndicator(
                color: AppColors.goldBright,
                minHeight: 2,
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                child: Column(
                  children: <Widget>[
                    // King Grand Arch Header
                    _KingArchHeader(
                      snap: snap,
                      isArabic: isArabic,
                      onRewardTap: () => _showKingRewardDialog(
                        snap: snap,
                        isKing: isKing,
                        isArabic: isArabic,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Top 3 Royal Positions
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < top3.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _ArchedPositionCard(
                              slot: top3[i],
                              assetPath: _assetForSlot(top3[i].titleKey),
                              isArabic: isArabic,
                              onTap: () => _onTapSlot(
                                top3[i],
                                isKing: isKing,
                                isArabic: isArabic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Next 4 Royal Positions
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < next4.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: _ArchedPositionCard(
                              slot: next4[i],
                              assetPath: _assetForSlot(next4[i].titleKey),
                              isArabic: isArabic,
                              compact: true,
                              onTap: () => _onTapSlot(
                                next4[i],
                                isKing: isKing,
                                isArabic: isArabic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    // Enemy Punishments Divider
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Divider(
                            color: AppColors.goldBright.withValues(alpha: 0.35),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            isArabic ? 'عقوبات الأعداء' : 'Enemy Punishments',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: AppColors.goldBright,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: AppColors.goldBright.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Punishments Row 1
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < punishRow1.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: _ArchedPositionCard(
                              slot: punishRow1[i],
                              assetPath: _assetForSlot(punishRow1[i].titleKey),
                              isArabic: isArabic,
                              compact: true,
                              onTap: () => _onTapSlot(
                                punishRow1[i],
                                isKing: isKing,
                                isArabic: isArabic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Punishments Row 2
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < punishRow2.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: _ArchedPositionCard(
                              slot: punishRow2[i],
                              assetPath: _assetForSlot(punishRow2[i].titleKey),
                              isArabic: isArabic,
                              compact: true,
                              onTap: () => _onTapSlot(
                                punishRow2[i],
                                isKing: isKing,
                                isArabic: isArabic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _assetForSlot(String key) => switch (key) {
        'counselor' => 'assets/images/hud/avatar_exec_strategist.png',
        'grand_vizier' => 'assets/images/hud/avatar_exec_architect.png',
        'marshal' => 'assets/images/heroes/hero_infantry_tariq.png',
        'treasurer' => 'assets/images/medals/medal_treasury.png',
        'chief_justice' => 'assets/images/medals/medal_superpower.png',
        'mufti' => 'assets/images/hud/avatar_exec_gold.png',
        'queen' => 'assets/images/heroes/hero_infantry_layla.png',
        'punish_lazy' => 'assets/images/hero_skills/salma_demoralize.png',
        'punish_coward' => 'assets/images/hero_skills/noor_phantom_mask.png',
        'punish_fool' => 'assets/images/hero_skills/karim_viral_strike.png',
        'punish_jester' => 'assets/images/hero_skills/noor_signal_mirage.png',
        'punish_prisoner' => 'assets/images/hero_skills/omar_trap_crusher.png',
        'punish_mad' => 'assets/images/hero_skills/zaid_overclock.png',
        'punish_thief' => 'assets/images/hero_skills/hana_rapid_extract.png',
        'punish_spy' => 'assets/images/hero_skills/zaid_zero_day.png',
        _ => 'assets/images/medals/medal_founder.png',
      };
}

class _KingArchHeader extends StatelessWidget {
  const _KingArchHeader({
    required this.snap,
    required this.isArabic,
    required this.onRewardTap,
  });

  final CapitalSnapshot snap;
  final bool isArabic;
  final VoidCallback onRewardTap;

  @override
  Widget build(BuildContext context) {
    final String kingTitle = snap.kingName != null && snap.kingName!.isNotEmpty
        ? (snap.kingAllianceTag != null && snap.kingAllianceTag!.isNotEmpty
            ? '[${snap.kingAllianceTag}] ${snap.kingName}'
            : snap.kingName!)
        : (isArabic ? 'لم يُتوّج ملك بعد' : 'No King Crowned');

    return Container(
      height: 196,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: AppRadii.cardLargeRadius,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF4B3A20),
            Color(0xFF2B2114),
            Color(0xFF1B150E),
          ],
        ),
        border: Border.all(
          color: AppColors.goldBright.withValues(alpha: 0.65),
          width: 1.4,
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Opacity(
              opacity: 0.14,
              child: Image.asset(
                GameAssets.mapGlobalExchange,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                isArabic ? 'العاصمة الملكية • K1' : 'Royal Capital • K1',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 96,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(48),
                      bottom: Radius.circular(12),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0xFF6B532A), Color(0xFF2D2212)],
                    ),
                    border: Border.all(
                      color: AppColors.goldBright,
                      width: 1.8,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(46),
                      bottom: Radius.circular(10),
                    ),
                    child: Image.asset(
                      'assets/images/hud/commander_portrait.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                kingTitle,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
          PositionedDirectional(
            bottom: 12,
            end: 12,
            child: InkWell(
              onTap: onRewardTap,
              borderRadius: AppRadii.cardRadius,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF2D2212),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(color: AppColors.goldBright),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Image.asset(
                      'assets/images/bag/crate_cash_25k.png',
                      width: 26,
                      height: 26,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isArabic ? 'مكافأة' : 'Reward',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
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

class _ArchedPositionCard extends StatelessWidget {
  const _ArchedPositionCard({
    required this.slot,
    required this.assetPath,
    required this.isArabic,
    required this.onTap,
    this.compact = false,
  });

  final RoyalTitleSlot slot;
  final String assetPath;
  final bool isArabic;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool isPunish = slot.isPunishment;
    final Color borderColor = isPunish
        ? AppColors.statusDanger.withValues(alpha: 0.45)
        : AppColors.goldBright.withValues(alpha: 0.72);
    final Color accent = isPunish ? AppColors.statusDanger : AppColors.goldBright;

    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(34),
        bottom: Radius.circular(10),
      ),
      child: Container(
        height: compact ? 132 : 146,
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(34),
            bottom: Radius.circular(10),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isPunish
                ? const <Color>[Color(0xFF261C1C), Color(0xFF171212)]
                : const <Color>[Color(0xFF332919), Color(0xFF1D1710)],
          ),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Container(
              width: compact ? 52 : 62,
              height: compact ? 52 : 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: accent.withValues(alpha: 0.72), width: 1.4),
              ),
              child: ClipOval(
                child: Image.asset(
                  GameAssets.royalTitleAsset(slot.titleKey),
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Image.asset(
                    assetPath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.40),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isArabic ? slot.titleAr : slot.titleEn,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: isPunish
                          ? const Color(0xFFE0A4A4)
                          : AppColors.goldBright,
                      fontWeight: FontWeight.w800,
                      fontSize: compact ? 11 : 12,
                    ),
              ),
            ),
            Text(
              slot.hasHolder
                  ? slot.holderName!
                  : (isArabic ? 'لا يوجد' : 'Vacant'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: slot.hasHolder
                        ? AppColors.textPrimary
                        : AppColors.textSecondary.withValues(alpha: 0.65),
                    fontWeight:
                        slot.hasHolder ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 10.5,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
